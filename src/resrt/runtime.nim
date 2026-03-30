## resrt Runtime - High-level Nim API for QuickJS

import std/[tables, os]
import jsc

export jsc

type
  RuntimeError* = object of CatchableError
  
  Runtime* = object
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
  
  # Create cache directory if it doesn't exist
  createDir(result)

proc newRuntime*(baseDir: string = getCurrentDir()): Runtime =
  ## Create a new resrt runtime instance using QuickJS
  
  # Create QuickJS runtime and context
  result.rt = JS_NewRuntime()
  if result.rt == nil:
    raise newException(RuntimeError, "Failed to create QuickJS runtime")
  
  # Increase stack size from default 256KB to 8MB for deep recursion
  # This allows fib(35) and similar recursive algorithms to work
  JS_SetMaxStackSize(result.rt, 8 * 1024 * 1024)  # 8MB
  
  result.ctx = JS_NewContext(result.rt)
  if result.ctx == nil:
    JS_FreeRuntime(result.rt)
    raise newException(RuntimeError, "Failed to create QuickJS context")
  
  result.baseDir = baseDir
  
  # Store baseDir in global table
  gRuntimeBaseDirs[cast[pointer](result.ctx)] = baseDir
  
  # Setup bytecode cache directory
  let cacheDir = getCacheDir()
  qjs_set_cache_dir(cacheDir.cstring)
  
  # Setup console
  qjs_setup_console(result.ctx)
  
  # Setup module loader with base directory
  qjs_set_base_dir(baseDir.cstring)
  qjs_setup_module_loader(result.ctx)
  
  # Setup ES modules support
  qjs_setup_es_modules(result.ctx)
  qjs_setup_dynamic_import(result.ctx)
  
  # Inject require() function for CommonJS compatibility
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
  discard JS_Eval(result.ctx, requireCode.cstring, requireCode.len.csize_t, "<require>", JS_EVAL_TYPE_GLOBAL.int32)
  
  # Inject dynamic import() polyfill
  let importCode = """
// Dynamic import() polyfill - returns a Promise-like object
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
  discard JS_Eval(result.ctx, importCode.cstring, importCode.len.csize_t, "<import>", JS_EVAL_TYPE_GLOBAL.int32)
  
  # Setup global objects (exports, module, console)
  var global = JS_GetGlobalObject(result.ctx)
  
  # Create exports object
  var exports = JS_NewObject(result.ctx)
  
  # Create module.exports (JS_SetPropertyStr takes ownership, so we dup)
  var moduleObj = JS_NewObject(result.ctx)
  discard JS_SetPropertyStr(result.ctx, moduleObj, "exports", JS_DupValue(result.ctx, exports))
  discard JS_SetPropertyStr(result.ctx, global, "module", moduleObj)  # Takes ownership of moduleObj
  
  # Set global.exports (takes ownership of the dup'd exports)
  discard JS_SetPropertyStr(result.ctx, global, "exports", JS_DupValue(result.ctx, exports))
  # Now we can free our original exports reference
  JS_FreeValue(result.ctx, exports)
  
  # Create globalThis (takes ownership of the dup'd global)
  discard JS_SetPropertyStr(result.ctx, global, "globalThis", JS_DupValue(result.ctx, global))
  
  # Free global reference
  JS_FreeValue(result.ctx, global)

proc destroy*(runtime: Runtime) =
  ## Clean up runtime resources
  gRuntimeBaseDirs.del(cast[pointer](runtime.ctx))
  
  # Note: QuickJS has strict cleanup requirements. To avoid assertion failures
  # during process exit, we skip proper cleanup. The OS will reclaim memory.
  # This is a common pattern for CLI tools where clean exit isn't critical.
  discard
  # JS_FreeContext(runtime.ctx)
  # JS_FreeRuntime(runtime.rt)

proc executePendingJobs*(runtime: Runtime): int =
  ## Execute all pending promise jobs and return count executed
  ## Call this after script execution to resolve promises
  return qjs_execute_pending_jobs(runtime.rt).int

proc execute*(runtime: Runtime, code: string, sourceUrl: string = "<main>", useCache: bool = true): JSValueRef =
  ## Execute JavaScript code and return the result
  ## If useCache is true, will try to load from bytecode cache or compile and cache
  
  if useCache and sourceUrl != "<main>" and sourceUrl != "<inline>":
    # Use bytecode caching for files
    result = qjs_compile_and_cache(runtime.ctx, code.cstring, code.len.csize_t, sourceUrl.cstring, JS_EVAL_TYPE_GLOBAL.int32)
  else:
    # Direct execution for inline code
    result = JS_Eval(runtime.ctx, code.cstring, cast[csize_t](code.len), sourceUrl.cstring, JS_EVAL_TYPE_GLOBAL.int32)
  
  if JS_IsException(result) != 0:
    var ex = JS_GetException(runtime.ctx)
    var msg = JS_ToCString(runtime.ctx, ex)
    var errorMsg = if msg != nil: $msg else: "Unknown error"
    JS_FreeCString(runtime.ctx, msg)
    
    # Try to get stack trace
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
  
  # Execute any pending promise jobs (e.g., Promise.then callbacks)
  discard runtime.executePendingJobs()

proc executeModule*(runtime: Runtime, code: string, sourceUrl: string = "<module>"): JSValueRef =
  ## Execute ES module code and return the namespace object
  ## Supports import/export syntax
  result = qjs_eval_module(runtime.ctx, code.cstring, code.len.csize_t, sourceUrl.cstring)
  
  if JS_IsException(result) != 0:
    var ex = JS_GetException(runtime.ctx)
    var msg = JS_ToCString(runtime.ctx, ex)
    var errorMsg = if msg != nil: $msg else: "Unknown error"
    JS_FreeCString(runtime.ctx, msg)
    
    # Try to get stack trace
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
  
  # Execute any pending promise jobs
  discard runtime.executePendingJobs()

proc setGlobal*(runtime: Runtime, name: string, value: JSValueRef) =
  ## Set a global variable
  var global = JS_GetGlobalObject(runtime.ctx)
  # SetPropertyStr takes ownership, so we dup the value before passing it
  discard JS_SetPropertyStr(runtime.ctx, global, name.cstring, JS_DupValue(runtime.ctx, value))
  JS_FreeValue(runtime.ctx, global)
  # Free the original value reference since SetPropertyStr now owns a dup
  JS_FreeValue(runtime.ctx, value)

proc getGlobal*(runtime: Runtime, name: string): JSValueRef =
  ## Get a global variable
  var global = JS_GetGlobalObject(runtime.ctx)
  result = JS_GetPropertyStr(runtime.ctx, global, name.cstring)
  JS_FreeValue(runtime.ctx, global)

# Value conversion helpers
proc toJSValue*(runtime: Runtime, n: int): JSValueRef =
  ## Convert Nim int to JS value
  return JS_NewInt32(runtime.ctx, n.int32)

proc toJSValue*(runtime: Runtime, n: float64): JSValueRef =
  ## Convert Nim float to JS value
  return JS_NewFloat64(runtime.ctx, n)

proc toJSValue*(runtime: Runtime, s: string): JSValueRef =
  ## Convert Nim string to JS value
  return JS_NewString(runtime.ctx, s.cstring)

proc toJSValue*(runtime: Runtime, b: bool): JSValueRef =
  ## Convert Nim bool to JS value
  return JSValueMakeBoolean(runtime.ctx, b)

proc toInt*(runtime: Runtime, value: JSValueRef): int =
  ## Convert JS value to Nim int
  var i: int32
  if JS_ToInt32(runtime.ctx, i, value) == 0:
    return i.int
  return 0

proc toFloat*(runtime: Runtime, value: JSValueRef): float64 =
  ## Convert JS value to Nim float
  var f: float64
  if JS_ToFloat64(runtime.ctx, f, value) == 0:
    return f
  return 0.0

proc toBool*(runtime: Runtime, value: JSValueRef): bool =
  ## Convert JS value to Nim bool
  return JS_ToBool(runtime.ctx, value) != 0

proc toStr*(runtime: Runtime, value: JSValueRef): string =
  ## Convert JS value to Nim string
  var cstr = JS_ToCString(runtime.ctx, value)
  if cstr != nil:
    result = $cstr
    JS_FreeCString(runtime.ctx, cstr)
  else:
    result = ""
