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

proc toString*(str: JSStringRef): string =
  ## Convert JSStringRef to Nim string
  if str == nil:
    return ""
  return $str

proc toJSString*(s: string): JSStringRef =
  ## Convert Nim string to JSStringRef
  return s.cstring

proc newRuntime*(baseDir: string = getCurrentDir()): Runtime =
  ## Create a new resrt runtime instance using QuickJS
  
  # Create QuickJS runtime and context
  result.rt = JS_NewRuntime()
  if result.rt == nil:
    raise newException(RuntimeError, "Failed to create QuickJS runtime")
  
  result.ctx = JS_NewContext(result.rt)
  if result.ctx == nil:
    JS_FreeRuntime(result.rt)
    raise newException(RuntimeError, "Failed to create QuickJS context")
  
  result.baseDir = baseDir
  
  # Store baseDir in global table
  gRuntimeBaseDirs[cast[pointer](result.ctx)] = baseDir
  
  # Setup global objects (exports, module, console)
  let global = JS_GetGlobalObject(result.ctx)
  
  # Create exports object
  let exports = JS_NewObject(result.ctx)
  discard JS_SetPropertyStr(result.ctx, global, "exports", exports)
  
  # Create module.exports
  let moduleObj = JS_NewObject(result.ctx)
  discard JS_SetPropertyStr(result.ctx, moduleObj, "exports", JS_DupValue(result.ctx, exports))
  discard JS_SetPropertyStr(result.ctx, global, "module", moduleObj)
  
  # Create globalThis
  discard JS_SetPropertyStr(result.ctx, global, "globalThis", JS_DupValue(result.ctx, global))

proc destroy*(runtime: Runtime) =
  ## Clean up runtime resources
  gRuntimeBaseDirs.del(cast[pointer](runtime.ctx))
  JS_FreeContext(runtime.ctx)
  JS_FreeRuntime(runtime.rt)

proc execute*(runtime: Runtime, code: string, sourceUrl: string = "<main>"): JSValueRef =
  ## Execute JavaScript code and return the result
  let flags = JS_EVAL_TYPE_GLOBAL.cint
  result = JS_Eval(runtime.ctx, code.cstring, cast[csize_t](code.len), sourceUrl.cstring, flags)
  
  if JS_IsException(result) != 0:
    let ex = JS_GetException(runtime.ctx)
    let msg = JS_ToCString(runtime.ctx, ex)
    let errorMsg = if msg != nil: $msg else: "Unknown error"
    JS_FreeCString(runtime.ctx, msg)
    JS_FreeValue(runtime.ctx, ex)
    JS_FreeValue(runtime.ctx, result)
    raise newException(RuntimeError, "JavaScript Error: " & errorMsg)

proc setGlobal*(runtime: Runtime, name: string, value: JSValueRef) =
  ## Set a global variable
  let global = JS_GetGlobalObject(runtime.ctx)
  discard JS_SetPropertyStr(runtime.ctx, global, name.cstring, JS_DupValue(runtime.ctx, value))
  JS_FreeValue(runtime.ctx, global)

proc getGlobal*(runtime: Runtime, name: string): JSValueRef =
  ## Get a global variable
  let global = JS_GetGlobalObject(runtime.ctx)
  result = JS_GetPropertyStr(runtime.ctx, global, name.cstring)
  JS_FreeValue(runtime.ctx, global)

# Value conversion helpers
proc toJSValue*(runtime: Runtime, n: int): JSValueRef =
  ## Convert Nim int to JS value
  return JS_NewInt32(runtime.ctx, n.cint)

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
  var i: cint
  if JS_ToInt32(runtime.ctx, i, value) == 0:
    return i.int
  return 0

proc toFloat*(runtime: Runtime, value: JSValueRef): float64 =
  ## Convert JS value to Nim float
  var d: cdouble
  if JS_ToFloat64(runtime.ctx, d, value) == 0:
    return d.float64
  return 0.0

proc toStr*(runtime: Runtime, value: JSValueRef): string =
  ## Convert JS value to Nim string
  let str = JS_ToCString(runtime.ctx, value)
  if str != nil:
    result = $str
    JS_FreeCString(runtime.ctx, str)
  else:
    result = ""

proc isUndefined*(runtime: Runtime, value: JSValueRef): bool =
  return JS_IsUndefined(value) != 0

proc isNull*(runtime: Runtime, value: JSValueRef): bool =
  return JS_IsNull(value) != 0

proc isNumber*(runtime: Runtime, value: JSValueRef): bool =
  return JS_IsNumber(value) != 0

proc isString*(runtime: Runtime, value: JSValueRef): bool =
  return JS_IsString(runtime.ctx, value) != 0

proc isObject*(runtime: Runtime, value: JSValueRef): bool =
  return JS_IsObject(value) != 0

proc isArray*(runtime: Runtime, value: JSValueRef): bool =
  return JS_IsArray(runtime.ctx, value) != 0
