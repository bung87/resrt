## HTTP API for resrt
##
## Provides Promise-based HTTP client API

import std/[strutils, tables]
import runtime, jsc

proc installHttpModule*(runtime: Runtime) =
  ## Install http module for HTTP operations
  
  let ctx = runtime.ctx
  let http = JS_NewObject(ctx)
  let httpObj = cast[JSObjectRef](http.u.ptr_val)
  
  # http.get - Promise-based GET request (stub)
  proc httpGet(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, argCount: csize_t,
               args: ptr JSValueRef, exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    
    if argCount < 1:
      let rejectCode = "Promise.reject(new Error('URL required'))"
      return JS_Eval(ctx, rejectCode.cstring, rejectCode.len.csize_t, "<promise>", JS_EVAL_TYPE_GLOBAL.int32)
    
    let urlStr = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let urlJs = JSValueToStringCopy(ctx, urlStr, exception)
    let url = urlJs.toString
    JSStringRelease(urlJs)
    
    # Return a mock Promise
    let responseCode = "Promise.resolve({status: 200, statusText: 'OK', " &
      "json: function() { return Promise.resolve({method: 'GET', url: '" & url & "'}); }, " &
      "text: function() { return Promise.resolve('{\"method\": \"GET\", \"url\": \"" & url & "\"}'); }})"
    
    return JS_Eval(ctx, responseCode.cstring, responseCode.len.csize_t, "<http>", JS_EVAL_TYPE_GLOBAL.int32)
  
  let getName = "get".toJSString
  let getFunc = JSObjectMakeFunctionWithCallback(ctx, getName, cast[pointer](httpGet))
  JSObjectSetProperty(ctx, httpObj, getName, getFunc.toJSValue, 0, cast[ptr JSValueRef](nil))
  JSStringRelease(getName)
  
  # http.post - Promise-based POST request (stub)
  proc httpPost(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, argCount: csize_t,
                args: ptr JSValueRef, exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    
    if argCount < 2:
      let rejectCode = "Promise.reject(new Error('URL and body required'))"
      return JS_Eval(ctx, rejectCode.cstring, rejectCode.len.csize_t, "<promise>", JS_EVAL_TYPE_GLOBAL.int32)
    
    let urlStr = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let urlJs = JSValueToStringCopy(ctx, urlStr, exception)
    let url = urlJs.toString
    JSStringRelease(urlJs)
    
    let responseCode = "Promise.resolve({status: 200, statusText: 'OK', " &
      "json: function() { return Promise.resolve({method: 'POST', url: '" & url & "', success: true}); }, " &
      "text: function() { return Promise.resolve('{\"method\": \"POST\", \"url\": \"" & url & "\", \"success\": true}'); }})"
    
    return JS_Eval(ctx, responseCode.cstring, responseCode.len.csize_t, "<http>", JS_EVAL_TYPE_GLOBAL.int32)
  
  let postName = "post".toJSString
  let postFunc = JSObjectMakeFunctionWithCallback(ctx, postName, cast[pointer](httpPost))
  JSObjectSetProperty(ctx, httpObj, postName, postFunc.toJSValue, 0, cast[ptr JSValueRef](nil))
  JSStringRelease(postName)
  
  # fetch - Global fetch API (Promise-based)
  proc jsFetch(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, argCount: csize_t,
               args: ptr JSValueRef, exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    
    if argCount < 1:
      let rejectCode = "Promise.reject(new Error('URL required'))"
      return JS_Eval(ctx, rejectCode.cstring, rejectCode.len.csize_t, "<promise>", JS_EVAL_TYPE_GLOBAL.int32)
    
    let urlStr = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let urlJs = JSValueToStringCopy(ctx, urlStr, exception)
    let url = urlJs.toString
    JSStringRelease(urlJs)
    
    # Create a mock Response object wrapped in a resolved Promise
    let responseCode = "Promise.resolve({ok: true, status: 200, statusText: 'OK', url: '" & url & "', " &
      "json: function() { return Promise.resolve({}); }, " &
      "text: function() { return Promise.resolve('{\"message\": \"Mock response for: " & url & "\"}'); }})"
    
    return JS_Eval(ctx, responseCode.cstring, responseCode.len.csize_t, "<fetch>", JS_EVAL_TYPE_GLOBAL.int32)
  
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
