## HTTP Module for resrt

import std/[httpclient, asyncdispatch, strutils, json, tables, options, uri, os]
import jsc, runtime

# Thread-local HTTP client (replaces global mutable state)
var gHttpClient {.threadvar.}: HttpClient

proc getThreadHttpClient(): HttpClient =
  ## Get or create thread-local HTTP client
  if gHttpClient == nil:
    gHttpClient = newHttpClient()
    gHttpClient.headers = newHttpHeaders({
      "User-Agent": "resrt/0.1.0"
    })
  return gHttpClient

proc makeRequest*(runtime: Runtime, ctx: JSContextRef, httpMethod: string, url: string, 
                  body: string = "", headers: Option[HttpHeaders] = none(HttpHeaders)): JSValueRef =
  ## Make an HTTP request and return a Promise
  
  let client = getThreadHttpClient()
  
  if headers.isSome:
    for key, value in headers.get:
      client.headers[key] = value
  
  var responseStr: string
  var success = true
  var errorMsg = ""
  
  try:
    case httpMethod.toUpperAscii()
    of "GET":
      responseStr = client.getContent(url)
    of "POST":
      responseStr = client.postContent(url, body)
    of "PUT":
      responseStr = client.putContent(url, body)
    of "DELETE":
      responseStr = client.deleteContent(url)
    of "PATCH":
      responseStr = client.request(url, httpMethod = "PATCH", body = body).body
    else:
      responseStr = client.request(url, httpMethod = httpMethod).body
  except HttpRequestError as e:
    success = false
    errorMsg = e.msg
    responseStr = ""
  except CatchableError as e:
    success = false
    errorMsg = e.msg
    responseStr = ""
  
  # Create response object using QuickJS API (not string concatenation)
  let responseObj = JS_NewObject(ctx)
  
  # Set _body property
  let bodyVal = JS_NewString(ctx, responseStr.cstring)
  discard JS_SetPropertyStr(ctx, responseObj, "_body", bodyVal)
  
  # Set ok property
  let okVal = JSValueMakeBoolean(ctx, success)
  discard JS_SetPropertyStr(ctx, responseObj, "ok", okVal)
  
  # Set status property
  let statusVal = JS_NewInt32(ctx, if success: 200 else: 0)
  discard JS_SetPropertyStr(ctx, responseObj, "status", statusVal)
  
  # Set statusText property
  let statusTextStr = if success: "OK" else: errorMsg
  let statusTextVal = JS_NewString(ctx, statusTextStr.cstring)
  discard JS_SetPropertyStr(ctx, responseObj, "statusText", statusTextVal)
  
  # Create text() method
  proc textMethod(ctx: JSContextRef, thisVal: JSValueRef, argc: cint, argv: ptr JSValueRef): JSValueRef {.cdecl.} =
    let bodyProp = JS_GetPropertyStr(ctx, thisVal, "_body")
    var cstr = JS_ToCString(ctx, bodyProp)
    var bodyStr = if cstr != nil: $cstr else: ""
    JS_FreeCString(ctx, cstr)
    JS_FreeValue(ctx, bodyProp)
    return JS_NewString(ctx, bodyStr.cstring)
  
  proc textMethodWrapper(ctx: JSContextRef, thisVal: JSValueRef, argc: cint, argv: ptr JSValueRef): JSValueRef {.cdecl.} =
    return textMethod(ctx, thisVal, argc, argv)
  
  let textFunc = JS_NewCFunction(ctx, textMethodWrapper, "text", 0)
  discard JS_SetPropertyStr(ctx, responseObj, "text", textFunc)
  
  # Create json() method
  proc jsonMethod(ctx: JSContextRef, thisVal: JSValueRef, argc: cint, argv: ptr JSValueRef): JSValueRef {.cdecl.} =
    let bodyProp = JS_GetPropertyStr(ctx, thisVal, "_body")
    var cstr = JS_ToCString(ctx, bodyProp)
    var bodyStr = if cstr != nil: $cstr else: ""
    JS_FreeCString(ctx, cstr)
    JS_FreeValue(ctx, bodyProp)
    
    # Parse JSON using QuickJS
    return qjs_parse_json(ctx, bodyStr.cstring, bodyStr.len.csize_t, "<response>")
  
  proc jsonMethodWrapper(ctx: JSContextRef, thisVal: JSValueRef, argc: cint, argv: ptr JSValueRef): JSValueRef {.cdecl.} =
    return jsonMethod(ctx, thisVal, argc, argv)
  
  let jsonFunc = JS_NewCFunction(ctx, jsonMethodWrapper, "json", 0)
  discard JS_SetPropertyStr(ctx, responseObj, "json", jsonFunc)
  
  # Create Promise.resolve(responseObj) or Promise.reject(error)
  let global = JS_GetGlobalObject(ctx)
  let promiseCtor = JS_GetPropertyStr(ctx, global, "Promise")
  let resolveFunc = JS_GetPropertyStr(ctx, promiseCtor, "resolve")
  let rejectFunc = JS_GetPropertyStr(ctx, promiseCtor, "reject")
  
  var result: JSValueRef
  if success:
    var args = [responseObj]
    result = JS_Call(ctx, resolveFunc, JS_NULL(), 1, addr args[0])
  else:
    let errorObj = JS_NewObject(ctx)
    discard JS_SetPropertyStr(ctx, errorObj, "name", JS_NewString(ctx, "Error"))
    discard JS_SetPropertyStr(ctx, errorObj, "message", JS_NewString(ctx, errorMsg.cstring))
    var args = [errorObj]
    result = JS_Call(ctx, rejectFunc, JS_NULL(), 1, addr args[0])
  
  JS_FreeValue(ctx, resolveFunc)
  JS_FreeValue(ctx, rejectFunc)
  JS_FreeValue(ctx, promiseCtor)
  JS_FreeValue(ctx, global)
  JS_FreeValue(ctx, responseObj)
  
  return result

proc installHttpModule*(runtime: Runtime) =
  ## Install the http module and fetch API
  if runtime == nil or runtime.ctx == nil:
    raise newException(RuntimeError, "Runtime not initialized")
  
  let ctx = runtime.ctx
  var httpObj = JS_NewObject(ctx)
  
  # http.get(url)
  proc httpGet(ctx: JSContextRef, thisVal: JSValueRef, argc: cint, argv: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argc < 1:
      let err = JS_NewObject(ctx)
      discard JS_SetPropertyStr(ctx, err, "name", JS_NewString(ctx, "Error"))
      discard JS_SetPropertyStr(ctx, err, "message", JS_NewString(ctx, "http.get requires a URL"))
      let rejectArgs = [err]
      let global = JS_GetGlobalObject(ctx)
      let promiseCtor = JS_GetPropertyStr(ctx, global, "Promise")
      let rejectFunc = JS_GetPropertyStr(ctx, promiseCtor, "reject")
      let result = JS_Call(ctx, rejectFunc, JS_NULL(), 1, addr rejectArgs[0])
      JS_FreeValue(ctx, rejectFunc)
      JS_FreeValue(ctx, promiseCtor)
      JS_FreeValue(ctx, global)
      JS_FreeValue(ctx, err)
      return result
    
    var cstr = JS_ToCString(ctx, cast[ptr UncheckedArray[JSValue]](argv)[0])
    let url = if cstr != nil: $cstr else: ""
    JS_FreeCString(ctx, cstr)
    
    # Get runtime from context
    let rtPtr = qjs_get_runtime_ptr_from_context(ctx)
    let rt = Runtime(ctx: ctx, rt: rtPtr, baseDir: "")
    return makeRequest(rt, ctx, "GET", url)
  
  proc httpGetWrapper(ctx: JSContextRef, thisVal: JSValueRef, argc: cint, argv: ptr JSValueRef): JSValueRef {.cdecl.} =
    return httpGet(ctx, thisVal, argc, argv)
  
  let getFunc = JS_NewCFunction(ctx, httpGetWrapper, "get", 1)
  discard JS_SetPropertyStr(ctx, httpObj, "get", getFunc)
  
  # http.post(url, body, options)
  proc httpPost(ctx: JSContextRef, thisVal: JSValueRef, argc: cint, argv: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argc < 1:
      let err = JS_NewObject(ctx)
      discard JS_SetPropertyStr(ctx, err, "name", JS_NewString(ctx, "Error"))
      discard JS_SetPropertyStr(ctx, err, "message", JS_NewString(ctx, "http.post requires a URL"))
      let rejectArgs = [err]
      let global = JS_GetGlobalObject(ctx)
      let promiseCtor = JS_GetPropertyStr(ctx, global, "Promise")
      let rejectFunc = JS_GetPropertyStr(ctx, promiseCtor, "reject")
      let result = JS_Call(ctx, rejectFunc, JS_NULL(), 1, addr rejectArgs[0])
      JS_FreeValue(ctx, rejectFunc)
      JS_FreeValue(ctx, promiseCtor)
      JS_FreeValue(ctx, global)
      JS_FreeValue(ctx, err)
      return result
    
    let args = cast[ptr UncheckedArray[JSValue]](argv)
    var cstr = JS_ToCString(ctx, args[0])
    let url = if cstr != nil: $cstr else: ""
    JS_FreeCString(ctx, cstr)
    
    var body = ""
    if argc >= 2:
      var bodyCstr = JS_ToCString(ctx, args[1])
      body = if bodyCstr != nil: $bodyCstr else: ""
      JS_FreeCString(ctx, bodyCstr)
    
    let rtPtr = qjs_get_runtime_ptr_from_context(ctx)
    let rt = Runtime(ctx: ctx, rt: rtPtr, baseDir: "")
    return makeRequest(rt, ctx, "POST", url, body)
  
  proc httpPostWrapper(ctx: JSContextRef, thisVal: JSValueRef, argc: cint, argv: ptr JSValueRef): JSValueRef {.cdecl.} =
    return httpPost(ctx, thisVal, argc, argv)
  
  let postFunc = JS_NewCFunction(ctx, httpPostWrapper, "post", 2)
  discard JS_SetPropertyStr(ctx, httpObj, "post", postFunc)
  
  # http.put(url, body)
  proc httpPut(ctx: JSContextRef, thisVal: JSValueRef, argc: cint, argv: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argc < 1:
      let err = JS_NewObject(ctx)
      discard JS_SetPropertyStr(ctx, err, "name", JS_NewString(ctx, "Error"))
      discard JS_SetPropertyStr(ctx, err, "message", JS_NewString(ctx, "http.put requires a URL"))
      let rejectArgs = [err]
      let global = JS_GetGlobalObject(ctx)
      let promiseCtor = JS_GetPropertyStr(ctx, global, "Promise")
      let rejectFunc = JS_GetPropertyStr(ctx, promiseCtor, "reject")
      let result = JS_Call(ctx, rejectFunc, JS_NULL(), 1, addr rejectArgs[0])
      JS_FreeValue(ctx, rejectFunc)
      JS_FreeValue(ctx, promiseCtor)
      JS_FreeValue(ctx, global)
      JS_FreeValue(ctx, err)
      return result
    
    let args = cast[ptr UncheckedArray[JSValue]](argv)
    var cstr = JS_ToCString(ctx, args[0])
    let url = if cstr != nil: $cstr else: ""
    JS_FreeCString(ctx, cstr)
    
    var body = ""
    if argc >= 2:
      var bodyCstr = JS_ToCString(ctx, args[1])
      body = if bodyCstr != nil: $bodyCstr else: ""
      JS_FreeCString(ctx, bodyCstr)
    
    let rtPtr = qjs_get_runtime_ptr_from_context(ctx)
    let rt = Runtime(ctx: ctx, rt: rtPtr, baseDir: "")
    return makeRequest(rt, ctx, "PUT", url, body)
  
  proc httpPutWrapper(ctx: JSContextRef, thisVal: JSValueRef, argc: cint, argv: ptr JSValueRef): JSValueRef {.cdecl.} =
    return httpPut(ctx, thisVal, argc, argv)
  
  let putFunc = JS_NewCFunction(ctx, httpPutWrapper, "put", 2)
  discard JS_SetPropertyStr(ctx, httpObj, "put", putFunc)
  
  # http.delete(url)
  proc httpDelete(ctx: JSContextRef, thisVal: JSValueRef, argc: cint, argv: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argc < 1:
      let err = JS_NewObject(ctx)
      discard JS_SetPropertyStr(ctx, err, "name", JS_NewString(ctx, "Error"))
      discard JS_SetPropertyStr(ctx, err, "message", JS_NewString(ctx, "http.delete requires a URL"))
      let rejectArgs = [err]
      let global = JS_GetGlobalObject(ctx)
      let promiseCtor = JS_GetPropertyStr(ctx, global, "Promise")
      let rejectFunc = JS_GetPropertyStr(ctx, promiseCtor, "reject")
      let result = JS_Call(ctx, rejectFunc, JS_NULL(), 1, addr rejectArgs[0])
      JS_FreeValue(ctx, rejectFunc)
      JS_FreeValue(ctx, promiseCtor)
      JS_FreeValue(ctx, global)
      JS_FreeValue(ctx, err)
      return result
    
    var cstr = JS_ToCString(ctx, cast[ptr UncheckedArray[JSValue]](argv)[0])
    let url = if cstr != nil: $cstr else: ""
    JS_FreeCString(ctx, cstr)
    
    let rtPtr = qjs_get_runtime_ptr_from_context(ctx)
    let rt = Runtime(ctx: ctx, rt: rtPtr, baseDir: "")
    return makeRequest(rt, ctx, "DELETE", url)
  
  proc httpDeleteWrapper(ctx: JSContextRef, thisVal: JSValueRef, argc: cint, argv: ptr JSValueRef): JSValueRef {.cdecl.} =
    return httpDelete(ctx, thisVal, argc, argv)
  
  let deleteFunc = JS_NewCFunction(ctx, httpDeleteWrapper, "delete", 1)
  discard JS_SetPropertyStr(ctx, httpObj, "delete", deleteFunc)
  
  # Install http module
  var global = JS_GetGlobalObject(ctx)
  discard JS_SetPropertyStr(ctx, global, "__http", httpObj)
  JS_FreeValue(ctx, global)
  
  # Global fetch API
  proc fetchWrapper(ctx: JSContextRef, thisVal: JSValueRef, argc: cint, argv: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argc < 1:
      let err = JS_NewObject(ctx)
      discard JS_SetPropertyStr(ctx, err, "name", JS_NewString(ctx, "Error"))
      discard JS_SetPropertyStr(ctx, err, "message", JS_NewString(ctx, "fetch requires a URL"))
      let rejectArgs = [err]
      let global = JS_GetGlobalObject(ctx)
      let promiseCtor = JS_GetPropertyStr(ctx, global, "Promise")
      let rejectFunc = JS_GetPropertyStr(ctx, promiseCtor, "reject")
      let result = JS_Call(ctx, rejectFunc, JS_NULL(), 1, addr rejectArgs[0])
      JS_FreeValue(ctx, rejectFunc)
      JS_FreeValue(ctx, promiseCtor)
      JS_FreeValue(ctx, global)
      JS_FreeValue(ctx, err)
      return result
    
    let args = cast[ptr UncheckedArray[JSValue]](argv)
    var cstr = JS_ToCString(ctx, args[0])
    let url = if cstr != nil: $cstr else: ""
    JS_FreeCString(ctx, cstr)
    
    var body = ""
    var httpMethod = "GET"
    
    if argc >= 2:
      let opts = args[1]
      let methodProp = JS_GetPropertyStr(ctx, opts, "method")
      if JS_IsUndefined(methodProp) == 0:
        var methodCstr = JS_ToCString(ctx, methodProp)
        if methodCstr != nil:
          httpMethod = $methodCstr
          JS_FreeCString(ctx, methodCstr)
      JS_FreeValue(ctx, methodProp)
      
      let bodyProp = JS_GetPropertyStr(ctx, opts, "body")
      if JS_IsUndefined(bodyProp) == 0:
        var bodyCstr = JS_ToCString(ctx, bodyProp)
        if bodyCstr != nil:
          body = $bodyCstr
          JS_FreeCString(ctx, bodyCstr)
      JS_FreeValue(ctx, bodyProp)
    
    let rtPtr = qjs_get_runtime_ptr_from_context(ctx)
    let rt = Runtime(ctx: ctx, rt: rtPtr, baseDir: "")
    return makeRequest(rt, ctx, httpMethod, url, body)
  
  proc fetchCFunc(ctx: JSContextRef, thisVal: JSValueRef, argc: cint, argv: ptr JSValueRef): JSValueRef {.cdecl.} =
    return fetchWrapper(ctx, thisVal, argc, argv)
  
  let fetchFunc = JS_NewCFunction(ctx, fetchCFunc, "fetch", 2)
  global = JS_GetGlobalObject(ctx)
  discard JS_SetPropertyStr(ctx, global, "fetch", fetchFunc)
  JS_FreeValue(ctx, global)
  
  let initCode = "var http = __http;"
  let initResult = JS_Eval(ctx, initCode.cstring, initCode.len.csize_t, "<http_init>", JS_EVAL_TYPE_GLOBAL.int32)
  JS_FreeValue(ctx, initResult)
