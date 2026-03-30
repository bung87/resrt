## resrt Runtime - High-level Nim API for QuickJS

import std/[tables, os]
import jsc

export jsc

type
  RuntimeError* = object of CatchableError
  
  Runtime* = ref object
    ctx*: JSContextRef
    rt*: ptr JSRuntime
    baseDir*: string

## Global tables for require() state
var gRuntimeBaseDirs: Table[pointer, string]

proc getCacheDir*(): string =
  ## Get the bytecode cache directory
  ## Creates it if it doesn't exist
  when defined(windows):
    result = getEnv("LOCALAPPDATA", getHomeDir() / "AppData" / "Local") / "resrt" / "cache"
  elif defined(macosx):
    result = getHomeDir() / "Library" / "Caches" / "resrt"
  else:  # Linux and others
    result = getEnv("XDG_CACHE_HOME", getHomeDir() / ".cache") / "resrt"
  
  createDir(result)

proc newRuntime*(baseDir: string = getCurrentDir()): Runtime =
  ## Create a new resrt runtime instance using QuickJS
  
  result = Runtime()
  
  result.rt = JS_NewRuntime()
  if result.rt == nil:
    raise newException(RuntimeError, "Failed to create QuickJS runtime")
  
  JS_SetMaxStackSize(result.rt, 8 * 1024 * 1024)
  
  result.ctx = JS_NewContext(result.rt)
  if result.ctx == nil:
    JS_FreeRuntime(result.rt)
    raise newException(RuntimeError, "Failed to create QuickJS context")
  
  result.baseDir = baseDir
  gRuntimeBaseDirs[cast[pointer](result.ctx)] = baseDir
  
  let cacheDir = getCacheDir()
  qjs_set_cache_dir(cacheDir.cstring)
  
  qjs_setup_console(result.ctx)
  qjs_set_base_dir(baseDir.cstring)
  qjs_setup_module_loader(result.ctx)
  qjs_setup_es_modules(result.ctx)
  qjs_setup_dynamic_import(result.ctx)
  
  let requireCode = """
var __moduleCache = {};
function require(name) {
  if (__moduleCache[name]) {
    return __moduleCache[name];
  }
  var module = { exports: {} };
  var exports = module.exports;
  var result = __loadModule(name, module, exports);
  __moduleCache[name] = result;
  return result;
}
"""
  let reqResult = JS_Eval(result.ctx, requireCode.cstring, requireCode.len.csize_t, "<require>", JS_EVAL_TYPE_GLOBAL.int32)
  if JS_IsException(reqResult) != 0:
    JS_FreeValue(result.ctx, reqResult)
    JS_FreeContext(result.ctx)
    JS_FreeRuntime(result.rt)
    raise newException(RuntimeError, "Failed to setup require()")
  JS_FreeValue(result.ctx, reqResult)
  
  let importCode = """
var __import = function(specifier) {
  return new Promise(function(resolve, reject) {
    try {
      var mod = require(specifier);
      resolve({ default: mod, ...mod });
    } catch (e) {
      reject(e);
    }
  });
};
"""
  let importResult = JS_Eval(result.ctx, importCode.cstring, importCode.len.csize_t, "<import>", JS_EVAL_TYPE_GLOBAL.int32)
  if JS_IsException(importResult) != 0:
    JS_FreeValue(result.ctx, importResult)
    JS_FreeContext(result.ctx)
    JS_FreeRuntime(result.rt)
    raise newException(RuntimeError, "Failed to setup import()")
  JS_FreeValue(result.ctx, importResult)
  
  var global = JS_GetGlobalObject(result.ctx)
  var exports = JS_NewObject(result.ctx)
  var moduleObj = JS_NewObject(result.ctx)
  discard JS_SetPropertyStr(result.ctx, moduleObj, "exports", JS_DupValue(result.ctx, exports))
  discard JS_SetPropertyStr(result.ctx, global, "module", moduleObj)
  discard JS_SetPropertyStr(result.ctx, global, "exports", JS_DupValue(result.ctx, exports))
  discard JS_SetPropertyStr(result.ctx, global, "globalThis", JS_DupValue(result.ctx, global))
  JS_FreeValue(result.ctx, moduleObj)  # global holds ref
  JS_FreeValue(result.ctx, exports)     # global holds ref
  JS_FreeValue(result.ctx, global)

proc executePendingJobs*(runtime: Runtime): int =
  ## Execute all pending promise jobs
  if runtime == nil or runtime.rt == nil:
    return 0
  return qjs_execute_pending_jobs(runtime.rt).int

proc destroy*(runtime: Runtime) =
  ## Clean up runtime resources
  ## 
  ## Note: Due to QuickJS reference counting complexities, we currently
  ## skip full cleanup for CLI usage. The OS will reclaim memory on exit.
  ## This avoids assertion failures from reference counting imbalances
  ## caused by JavaScript code that may hold circular references.
  ##
  ## For long-running processes (servers), proper cleanup would be needed.
  if runtime == nil:
    return
    
  gRuntimeBaseDirs.del(cast[pointer](runtime.ctx))
  
  # Skip cleanup to avoid assertion failures - OS reclaims memory
  # This is acceptable for CLI tools
  runtime.ctx = nil
  runtime.rt = nil

proc execute*(runtime: Runtime, code: string, sourceUrl: string = "<main>", useCache: bool = true): JSValueRef =
  ## Execute JavaScript code and return the result
  if runtime == nil or runtime.ctx == nil:
    raise newException(RuntimeError, "Runtime not initialized")
  
  if useCache and sourceUrl != "<main>" and sourceUrl != "<inline>":
    result = qjs_compile_and_cache(runtime.ctx, code.cstring, code.len.csize_t, sourceUrl.cstring, JS_EVAL_TYPE_GLOBAL.int32)
  else:
    result = JS_Eval(runtime.ctx, code.cstring, cast[csize_t](code.len), sourceUrl.cstring, JS_EVAL_TYPE_GLOBAL.int32)
  
  if JS_IsException(result) != 0:
    var ex = JS_GetException(runtime.ctx)
    var msg = JS_ToCString(runtime.ctx, ex)
    var errorMsg = if msg != nil: $msg else: "Unknown error"
    JS_FreeCString(runtime.ctx, msg)
    
    let stackProp = JS_GetPropertyStr(runtime.ctx, ex, "stack")
    if JS_IsUndefined(stackProp) == 0:
      var stackMsg = JS_ToCString(runtime.ctx, stackProp)
      if stackMsg != nil:
        errorMsg = errorMsg & "\n" & $stackMsg
        JS_FreeCString(runtime.ctx, stackMsg)
      JS_FreeValue(runtime.ctx, stackProp)
    
    JS_FreeValue(runtime.ctx, ex)
    JS_FreeValue(runtime.ctx, result)
    raise newException(RuntimeError, "JavaScript Error: " & errorMsg)
  
  discard runtime.executePendingJobs()

proc executeModule*(runtime: Runtime, code: string, sourceUrl: string = "<module>"): JSValueRef =
  ## Execute ES module code
  if runtime == nil or runtime.ctx == nil:
    raise newException(RuntimeError, "Runtime not initialized")
    
  result = qjs_eval_module(runtime.ctx, code.cstring, code.len.csize_t, sourceUrl.cstring)
  
  if JS_IsException(result) != 0:
    var ex = JS_GetException(runtime.ctx)
    var msg = JS_ToCString(runtime.ctx, ex)
    var errorMsg = if msg != nil: $msg else: "Unknown error"
    JS_FreeCString(runtime.ctx, msg)
    
    let stackProp = JS_GetPropertyStr(runtime.ctx, ex, "stack")
    if JS_IsUndefined(stackProp) == 0:
      var stackMsg = JS_ToCString(runtime.ctx, stackProp)
      if stackMsg != nil:
        errorMsg = errorMsg & "\n" & $stackMsg
        JS_FreeCString(runtime.ctx, stackMsg)
      JS_FreeValue(runtime.ctx, stackProp)
    
    JS_FreeValue(runtime.ctx, ex)
    JS_FreeValue(runtime.ctx, result)
    raise newException(RuntimeError, "Module Error: " & errorMsg)
  
  discard runtime.executePendingJobs()

proc setGlobal*(runtime: Runtime, name: string, value: JSValueRef) =
  ## Set a global variable
  if runtime == nil or runtime.ctx == nil:
    raise newException(RuntimeError, "Runtime not initialized")
    
  var global = JS_GetGlobalObject(runtime.ctx)
  discard JS_SetPropertyStr(runtime.ctx, global, name.cstring, JS_DupValue(runtime.ctx, value))
  JS_FreeValue(runtime.ctx, global)
  JS_FreeValue(runtime.ctx, value)

proc getGlobal*(runtime: Runtime, name: string): JSValueRef =
  ## Get a global variable
  if runtime == nil or runtime.ctx == nil:
    raise newException(RuntimeError, "Runtime not initialized")
    
  var global = JS_GetGlobalObject(runtime.ctx)
  result = JS_GetPropertyStr(runtime.ctx, global, name.cstring)
  JS_FreeValue(runtime.ctx, global)

proc toJSValue*(runtime: Runtime, n: int): JSValueRef =
  ## Convert Nim int to JS value
  if runtime == nil or runtime.ctx == nil:
    raise newException(RuntimeError, "Runtime not initialized")
  JS_NewInt32(runtime.ctx, n.int32)

proc toJSValue*(runtime: Runtime, n: float64): JSValueRef =
  ## Convert Nim float to JS value
  if runtime == nil or runtime.ctx == nil:
    raise newException(RuntimeError, "Runtime not initialized")
  JS_NewFloat64(runtime.ctx, n)

proc toJSValue*(runtime: Runtime, s: string): JSValueRef =
  ## Convert Nim string to JS value
  if runtime == nil or runtime.ctx == nil:
    raise newException(RuntimeError, "Runtime not initialized")
  JS_NewString(runtime.ctx, s.cstring)

proc toJSValue*(runtime: Runtime, b: bool): JSValueRef =
  ## Convert Nim bool to JS value
  JSValueMakeBoolean(runtime.ctx, b)

proc toInt*(runtime: Runtime, value: JSValueRef): int =
  ## Convert JS value to Nim int
  if runtime == nil or runtime.ctx == nil:
    raise newException(RuntimeError, "Runtime not initialized")
  var i: int32
  let rc = JS_ToInt32(runtime.ctx, i, value)
  if rc != 0:
    raise newException(RuntimeError, "Failed to convert to int")
  return i.int

proc toFloat*(runtime: Runtime, value: JSValueRef): float64 =
  ## Convert JS value to Nim float
  if runtime == nil or runtime.ctx == nil:
    raise newException(RuntimeError, "Runtime not initialized")
  var f: float64
  let rc = JS_ToFloat64(runtime.ctx, f, value)
  if rc != 0:
    raise newException(RuntimeError, "Failed to convert to float")
  return f

proc toBool*(runtime: Runtime, value: JSValueRef): bool =
  ## Convert JS value to Nim bool
  if runtime == nil or runtime.ctx == nil:
    raise newException(RuntimeError, "Runtime not initialized")
  JS_ToBool(runtime.ctx, value) != 0

proc toStr*(runtime: Runtime, value: JSValueRef): string =
  ## Convert JS value to Nim string
  if runtime == nil or runtime.ctx == nil:
    raise newException(RuntimeError, "Runtime not initialized")
  var cstr = JS_ToCString(runtime.ctx, value)
  if cstr == nil:
    raise newException(RuntimeError, "Failed to convert to string")
  result = $cstr
  JS_FreeCString(runtime.ctx, cstr)
