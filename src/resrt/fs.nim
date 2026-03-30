## File System API for resrt
##
## Provides Node.js-compatible fs module with Promise-based async operations

import std/[os, strutils, sequtils]
import runtime, jsc

proc installFsModule*(runtime: Runtime) =
  ## Install fs module for file system operations
  
  let ctx = runtime.ctx
  let fs = JS_NewObject(ctx)
  let fsObj = cast[JSObjectRef](fs.u.ptr_val)
  
  # Helper to create a Promise
  proc createPromise(ctx: JSContextRef, resolveVal: JSValueRef): JSValueRef =
    let promiseCode = "Promise.resolve(arguments[0])"
    let fn = JS_Eval(ctx, promiseCode.cstring, promiseCode.len.csize_t, "<promise>", JS_EVAL_TYPE_GLOBAL.int32)
    if JS_IsException(fn) == 0:
      let fnObj = JSValue(u: JSValueUnion(ptr_val: fn.u.ptr_val), tag: -1)
      result = JS_Call(ctx, fn, JS_UNDEFINED(), 1, addr resolveVal)
      JS_FreeValue(ctx, fn)
    else:
      result = JS_UNDEFINED()
  
  # fs.readFileSync
  proc readFileSync(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, argCount: csize_t,
                    args: ptr JSValueRef, exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 1:
      return JS_NULL()
    
    let pathStr = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let pathJs = JSValueToStringCopy(ctx, pathStr, exception)
    let path = pathJs.toString
    JSStringRelease(pathJs)
    
    try:
      let content = readFile(path)
      let jsStr = content.toJSString
      result = JSValueMakeString(ctx, jsStr)
      JSStringRelease(jsStr)
    except:
      result = JS_NULL()
  
  let rfsName = "readFileSync".toJSString
  let rfsFunc = JSObjectMakeFunctionWithCallback(ctx, rfsName, cast[pointer](readFileSync))
  JSObjectSetProperty(ctx, fsObj, rfsName, rfsFunc.toJSValue, 0, cast[ptr JSValueRef](nil))
  JSStringRelease(rfsName)
  
  # fs.writeFileSync
  proc writeFileSync(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, argCount: csize_t,
                     args: ptr JSValueRef, exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 2:
      return JS_UNDEFINED()
    
    let pathStr = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let dataStr = cast[ptr UncheckedArray[JSValueRef]](args)[1]
    
    let pathJs = JSValueToStringCopy(ctx, pathStr, exception)
    let path = pathJs.toString
    JSStringRelease(pathJs)
    
    let dataJs = JSValueToStringCopy(ctx, dataStr, exception)
    let data = dataJs.toString
    JSStringRelease(dataJs)
    
    try:
      writeFile(path, data)
    except:
      discard
    
    return JS_UNDEFINED()
  
  let wfsName = "writeFileSync".toJSString
  let wfsFunc = JSObjectMakeFunctionWithCallback(ctx, wfsName, cast[pointer](writeFileSync))
  JSObjectSetProperty(ctx, fsObj, wfsName, wfsFunc.toJSValue, 0, cast[ptr JSValueRef](nil))
  JSStringRelease(wfsName)
  
  # fs.existsSync
  proc existsSync(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, argCount: csize_t,
                  args: ptr JSValueRef, exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 1:
      return JS_FALSE()
    
    let pathStr = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let pathJs = JSValueToStringCopy(ctx, pathStr, exception)
    let path = pathJs.toString
    JSStringRelease(pathJs)
    
    return JSValueMakeBoolean(ctx, fileExists(path))
  
  let esName = "existsSync".toJSString
  let esFunc = JSObjectMakeFunctionWithCallback(ctx, esName, cast[pointer](existsSync))
  JSObjectSetProperty(ctx, fsObj, esName, esFunc.toJSValue, 0, cast[ptr JSValueRef](nil))
  JSStringRelease(esName)
  
  # fs.mkdirSync
  proc mkdirSync(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, argCount: csize_t,
                 args: ptr JSValueRef, exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 1:
      return JS_UNDEFINED()
    
    let pathStr = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let pathJs = JSValueToStringCopy(ctx, pathStr, exception)
    let path = pathJs.toString
    JSStringRelease(pathJs)
    
    try:
      createDir(path)
    except:
      discard
    
    return JS_UNDEFINED()
  
  let msName = "mkdirSync".toJSString
  let msFunc = JSObjectMakeFunctionWithCallback(ctx, msName, cast[pointer](mkdirSync))
  JSObjectSetProperty(ctx, fsObj, msName, msFunc.toJSValue, 0, cast[ptr JSValueRef](nil))
  JSStringRelease(msName)
  
  # fs.readdirSync
  proc readdirSync(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, argCount: csize_t,
                   args: ptr JSValueRef, exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 1:
      return cast[JSValueRef](JSObjectMakeArray(ctx, 0, cast[ptr JSValueRef](nil), exception))
    
    let pathStr = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let pathJs = JSValueToStringCopy(ctx, pathStr, exception)
    let path = pathJs.toString
    JSStringRelease(pathJs)
    
    try:
      let entries = getCurrentDir() / path
      let files = toSeq(walkDir(entries))
      let arr = JSObjectMakeArray(ctx, 0, cast[ptr JSValueRef](nil), exception)
      
      for i, file in files:
        let name = file.path.extractFilename
        let jsName = name.toJSString
        let jsStr = JSValueMakeString(ctx, jsName)
        JSObjectSetPropertyAtIndex(ctx, arr, cuint(i), jsStr, exception)
        JSStringRelease(jsName)
      
      return cast[JSValueRef](arr)
    except:
      return cast[JSValueRef](JSObjectMakeArray(ctx, 0, cast[ptr JSValueRef](nil), exception))
  
  let rdsName = "readdirSync".toJSString
  let rdsFunc = JSObjectMakeFunctionWithCallback(ctx, rdsName, cast[pointer](readdirSync))
  JSObjectSetProperty(ctx, fsObj, rdsName, rdsFunc.toJSValue, 0, cast[ptr JSValueRef](nil))
  JSStringRelease(rdsName)
  
  # fs.promises - Promise-based async API (injected via JavaScript)
  let promisesCode = """
fs.promises = {
  readFile: function(path) {
    return new Promise(function(resolve, reject) {
      try {
        var content = fs.readFileSync(path);
        if (content === null) {
          reject(new Error('File not found: ' + path));
        } else {
          resolve(content);
        }
      } catch (e) {
        reject(e);
      }
    });
  },
  writeFile: function(path, data) {
    return new Promise(function(resolve, reject) {
      try {
        fs.writeFileSync(path, data);
        resolve(undefined);
      } catch (e) {
        reject(e);
      }
    });
  },
  mkdir: function(path) {
    return new Promise(function(resolve, reject) {
      try {
        fs.mkdirSync(path);
        resolve(undefined);
      } catch (e) {
        reject(e);
      }
    });
  }
};
"""
  runtime.setGlobal("fs", fs)
  
  # Inject fs.promises after fs is set as global
  discard JS_Eval(ctx, promisesCode.cstring, promisesCode.len.csize_t, "<fs-promises>", JS_EVAL_TYPE_GLOBAL.int32)
