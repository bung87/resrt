## HTTP API for resrt
##
## Provides Promise-based HTTP client with real network requests

import std/[strutils, tables, httpclient, json, uri, options]
import runtime, jsc

# Thread-local HTTP client (created on demand)
var gHttpClient: HttpClient

proc getHttpClient(): HttpClient =
  ## Get or create the HTTP client
  if gHttpClient == nil:
    gHttpClient = newHttpClient()
    gHttpClient.headers = newHttpHeaders({
      "User-Agent": "resrt/0.4.0"
    })
  return gHttpClient

proc makeRequest(ctx: JSContextRef, httpMethod: string, url: string, 
                 body: string = "", headers: HttpHeaders = nil): JSValueRef =
  ## Make an HTTP request and return a Promise
  
  let client = getHttpClient()
  
  try:
    var response: Response
    
    case httpMethod.toUpperAscii()
    of "GET":
      response = client.get(url)
    of "POST":
      let actualBody = if body.len > 0: body else: ""
      # Set content type header if body looks like JSON
      if actualBody.len > 0 and (actualBody[0] == '{' or actualBody[0] == '['):
        client.headers = newHttpHeaders({"Content-Type": "application/json"})
      response = client.post(url, actualBody)
    of "PUT":
      if body.len > 0 and (body[0] == '{' or body[0] == '['):
        client.headers = newHttpHeaders({"Content-Type": "application/json"})
      response = client.put(url, body)
    of "DELETE":
      response = client.delete(url)
    of "HEAD":
      response = client.head(url)
    else:
      # Return rejected promise for unsupported method
      let rejectCode = "Promise.reject(new Error('Unsupported HTTP method: " & httpMethod & "'))"
      return JS_Eval(ctx, rejectCode.cstring, rejectCode.len.csize_t, "<http>", JS_EVAL_TYPE_GLOBAL.int32)
    
    # Build response object
    let status = response.status
    let statusCode = response.code
    let bodyContent = response.body
    let contentTypeValues = response.headers.getOrDefault("Content-Type")
    let contentType = if contentTypeValues.len > 0: $contentTypeValues[0] else: ""
    
    # Create response object wrapped in resolved Promise
    # Store body in a variable to avoid escaping issues
    let bodyEscaped = bodyContent
      .replace("\\", "\\\\")  # Escape backslashes first
      .replace("'", "\\'")    # Escape single quotes
      .replace("\n", "\\n")   # Escape newlines
      .replace("\r", "\\r")   # Escape carriage returns
    
    var responseCode = "Promise.resolve({" &
      "ok: " & (if statusCode.int >= 200 and statusCode.int < 300: "true" else: "false") & ", " &
      "status: " & $statusCode.int & ", " &
      "statusText: '" & status.replace("'", "\\'") & "', " &
      "url: '" & url.replace("'", "\\'") & "', " &
      "headers: new Map(), " &
      "_body: '" & bodyEscaped & "', " &
      "text: function() { return Promise.resolve(this._body); }, " &
      "json: function() { return Promise.resolve(JSON.parse(this._body)); }" &
    "})"
    
    return JS_Eval(ctx, responseCode.cstring, responseCode.len.csize_t, "<http>", JS_EVAL_TYPE_GLOBAL.int32)
    
  except Exception as e:
    # Return rejected promise on error
    let errorMsg = e.msg.replace("'", "\\'")
    let rejectCode = "Promise.reject(new Error('HTTP request failed: " & errorMsg & "'))"
    return JS_Eval(ctx, rejectCode.cstring, rejectCode.len.csize_t, "<http>", JS_EVAL_TYPE_GLOBAL.int32)

proc installHttpModule*(runtime: Runtime) =
  ## Install http module for HTTP operations
  
  let ctx = runtime.ctx
  let http = JS_NewObject(ctx)
  let httpObj = cast[JSObjectRef](http.u.ptr_val)
  
  # http.get - Promise-based GET request
  proc httpGet(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, argCount: csize_t,
               args: ptr JSValueRef, exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    
    if argCount < 1:
      let rejectCode = "Promise.reject(new Error('URL required'))"
      return JS_Eval(ctx, rejectCode.cstring, rejectCode.len.csize_t, "<http>", JS_EVAL_TYPE_GLOBAL.int32)
    
    let urlStr = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let urlJs = JSValueToStringCopy(ctx, urlStr, exception)
    let url = urlJs.toString
    JSStringRelease(urlJs)
    
    return makeRequest(ctx, "GET", url)
  
  let getName = "get".toJSString
  let getFunc = JSObjectMakeFunctionWithCallback(ctx, getName, cast[pointer](httpGet))
  JSObjectSetProperty(ctx, httpObj, getName, getFunc.toJSValue, 0, cast[ptr JSValueRef](nil))
  JSStringRelease(getName)
  
  # http.post - Promise-based POST request
  proc httpPost(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, argCount: csize_t,
                args: ptr JSValueRef, exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    
    if argCount < 1:
      let rejectCode = "Promise.reject(new Error('URL required'))"
      return JS_Eval(ctx, rejectCode.cstring, rejectCode.len.csize_t, "<http>", JS_EVAL_TYPE_GLOBAL.int32)
    
    let urlStr = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let urlJs = JSValueToStringCopy(ctx, urlStr, exception)
    let url = urlJs.toString
    JSStringRelease(urlJs)
    
    var body = ""
    if argCount >= 2:
      let bodyStr = cast[ptr UncheckedArray[JSValueRef]](args)[1]
      let bodyJs = JSValueToStringCopy(ctx, bodyStr, exception)
      body = bodyJs.toString
      JSStringRelease(bodyJs)
    
    return makeRequest(ctx, "POST", url, body)
  
  let postName = "post".toJSString
  let postFunc = JSObjectMakeFunctionWithCallback(ctx, postName, cast[pointer](httpPost))
  JSObjectSetProperty(ctx, httpObj, postName, postFunc.toJSValue, 0, cast[ptr JSValueRef](nil))
  JSStringRelease(postName)
  
  # http.put - Promise-based PUT request
  proc httpPut(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, argCount: csize_t,
               args: ptr JSValueRef, exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    
    if argCount < 1:
      let rejectCode = "Promise.reject(new Error('URL required'))"
      return JS_Eval(ctx, rejectCode.cstring, rejectCode.len.csize_t, "<http>", JS_EVAL_TYPE_GLOBAL.int32)
    
    let urlStr = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let urlJs = JSValueToStringCopy(ctx, urlStr, exception)
    let url = urlJs.toString
    JSStringRelease(urlJs)
    
    var body = ""
    if argCount >= 2:
      let bodyStr = cast[ptr UncheckedArray[JSValueRef]](args)[1]
      let bodyJs = JSValueToStringCopy(ctx, bodyStr, exception)
      body = bodyJs.toString
      JSStringRelease(bodyJs)
    
    return makeRequest(ctx, "PUT", url, body)
  
  let putName = "put".toJSString
  let putFunc = JSObjectMakeFunctionWithCallback(ctx, putName, cast[pointer](httpPut))
  JSObjectSetProperty(ctx, httpObj, putName, putFunc.toJSValue, 0, cast[ptr JSValueRef](nil))
  JSStringRelease(putName)
  
  # http.delete - Promise-based DELETE request
  proc httpDelete(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, argCount: csize_t,
                  args: ptr JSValueRef, exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    
    if argCount < 1:
      let rejectCode = "Promise.reject(new Error('URL required'))"
      return JS_Eval(ctx, rejectCode.cstring, rejectCode.len.csize_t, "<http>", JS_EVAL_TYPE_GLOBAL.int32)
    
    let urlStr = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let urlJs = JSValueToStringCopy(ctx, urlStr, exception)
    let url = urlJs.toString
    JSStringRelease(urlJs)
    
    return makeRequest(ctx, "DELETE", url)
  
  let delName = "delete".toJSString
  let delFunc = JSObjectMakeFunctionWithCallback(ctx, delName, cast[pointer](httpDelete))
  JSObjectSetProperty(ctx, httpObj, delName, delFunc.toJSValue, 0, cast[ptr JSValueRef](nil))
  JSStringRelease(delName)
  
  # fetch - Global fetch API (Promise-based)
  proc jsFetch(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, argCount: csize_t,
               args: ptr JSValueRef, exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    
    if argCount < 1:
      let rejectCode = "Promise.reject(new Error('URL required'))"
      return JS_Eval(ctx, rejectCode.cstring, rejectCode.len.csize_t, "<fetch>", JS_EVAL_TYPE_GLOBAL.int32)
    
    let urlStr = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let urlJs = JSValueToStringCopy(ctx, urlStr, exception)
    let url = urlJs.toString
    JSStringRelease(urlJs)
    
    var requestMethod = "GET"
    var body = ""
    
    # (Debug code removed)
    
    # Parse options if provided
    if argCount >= 2:
      let optsVal = cast[ptr UncheckedArray[JSValueRef]](args)[1]
      
      # Get method property
      let methodProp = JS_GetPropertyStr(ctx, optsVal, "method")
      if JS_IsUndefined(methodProp) == 0:
        let methodCStr = JS_ToCString(ctx, methodProp)
        if methodCStr != nil:
          requestMethod = ($methodCStr).toUpperAscii()
          JS_FreeCString(ctx, methodCStr)
      JS_FreeValue(ctx, methodProp)
      
      # Get body property
      let bodyProp = JS_GetPropertyStr(ctx, optsVal, "body")
      if JS_IsUndefined(bodyProp) == 0:
        let bodyCStr = JS_ToCString(ctx, bodyProp)
        if bodyCStr != nil:
          body = $bodyCStr
          JS_FreeCString(ctx, bodyCStr)
      JS_FreeValue(ctx, bodyProp)
    
    # (Debug code removed)
    
    return makeRequest(ctx, requestMethod, url, body)
  
  # Set global fetch function
  let fetchName = "fetch".toJSString
  let fetchFunc = JSObjectMakeFunctionWithCallback(ctx, fetchName, cast[pointer](jsFetch))
  JSObjectSetProperty(ctx, httpObj, fetchName, fetchFunc.toJSValue, 0, cast[ptr JSValueRef](nil))
  
  # Also set fetch as global
  var global = JS_GetGlobalObject(ctx)
  var globalObj = cast[JSObjectRef](global.u.ptr_val)
  JSObjectSetProperty(ctx, globalObj, fetchName, fetchFunc.toJSValue, 0, cast[ptr JSValueRef](nil))
  JS_FreeValue(ctx, global)
  JSStringRelease(fetchName)
  
  runtime.setGlobal("http", http)
