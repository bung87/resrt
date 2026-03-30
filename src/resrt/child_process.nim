## Child Process API for resrt
##
## Provides Node.js-style child_process module

import std/[osproc, streams, strutils, strformat, os, asyncdispatch]
import runtime, jsc

# Simplified implementation - execSync only for now
proc execSyncImpl*(ctx: JSContextRef, command: string, cwd: string = "", encoding: string = "utf8"): string =
  ## Execute command synchronously and return output
  
  var workingDir = if cwd.len > 0: cwd else: getCurrentDir()
  
  try:
    let (output, exitCode) = execCmdEx(command, workingDir = workingDir)
    return output
  except Exception as e:
    echo "[resrt] execSync error: ", e.msg
    return ""

proc installChildProcessModule*(runtime: Runtime) =
  ## Install child_process module
  
  let ctx = runtime.ctx
  let globalObj = JS_GetGlobalObject(ctx)
  
  # Create child_process object
  let cpObj = JS_NewObject(ctx)
  
  # child_process.execSync
  proc execSyncFn(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, 
                  argCount: csize_t, args: ptr JSValueRef, 
                  exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    
    if argCount < 1:
      return JS_NULL()
    
    let cmdVal = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let cmdCStr = JS_ToCString(ctx, cmdVal)
    let command = if cmdCStr != nil: $cmdCStr else: ""
    JS_FreeCString(ctx, cmdCStr)
    
    var cwd = ""
    var encoding = "utf8"
    
    if argCount >= 2:
      let optsVal = cast[ptr UncheckedArray[JSValueRef]](args)[1]
      # Get cwd from options
      let cwdProp = JS_GetPropertyStr(ctx, optsVal, "cwd")
      if JS_IsUndefined(cwdProp) == 0 and JS_IsNull(cwdProp) == 0:
        let cwdCStr = JS_ToCString(ctx, cwdProp)
        if cwdCStr != nil:
          cwd = $cwdCStr
          JS_FreeCString(ctx, cwdCStr)
      JS_FreeValue(ctx, cwdProp)
    
    let output = execSyncImpl(ctx, command, cwd, encoding)
    return JS_NewString(ctx, output.cstring)
  
  let execSyncName = "execSync".toJSString
  let execSyncFunc = JSObjectMakeFunctionWithCallback(ctx, execSyncName, cast[pointer](execSyncFn))
  
  # Add to child_process object
  JSObjectSetProperty(ctx, cast[JSObjectRef](cpObj.u.ptr_val), execSyncName, execSyncFunc.toJSValue, 0, cast[ptr JSValueRef](nil))
  
  # Also add to global scope
  JSObjectSetProperty(ctx, cast[JSObjectRef](globalObj.u.ptr_val), execSyncName, execSyncFunc.toJSValue, 0, cast[ptr JSValueRef](nil))
  
  JSStringRelease(execSyncName)
  
  # Set child_process as global.child_process
  discard JS_SetPropertyStr(ctx, globalObj, "child_process", cpObj)
  
  JS_FreeValue(ctx, globalObj)
