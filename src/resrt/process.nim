## Process API for resrt
##
## Provides Node.js-style process object

import std/[os, strutils, strformat]
import runtime, jsc

proc installProcessModule*(runtime: Runtime) =
  ## Install process API
  
  let ctx = runtime.ctx
  
  # Get global object
  let globalObj = JS_GetGlobalObject(ctx)
  
  # Create process object
  let processObj = JS_NewObject(ctx)
  
  # process.argv - command line arguments
  var argvArray = JS_NewArray(ctx)
  let args = commandLineParams()
  for i, arg in args:
    discard JS_SetPropertyUint32(ctx, argvArray, uint32(i), JS_NewString(ctx, arg.cstring))
  discard JS_SetPropertyStr(ctx, processObj, "argv", argvArray)
  
  # process.env - environment variables
  let envObj = JS_NewObject(ctx)
  for (key, val) in envPairs():
    discard JS_SetPropertyStr(ctx, envObj, key.cstring, JS_NewString(ctx, val.cstring))
  discard JS_SetPropertyStr(ctx, processObj, "env", envObj)
  
  # process.cwd() - current working directory
  proc cwdFn(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, 
             argCount: csize_t, args: ptr JSValueRef, 
             exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    return JS_NewString(ctx, getCurrentDir().cstring)
  
  let cwdName = "cwd".toJSString
  let cwdFunc = JSObjectMakeFunctionWithCallback(ctx, cwdName, cast[pointer](cwdFn))
  JSObjectSetProperty(ctx, cast[JSObjectRef](processObj.u.ptr_val), cwdName, cwdFunc.toJSValue, 0, cast[ptr JSValueRef](nil))
  JSStringRelease(cwdName)
  
  # process.exit(code) - exit the process
  proc exitFn(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, 
              argCount: csize_t, args: ptr JSValueRef, 
              exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    var exitCode = 0
    if argCount >= 1:
      let codeVal = cast[ptr UncheckedArray[JSValueRef]](args)[0]
      var codeInt: int32
      discard JS_ToInt32(ctx, codeInt, codeVal)
      exitCode = codeInt.int
    quit(exitCode)
  
  let exitName = "exit".toJSString
  let exitFunc = JSObjectMakeFunctionWithCallback(ctx, exitName, cast[pointer](exitFn))
  JSObjectSetProperty(ctx, cast[JSObjectRef](processObj.u.ptr_val), exitName, exitFunc.toJSValue, 0, cast[ptr JSValueRef](nil))
  JSStringRelease(exitName)
  
  # process.pid - process ID
  discard JS_SetPropertyStr(ctx, processObj, "pid", JS_NewInt32(ctx, int32(getCurrentProcessId())))
  
  # process.platform
  when defined(macosx):
    discard JS_SetPropertyStr(ctx, processObj, "platform", JS_NewString(ctx, "darwin"))
  elif defined(linux):
    discard JS_SetPropertyStr(ctx, processObj, "platform", JS_NewString(ctx, "linux"))
  elif defined(windows):
    discard JS_SetPropertyStr(ctx, processObj, "platform", JS_NewString(ctx, "win32"))
  else:
    discard JS_SetPropertyStr(ctx, processObj, "platform", JS_NewString(ctx, "unknown"))
  
  # process.version - Node.js compatibility
  discard JS_SetPropertyStr(ctx, processObj, "version", JS_NewString(ctx, "v20.0.0-resrt"))
  
  # Set process as global
  discard JS_SetPropertyStr(ctx, globalObj, "process", processObj)
  
  JS_FreeValue(ctx, globalObj)
