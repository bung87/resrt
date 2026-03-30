## File System Module for resrt

import std/[os, strutils]
import jsc, runtime

proc installFsModule*(runtime: Runtime) =
  ## Install the fs module into the runtime
  if runtime == nil or runtime.ctx == nil:
    raise newException(RuntimeError, "Runtime not initialized")
  
  let ctx = runtime.ctx
  var fsObj = JS_NewObject(ctx)
  
  proc throwFsError(ctx: JSContextRef, msg: string): JSValueRef =
    # Throw an Error object - returns JS_EXCEPTION which signals an exception
    let errObj = JS_NewObject(ctx)
    discard JS_SetPropertyStr(ctx, errObj, "name", JS_NewString(ctx, "Error"))
    discard JS_SetPropertyStr(ctx, errObj, "message", JS_NewString(ctx, msg.cstring))
    return qjs_throw(ctx, errObj)
  
  proc readFileSync(ctx: JSContextRef, this_val: JSValueRef, argc: cint, argv: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argc < 1:
      return throwFsError(ctx, "readFileSync requires a path argument")
    
    var cstr = JS_ToCString(ctx, cast[ptr UncheckedArray[JSValue]](argv)[0])
    if cstr == nil:
      return throwFsError(ctx, "Invalid path argument")
    
    let path = $cstr
    JS_FreeCString(ctx, cstr)
    
    if not fileExists(path):
      return throwFsError(ctx, "ENOENT: no such file or directory: '" & path & "'")
    
    try:
      let content = readFile(path)
      return JS_NewString(ctx, content.cstring)
    except IOError as e:
      return throwFsError(ctx, e.msg)
  
  proc readFileSyncWrapper(ctx: JSContextRef, this_val: JSValueRef, argc: cint, argv: ptr JSValueRef): JSValueRef {.cdecl.} =
    return readFileSync(ctx, this_val, argc, argv)
  
  var readFileFunc = JS_NewCFunction(ctx, readFileSyncWrapper, "readFileSync", 1)
  discard JS_SetPropertyStr(ctx, fsObj, "readFileSync", readFileFunc)
  
  proc writeFileSync(ctx: JSContextRef, this_val: JSValueRef, argc: cint, argv: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argc < 2:
      return throwFsError(ctx, "writeFileSync requires path and data arguments")
    
    let args = cast[ptr UncheckedArray[JSValue]](argv)
    
    var cstr = JS_ToCString(ctx, args[0])
    if cstr == nil:
      return throwFsError(ctx, "Invalid path argument")
    let path = $cstr
    JS_FreeCString(ctx, cstr)
    
    var dataCstr = JS_ToCString(ctx, args[1])
    if dataCstr == nil:
      return throwFsError(ctx, "Invalid data argument")
    let data = $dataCstr
    JS_FreeCString(ctx, dataCstr)
    
    try:
      writeFile(path, data)
      return JS_UNDEFINED()
    except IOError as e:
      return throwFsError(ctx, e.msg)
  
  proc writeFileSyncWrapper(ctx: JSContextRef, this_val: JSValueRef, argc: cint, argv: ptr JSValueRef): JSValueRef {.cdecl.} =
    return writeFileSync(ctx, this_val, argc, argv)
  
  var writeFileFunc = JS_NewCFunction(ctx, writeFileSyncWrapper, "writeFileSync", 2)
  discard JS_SetPropertyStr(ctx, fsObj, "writeFileFunc", writeFileFunc)
  
  proc existsSync(ctx: JSContextRef, this_val: JSValueRef, argc: cint, argv: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argc < 1:
      return JS_FALSE()
    
    var cstr = JS_ToCString(ctx, cast[ptr UncheckedArray[JSValue]](argv)[0])
    if cstr == nil:
      return JS_FALSE()
    
    let path = $cstr
    JS_FreeCString(ctx, cstr)
    
    return qjs_new_bool(ctx, if fileExists(path) or dirExists(path): 1 else: 0)
  
  proc existsSyncWrapper(ctx: JSContextRef, this_val: JSValueRef, argc: cint, argv: ptr JSValueRef): JSValueRef {.cdecl.} =
    return existsSync(ctx, this_val, argc, argv)
  
  var existsFunc = JS_NewCFunction(ctx, existsSyncWrapper, "existsSync", 1)
  discard JS_SetPropertyStr(ctx, fsObj, "existsSync", existsFunc)
  
  proc mkdirSync(ctx: JSContextRef, this_val: JSValueRef, argc: cint, argv: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argc < 1:
      return throwFsError(ctx, "mkdirSync requires a path argument")
    
    var cstr = JS_ToCString(ctx, cast[ptr UncheckedArray[JSValue]](argv)[0])
    if cstr == nil:
      return throwFsError(ctx, "Invalid path argument")
    
    let path = $cstr
    JS_FreeCString(ctx, cstr)
    
    try:
      createDir(path)
      return JS_UNDEFINED()
    except OSError as e:
      return throwFsError(ctx, e.msg)
  
  proc mkdirSyncWrapper(ctx: JSContextRef, this_val: JSValueRef, argc: cint, argv: ptr JSValueRef): JSValueRef {.cdecl.} =
    return mkdirSync(ctx, this_val, argc, argv)
  
  var mkdirFunc = JS_NewCFunction(ctx, mkdirSyncWrapper, "mkdirSync", 1)
  discard JS_SetPropertyStr(ctx, fsObj, "mkdirSync", mkdirFunc)
  
  proc readdirSync(ctx: JSContextRef, this_val: JSValueRef, argc: cint, argv: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argc < 1:
      return throwFsError(ctx, "readdirSync requires a path argument")
    
    var cstr = JS_ToCString(ctx, cast[ptr UncheckedArray[JSValue]](argv)[0])
    if cstr == nil:
      return throwFsError(ctx, "Invalid path argument")
    
    let path = $cstr
    JS_FreeCString(ctx, cstr)
    
    if not dirExists(path):
      return throwFsError(ctx, "ENOENT: directory does not exist: '" & path & "'")
    
    try:
      let entries = getCurrentDir() / path  # Get absolute path
      var arr = JS_NewArray(ctx)
      var i = 0
      for kind, name in walkDir(path):
        var nameVal = JS_NewString(ctx, name.cstring)
        discard qjs_define_property_value_uint32(ctx, arr, cast[uint32](i), nameVal, JS_PROP_C_W_E)
        inc i
      return arr
    except OSError as e:
      return throwFsError(ctx, e.msg)
  
  proc readdirSyncWrapper(ctx: JSContextRef, this_val: JSValueRef, argc: cint, argv: ptr JSValueRef): JSValueRef {.cdecl.} =
    return readdirSync(ctx, this_val, argc, argv)
  
  var readdirFunc = JS_NewCFunction(ctx, readdirSyncWrapper, "readdirSync", 1)
  discard JS_SetPropertyStr(ctx, fsObj, "readdirSync", readdirFunc)
  
  var promisesObj = JS_NewObject(ctx)
  
  let promisesCode = """
({
  readFile: function(path, options) {
    var encoding = options && options.encoding;
    return new Promise(function(resolve, reject) {
      try {
        var content = fs.readFileSync(path);
        if (encoding === 'base64') {
          var bytes = new TextEncoder().encode(content);
          var binStr = '';
          for (var i = 0; i < bytes.length; i++) {
            binStr += String.fromCharCode(bytes[i]);
          }
          resolve(btoa(binStr));
        } else {
          resolve(content);
        }
      } catch (e) {
        reject(e);
      }
    });
  },
  writeFile: function(path, data, options) {
    return new Promise(function(resolve, reject) {
      try {
        fs.writeFileSync(path, data);
        resolve(undefined);
      } catch (e) {
        reject(e);
      }
    });
  }
})
"""
  let promResult = JS_Eval(ctx, promisesCode.cstring, promisesCode.len.csize_t, "<fs_promises>", JS_EVAL_TYPE_GLOBAL.int32)
  if JS_IsException(promResult) == 0:
    JS_FreeValue(ctx, promisesObj)
    promisesObj = promResult
  else:
    JS_FreeValue(ctx, promResult)
  
  discard JS_SetPropertyStr(ctx, fsObj, "promises", promisesObj)
  
  var global = JS_GetGlobalObject(ctx)
  discard JS_SetPropertyStr(ctx, global, "__fs", fsObj)
  JS_FreeValue(ctx, global)
  
  let initCode = "var fs = __fs;"
  let initResult = JS_Eval(ctx, initCode.cstring, initCode.len.csize_t, "<fs_init>", JS_EVAL_TYPE_GLOBAL.int32)
  JS_FreeValue(ctx, initResult)
