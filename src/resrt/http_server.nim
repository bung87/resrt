## HTTP Server for resrt
##
## Provides Node.js-style http.createServer() API using manual Futures

import std/[asynchttpserver, asyncdispatch, strutils, strformat]
import runtime, jsc

# Store server context globally
type
  ServerState = ref object
    ctx: JSContextRef
    callback: JSValueRef
    running: bool

var gServerState: ServerState = nil

proc createServerResponse(ctx: JSContextRef, req: Request): JSValueRef =
  ## Create a Response object for the server handler
  let url = req.url.path  # Just the path, not full URI
  let httpMethod = $req.reqMethod
  let body = $req.body
  
  # Escape for JavaScript string
  let bodyEscaped = body
    .replace("\\", "\\\\")
    .replace("'", "\\'")
    .replace("\n", "\\n")
    .replace("\r", "\\r")
  
  let reqCode = "({" &
    "url: '" & url.replace("'", "\\'") & "', " &
    "method: '" & httpMethod & "', " &
    "body: '" & bodyEscaped & "', " &
    "headers: new Map()" &
  "})"
  
  return JS_Eval(ctx, reqCode.cstring, reqCode.len.csize_t, "<req>", JS_EVAL_TYPE_GLOBAL.int32)

proc handleRequest(req: Request): Future[void] =
  ## Handle HTTP request using manual Future
  {.cast(gcsafe).}:
    var retFuture = newFuture[void]("handleRequest")
    
    if gServerState == nil or gServerState.ctx == nil:
      let headers = newHttpHeaders([("Content-Type", "text/plain")])
      let response = req.respond(Http500, "Server not initialized", headers)
      proc onResponseComplete(f: Future[void]) =
        retFuture.complete()
      response.addCallback(onResponseComplete)
      return retFuture
    

    
    let ctx = gServerState.ctx
    let cb = gServerState.callback
    
    try:
      # Create request object and call JS handler
      let reqObj = createServerResponse(ctx, req)
      let jsResult = JS_Call(ctx, cb, JS_UNDEFINED(), 1, addr reqObj)
      JS_FreeValue(ctx, reqObj)
      
      # Get response details
      var statusCode = 200
      var responseBody = "OK"
      var contentType = "text/plain"
      
      if JS_IsUndefined(jsResult) == 0 and JS_IsNull(jsResult) == 0:
        # Try to extract statusCode
        let statusProp = JS_GetPropertyStr(ctx, jsResult, "statusCode")
        if JS_IsUndefined(statusProp) == 0 and JS_IsNull(statusProp) == 0:
          var statusInt: int32
          discard JS_ToInt32(ctx, statusInt, statusProp)
          statusCode = statusInt.int
          JS_FreeValue(ctx, statusProp)
        
        # Try to extract body
        let bodyProp = JS_GetPropertyStr(ctx, jsResult, "body")
        if JS_IsUndefined(bodyProp) == 0 and JS_IsNull(bodyProp) == 0:
          let bodyCStr = JS_ToCString(ctx, bodyProp)
          if bodyCStr != nil:
            responseBody = $bodyCStr
            JS_FreeCString(ctx, bodyCStr)
          JS_FreeValue(ctx, bodyProp)
        
        # Try to extract contentType
        let ctProp = JS_GetPropertyStr(ctx, jsResult, "contentType")
        if JS_IsUndefined(ctProp) == 0 and JS_IsNull(ctProp) == 0:
          let ctCStr = JS_ToCString(ctx, ctProp)
          if ctCStr != nil:
            contentType = $ctCStr
          JS_FreeCString(ctx, ctCStr)
          JS_FreeValue(ctx, ctProp)
      
      JS_FreeValue(ctx, jsResult)
      
      # Send response
      let headers = newHttpHeaders([("Content-Type", contentType)])
      let response = req.respond(HttpCode(statusCode), responseBody, headers)
      proc onResponseComplete(f: Future[void]) =
        retFuture.complete()
      response.addCallback(onResponseComplete)
      
    except Exception as e:
      echo "[resrt] Error handling request: ", e.msg
      let headers = newHttpHeaders([("Content-Type", "text/plain")])
      let response = req.respond(Http500, "Internal Server Error", headers)
      proc onErrorResponse(f: Future[void]) =
        retFuture.complete()
      response.addCallback(onErrorResponse)
    
    return retFuture

proc runHttpServerLoop*(runtime: Runtime) =
  ## Run event loop while server is active
  ## This should be called after script execution if servers are running
  if gServerState == nil or not gServerState.running:
    return
  
  # echo "[resrt] Running event loop for HTTP server..."
  while gServerState.running:
    try:
      # Process async events (with timeout to allow interrupt)
      asyncdispatch.poll(100)
      # Process QuickJS promises
      discard runtime.executePendingJobs()
    except Exception as e:
      echo "[resrt] Event loop error: ", e.msg
      break

proc startHttpServer*(ctx: JSContextRef, port: int, callback: JSValueRef): bool =
  ## Start an HTTP server on the given port
  
  if gServerState != nil and gServerState.running:
    echo "[resrt] Server already running"
    return false
  
  # Create persistent reference to callback (prevents GC)
  let persistentCallback = JS_DupValue(ctx, callback)
  
  # Store in global
  gServerState = ServerState(
    ctx: ctx, 
    callback: persistentCallback,
    running: true
  )
  
  var server = newAsyncHttpServer()
  
  echo &"[resrt] HTTP server starting on port {port}"
  asyncCheck server.serve(Port(port), handleRequest)
  
  return true

proc installHttpServer*(runtime: Runtime) =
  ## Install HTTP server support
  
  let ctx = runtime.ctx
  
  # Get the existing http object or create new one
  let globalObj = JS_GetGlobalObject(ctx)
  var httpVal = JS_GetPropertyStr(ctx, globalObj, "http")
  var httpObj: JSObjectRef
  
  if JS_IsUndefined(httpVal) != 0:
    let newHttp = JS_NewObject(ctx)
    httpObj = cast[JSObjectRef](newHttp.u.ptr_val)
    discard JS_SetPropertyStr(ctx, globalObj, "http", newHttp)
  else:
    httpObj = cast[JSObjectRef](httpVal.u.ptr_val)
  
  JS_FreeValue(ctx, httpVal)
  JS_FreeValue(ctx, globalObj)
  
  # http.createServer
  proc createServer(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, 
                    argCount: csize_t, args: ptr JSValueRef, 
                    exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    
    if argCount < 1:
      return JS_NULL()
    
    let callback = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    
    # Create server object - use a function wrapper to capture callback
    let serverCode = """
    (function(callback) {
      return {
        _callback: callback,
        _port: 0,
        listen: function(port, cb) {
          this._port = port;
          http.__startServer(port, this._callback);
          if (cb) cb();
          return this;
        }
      };
    })
    """
    
    let fn = JS_Eval(ctx, serverCode.cstring, serverCode.len.csize_t, "<server>", JS_EVAL_TYPE_GLOBAL.int32)
    if JS_IsException(fn) == 0:
      # Call the wrapper function with the callback
      result = JS_Call(ctx, fn, JS_UNDEFINED(), 1, addr callback)
      JS_FreeValue(ctx, fn)
    else:
      result = JS_NULL()
  
  let createServerName = "createServer".toJSString
  let createServerFunc = JSObjectMakeFunctionWithCallback(ctx, createServerName, cast[pointer](createServer))
  JSObjectSetProperty(ctx, httpObj, createServerName, createServerFunc.toJSValue, 0, cast[ptr JSValueRef](nil))
  JSStringRelease(createServerName)
  
  # Internal function to start server
  proc startServerInternal(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef,
                           argCount: csize_t, args: ptr JSValueRef,
                           exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    
    if argCount < 2:
      return JS_UNDEFINED()
    
    let portVal = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let callback = cast[ptr UncheckedArray[JSValueRef]](args)[1]
    
    var port: int32
    discard JS_ToInt32(ctx, port, portVal)
    
    discard startHttpServer(ctx, port.int, callback)
    
    return JS_UNDEFINED()
  
  let startName = "__startServer".toJSString
  let startFunc = JSObjectMakeFunctionWithCallback(ctx, startName, cast[pointer](startServerInternal))
  JSObjectSetProperty(ctx, httpObj, startName, startFunc.toJSValue, 0, cast[ptr JSValueRef](nil))
  JSStringRelease(startName)
