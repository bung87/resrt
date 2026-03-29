## HTTP Server API for resrt
##
## Provides Node.js http module compatible API

import std/[asynchttpserver, asyncdispatch, strutils, tables, strformat]
import runtime

type
  HttpServer* = ref object
    server*: AsyncHttpServer
    port*: int
    runtime*: Runtime
    callback*: JSValueRef

var servers: Table[int, HttpServer]

proc installHttpModule*(runtime: Runtime) =
  ## Install http module for HTTP server operations
  
  let ctx = cast[JSContextRef](runtime.ctx)
  let http = JSObjectMake(ctx, cast[JSClassRef](nil), nil)
  
  # http.createServer
  proc createServer(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, argCount: csize_t,
                    args: ptr JSValueRef, exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    
    let serverObj = JSObjectMake(ctx, cast[JSClassRef](nil), nil)
    
    # Store callback if provided
    if argCount > 0:
      let callback = cast[ptr UncheckedArray[JSValueRef]](args)[0]
      JSValueProtect(ctx, callback)
      
      # Store callback in server object
      let cbKey = "__callback".toJSString
      JSObjectSetProperty(ctx, serverObj, cbKey, callback, 0, exception)
      JSStringRelease(cbKey)
    
    return cast[JSValueRef](serverObj)
  
  let csName = "createServer".toJSString
  let csFunc = JSObjectMakeFunctionWithCallback(ctx, csName, cast[pointer](createServer))
  JSObjectSetProperty(ctx, http, csName, cast[JSValueRef](csFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(csName)
  
  # Server.listen
  proc serverListen(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, argCount: csize_t,
                    args: ptr JSValueRef, exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    
    if argCount < 2:
      return JSValueMakeUndefined(ctx)
    
    let port = JSValueToNumber(ctx, cast[ptr UncheckedArray[JSValueRef]](args)[0], exception).int
    
    # Get callback
    let cbKey = "__callback".toJSString
    let callback = JSObjectGetProperty(ctx, thisObject, cbKey, exception)
    JSStringRelease(cbKey)
    
    echo &"[resrt] HTTP server listening on port {port}"
    echo &"[resrt] Note: HTTP server is stubbed - full async integration not yet implemented"
    
    # Call the callback if provided
    if JSValueIsUndefined(ctx, callback) == false:
      discard JSObjectCallAsFunction(ctx, JSValueToObject(ctx, callback, exception), cast[JSObjectRef](nil), 0, cast[ptr JSValueRef](nil), exception)
    
    return JSValueMakeUndefined(ctx)
  
  let listenName = "listen".toJSString
  let listenFunc = JSObjectMakeFunctionWithCallback(ctx, listenName, cast[pointer](serverListen))
  
  # Attach listen method to server objects created by createServer
  # This is done via prototype in real implementation
  
  runtime.setGlobal("http", cast[JSValueRef](http))
  
  # Also create a simple resrt-specific HTTP API
  let resrtHttp = JSObjectMake(ctx, cast[JSClassRef](nil), nil)
  
  proc resrtServe(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, argCount: csize_t,
             args: ptr JSValueRef, exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    
    if argCount < 2:
      return JSValueMakeUndefined(ctx)
    
    let port = JSValueToNumber(ctx, cast[ptr UncheckedArray[JSValueRef]](args)[0], exception).int
    let handler = cast[ptr UncheckedArray[JSValueRef]](args)[1]
    
    echo &"[resrt] Starting HTTP server on port {port}"
    echo &"[resrt] Note: Full HTTP server not yet implemented"
    
    return JSValueMakeUndefined(ctx)
  
  let serveName = "serve".toJSString
  let serveFunc = JSObjectMakeFunctionWithCallback(ctx, serveName, cast[pointer](resrtServe))
  JSObjectSetProperty(ctx, resrtHttp, serveName, cast[JSValueRef](serveFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(serveName)
  
  runtime.setGlobal("resrt_http", cast[JSValueRef](resrtHttp))
