## QuickJS JavaScript Engine Bindings
##
## Uses a C wrapper to handle JSValue marshaling correctly

import std/os

const quickjsDir = currentSourcePath().parentDir / "quickjs"

# Compile QuickJS and wrapper
{.passC: "-I" & quickjsDir & " -D_GNU_SOURCE -DCONFIG_VERSION='\"2021-03-27\"' -DCONFIG_BIGNUM".}
{.passL: "-lm -lpthread".}

{.compile: quickjsDir / "quickjs.c".}
{.compile: quickjsDir / "cutils.c".}
{.compile: quickjsDir / "libregexp.c".}
{.compile: quickjsDir / "libunicode.c".}
{.compile: quickjsDir / "libbf.c".}
{.compile: quickjsDir / "quickjs-libc.c".}
{.compile: currentSourcePath().parentDir / "quickjs_wrapper.c".}

const headerquickjs* = quickjsDir / "quickjs.h"

# JSValue is a 16-byte struct (union + int64 tag)
type
  JSValueUnion* {.union.} = object
    int32*: int32
    float64*: float64
    ptr_val*: pointer
  
  JSValue* = object
    u*: JSValueUnion
    tag*: int64

# Forward declarations
type
  JSRuntime* = object
  JSContext* = object
  JSObject* = object

# Type aliases for compatibility
type
  JSContextRef* = ptr JSContext
  JSObjectRef* = pointer
  JSValueRef* = JSValue
  JSStringRef* = cstring
  JSContextGroupRef* = pointer
  JSGlobalContextRef* = ptr JSContext
  JSClassRef* = pointer

const
  JS_EVAL_TYPE_GLOBAL* = 0
  JS_EVAL_TYPE_MODULE* = 1

# Wrapper function declarations
proc qjs_new_runtime*(): ptr JSRuntime {.importc.}
proc qjs_free_runtime*(rt: ptr JSRuntime) {.importc.}
proc qjs_new_context*(rt: ptr JSRuntime): ptr JSContext {.importc.}
proc qjs_free_context*(ctx: ptr JSContext) {.importc.}
proc qjs_get_global_object*(ctx: ptr JSContext): JSValue {.importc.}

# Stack size management
proc JS_SetMaxStackSize*(rt: ptr JSRuntime, stack_size: csize_t) {.importc, header: headerquickjs.}
proc JS_GetRuntime*(ctx: ptr JSContext): ptr JSRuntime {.importc, header: headerquickjs.}

# Value creation
proc qjs_new_object*(ctx: ptr JSContext): JSValue {.importc.}
proc qjs_new_array*(ctx: ptr JSContext): JSValue {.importc.}
proc qjs_new_int32*(ctx: ptr JSContext, val: int32): JSValue {.importc.}
proc qjs_new_float64*(ctx: ptr JSContext, val: float64): JSValue {.importc.}
proc qjs_new_string*(ctx: ptr JSContext, str: cstring): JSValue {.importc.}
proc qjs_new_cfunction*(ctx: ptr JSContext, fn: pointer, name: cstring, length: int32): JSValue {.importc.}

# Value operations
proc qjs_dup_value*(ctx: ptr JSContext, v: JSValue): JSValue {.importc.}
proc qjs_free_value*(ctx: ptr JSContext, v: JSValue) {.importc.}
proc qjs_get_property_str*(ctx: ptr JSContext, obj: JSValue, prop: cstring): JSValue {.importc.}
proc qjs_set_property_str*(ctx: ptr JSContext, obj: JSValue, prop: cstring, val: JSValue): int32 {.importc.}
proc qjs_get_property_uint32*(ctx: ptr JSContext, obj: JSValue, idx: uint32): JSValue {.importc.}
proc qjs_set_property_uint32*(ctx: ptr JSContext, obj: JSValue, idx: uint32, val: JSValue): int32 {.importc.}
proc qjs_call*(ctx: ptr JSContext, fn: JSValue, this_obj: JSValue, argc: int32, argv: ptr JSValue): JSValue {.importc.}

# Type checking
proc qjs_is_undefined*(v: JSValue): int32 {.importc.}
proc qjs_is_null*(v: JSValue): int32 {.importc.}
proc qjs_is_bool*(v: JSValue): int32 {.importc.}
proc qjs_is_number*(v: JSValue): int32 {.importc.}
proc qjs_is_string*(ctx: ptr JSContext, v: JSValue): int32 {.importc.}
proc qjs_is_object*(v: JSValue): int32 {.importc.}
proc qjs_is_array*(ctx: ptr JSContext, v: JSValue): int32 {.importc.}
proc qjs_is_exception*(v: JSValue): int32 {.importc.}

# Type conversion
proc qjs_to_int32*(ctx: ptr JSContext, pres: var int32, val: JSValue): int32 {.importc.}
proc qjs_to_float64*(ctx: ptr JSContext, pres: var float64, val: JSValue): int32 {.importc.}
proc qjs_to_bool*(ctx: ptr JSContext, val: JSValue): int32 {.importc.}
proc qjs_to_cstring*(ctx: ptr JSContext, val: JSValue): cstring {.importc.}
proc qjs_free_cstring*(ctx: ptr JSContext, p: cstring) {.importc.}

# Exceptions
proc qjs_get_exception*(ctx: ptr JSContext): JSValue {.importc.}

# Evaluation
proc qjs_eval*(ctx: ptr JSContext, input: cstring, len: csize_t, filename: cstring, flags: int32): JSValue {.importc.}

# Console setup
proc qjs_setup_console*(ctx: ptr JSContext) {.importc.}

# Module loader setup
proc qjs_setup_module_loader*(ctx: ptr JSContext) {.importc.}
proc qjs_set_base_dir*(dir: cstring) {.importc.}

# ES Module support
proc qjs_setup_es_modules*(ctx: ptr JSContext) {.importc.}
proc qjs_eval_module*(ctx: ptr JSContext, input: cstring, len: csize_t, filename: cstring): JSValue {.importc.}
proc qjs_setup_dynamic_import*(ctx: ptr JSContext) {.importc.}

# Promise job processing
proc qjs_execute_pending_jobs*(rt: ptr JSRuntime): cint {.importc.}
proc qjs_is_job_pending*(rt: ptr JSRuntime): cint {.importc.}

# Runtime from context
proc qjs_get_runtime_ptr_from_context*(ctx: ptr JSContext): ptr JSRuntime {.importc.}

# Additional wrappers
proc qjs_parse_json*(ctx: ptr JSContext, buf: cstring, buf_len: csize_t, filename: cstring): JSValue {.importc.}
proc qjs_new_bool*(ctx: ptr JSContext, val: cint): JSValue {.importc.}
proc qjs_define_property_value_uint32*(ctx: ptr JSContext, this_obj: JSValue, idx: uint32, val: JSValue, flags: cint): cint {.importc.}

# Exception throwing
proc qjs_throw*(ctx: ptr JSContext, val: JSValue): JSValue {.importc.}

# Bytecode caching
proc qjs_set_cache_dir*(dir: cstring) {.importc.}
proc qjs_compile_to_bytecode*(ctx: ptr JSContext, source: cstring, sourceLen: csize_t, 
                              filename: cstring, flags: int32, outLen: ptr csize_t): ptr uint8 {.importc.}
proc qjs_execute_bytecode*(ctx: ptr JSContext, bytecode: ptr uint8, len: csize_t, filename: cstring): JSValue {.importc.}
proc qjs_compile_and_cache*(ctx: ptr JSContext, source: cstring, sourceLen: csize_t,
                            filename: cstring, flags: int32): JSValue {.importc.}

# Special values
proc qjs_get_undefined*(): JSValue {.importc.}
proc qjs_get_null*(): JSValue {.importc.}
proc qjs_get_true*(): JSValue {.importc.}
proc qjs_get_false*(): JSValue {.importc.}

## Nim-friendly wrappers
proc JS_NewRuntime*(): ptr JSRuntime = qjs_new_runtime()
proc JS_FreeRuntime*(rt: ptr JSRuntime) = qjs_free_runtime(rt)
proc JS_NewContext*(rt: ptr JSRuntime): ptr JSContext = qjs_new_context(rt)
proc JS_FreeContext*(ctx: ptr JSContext) = qjs_free_context(ctx)
proc JS_GetGlobalObject*(ctx: ptr JSContext): JSValue = qjs_get_global_object(ctx)

proc JS_NewObject*(ctx: ptr JSContext): JSValue = qjs_new_object(ctx)
proc JS_NewArray*(ctx: ptr JSContext): JSValue = qjs_new_array(ctx)
proc JS_NewInt32*(ctx: ptr JSContext, val: int32): JSValue = qjs_new_int32(ctx, val)
proc JS_NewFloat64*(ctx: ptr JSContext, val: float64): JSValue = qjs_new_float64(ctx, val)
proc JS_NewString*(ctx: ptr JSContext, str: cstring): JSValue = qjs_new_string(ctx, str)
proc JS_NewCFunction*(ctx: ptr JSContext, fn: pointer, name: cstring, length: int32): JSValue = 
  qjs_new_cfunction(ctx, fn, name, length)

proc JS_DupValue*(ctx: ptr JSContext, v: JSValue): JSValue = qjs_dup_value(ctx, v)
proc JS_FreeValue*(ctx: ptr JSContext, v: JSValue) = qjs_free_value(ctx, v)

proc JS_GetPropertyStr*(ctx: ptr JSContext, obj: JSValue, prop: cstring): JSValue = 
  qjs_get_property_str(ctx, obj, prop)
proc JS_SetPropertyStr*(ctx: ptr JSContext, obj: JSValue, prop: cstring, val: JSValue): int32 = 
  qjs_set_property_str(ctx, obj, prop, val)
proc JS_GetPropertyUint32*(ctx: ptr JSContext, obj: JSValue, idx: uint32): JSValue = 
  qjs_get_property_uint32(ctx, obj, idx)
proc JS_SetPropertyUint32*(ctx: ptr JSContext, obj: JSValue, idx: uint32, val: JSValue): int32 = 
  qjs_set_property_uint32(ctx, obj, idx, val)

proc JS_IsUndefined*(v: JSValue): int32 = qjs_is_undefined(v)
proc JS_IsNull*(v: JSValue): int32 = qjs_is_null(v)
proc JS_IsBool*(v: JSValue): int32 = qjs_is_bool(v)
proc JS_IsNumber*(v: JSValue): int32 = qjs_is_number(v)
proc JS_IsString*(ctx: ptr JSContext, v: JSValue): int32 = qjs_is_string(ctx, v)
proc JS_IsObject*(v: JSValue): int32 = qjs_is_object(v)
proc JS_IsArray*(ctx: ptr JSContext, v: JSValue): int32 = qjs_is_array(ctx, v)
proc JS_IsException*(v: JSValue): int32 = qjs_is_exception(v)

proc JS_ToInt32*(ctx: ptr JSContext, pres: var int32, val: JSValue): int32 = qjs_to_int32(ctx, pres, val)
proc JS_ToFloat64*(ctx: ptr JSContext, pres: var float64, val: JSValue): int32 = qjs_to_float64(ctx, pres, val)
proc JS_ToBool*(ctx: ptr JSContext, val: JSValue): int32 = qjs_to_bool(ctx, val)
proc JS_ToCString*(ctx: ptr JSContext, val: JSValue): cstring = qjs_to_cstring(ctx, val)
proc JS_FreeCString*(ctx: ptr JSContext, p: cstring) = qjs_free_cstring(ctx, p)

proc JS_GetException*(ctx: ptr JSContext): JSValue = qjs_get_exception(ctx)

proc JS_Eval*(ctx: ptr JSContext, input: cstring, input_len: csize_t, filename: cstring, eval_flags: cint): JSValue = 
  qjs_eval(ctx, input, input_len, filename, eval_flags.int32)

# Special values - use proc calls (can't use const with union)
template JS_UNDEFINED*(): JSValue = qjs_get_undefined()
template JS_NULL*(): JSValue = qjs_get_null()
template JS_TRUE*(): JSValue = qjs_get_true()
template JS_FALSE*(): JSValue = qjs_get_false()

## QuickJS native functions
proc JS_ParseJSON*(ctx: ptr JSContext, buf: cstring, buf_len: csize_t, filename: cstring): JSValue {.importc, header: headerquickjs.}
proc JS_NewError*(ctx: ptr JSContext): JSValue {.importc, header: headerquickjs.}
proc JS_NewBool*(ctx: ptr JSContext, v: cint): JSValue {.importc, header: headerquickjs.}
proc JS_DefinePropertyValueUint32*(ctx: ptr JSContext, this_obj: JSValue, idx: uint32, val: JSValue, flags: cint): cint {.importc, header: headerquickjs.}

const JS_PROP_C_W_E* = 0x7  # configurable, writable, enumerable

## Compatibility aliases
proc JSGlobalContextCreate*(globalObjectClass: JSClassRef): JSGlobalContextRef =
  let rt = JS_NewRuntime()
  return JS_NewContext(rt)

proc JSGlobalContextRelease*(ctx: JSGlobalContextRef) =
  if ctx != nil:
    let rt = cast[ptr JSRuntime](0)  # We don't track rt separately in this wrapper
    JS_FreeContext(ctx)

proc JSContextGetGlobalObject*(ctx: JSContextRef): JSObjectRef =
  let v = JS_GetGlobalObject(ctx)
  return v.u.ptr_val

## Value creation helpers (compatibility)
proc JSValueMakeUndefined*(ctx: JSContextRef): JSValueRef = JS_UNDEFINED
proc JSValueMakeNull*(ctx: JSContextRef): JSValueRef = JS_NULL
proc JSValueMakeBoolean*(ctx: JSContextRef, b: bool): JSValueRef =
  if b: JS_TRUE else: JS_FALSE
proc JSValueMakeNumber*(ctx: JSContextRef, n: float64): JSValueRef = JS_NewFloat64(ctx, n)
proc JSValueMakeString*(ctx: JSContextRef, s: JSStringRef): JSValueRef = JS_NewString(ctx, s)

## Object operations (compatibility)
proc JSObjectMake*(ctx: JSContextRef, cls: JSClassRef, data: pointer): JSObjectRef =
  let v = JS_NewObject(ctx)
  result = v.u.ptr_val  # Objects are stored as pointer in union

proc JSObjectMakeArray*(ctx: JSContextRef, count: csize_t, args: ptr JSValueRef, exc: ptr JSValueRef): JSObjectRef =
  let v = JS_NewArray(ctx)
  result = v.u.ptr_val  # Objects are stored as pointer in union

proc JSObjectGetProperty*(ctx: JSContextRef, obj: JSObjectRef, name: JSStringRef, exc: ptr JSValueRef): JSValueRef =
  let objVal = JSValue(u: JSValueUnion(ptr_val: obj), tag: -1)  # JS_TAG_OBJECT = -1
  return JS_GetPropertyStr(ctx, objVal, name)

proc JSObjectSetProperty*(ctx: JSContextRef, obj: JSObjectRef, name: JSStringRef, val: JSValueRef, attrs: cuint, exc: ptr JSValueRef) =
  let objVal = JSValue(u: JSValueUnion(ptr_val: obj), tag: -1)
  discard JS_SetPropertyStr(ctx, objVal, name, val)

proc JSObjectGetPropertyAtIndex*(ctx: JSContextRef, obj: JSObjectRef, idx: cuint, exc: ptr JSValueRef): JSValueRef =
  let objVal = JSValue(u: JSValueUnion(ptr_val: obj), tag: -1)
  return JS_GetPropertyUint32(ctx, objVal, idx)

proc JSObjectSetPropertyAtIndex*(ctx: JSContextRef, obj: JSObjectRef, idx: cuint, val: JSValueRef, exc: ptr JSValueRef) =
  let objVal = JSValue(u: JSValueUnion(ptr_val: obj), tag: -1)
  discard JS_SetPropertyUint32(ctx, objVal, idx, val)

proc JSObjectMakeFunctionWithCallback*(ctx: JSContextRef, name: JSStringRef, fn: pointer): JSObjectRef =
  let v = JS_NewCFunction(ctx, fn, name, 0)
  result = v.u.ptr_val  # CFunction returns object, stored as pointer in union

proc toJSValue*(obj: JSObjectRef): JSValueRef =
  ## Convert JSObjectRef to JSValueRef
  if obj == nil:
    return JS_NULL()
  return JSValue(u: JSValueUnion(ptr_val: obj), tag: -1)  # JS_TAG_OBJECT = -1

proc JS_Call*(ctx: ptr JSContext, fn: JSValue, this_obj: JSValue, argc: int32, argv: ptr JSValue): JSValue =
  qjs_call(ctx, fn, this_obj, argc, argv)

proc JSObjectCallAsFunction*(ctx: JSContextRef, fn: JSObjectRef, thisObj: JSObjectRef, argc: csize_t, argv: ptr JSValueRef, exc: ptr JSValueRef): JSValueRef =
  let fnVal = JSValue(u: JSValueUnion(ptr_val: fn), tag: -1)
  let thisVal = if thisObj != nil: JSValue(u: JSValueUnion(ptr_val: thisObj), tag: -1) else: JS_UNDEFINED()
  return JS_Call(ctx, fnVal, thisVal, cast[int32](argc), argv)

## Script execution (compatibility)
proc JSEvaluateScript*(ctx: JSContextRef, script: JSStringRef, thisObj: JSObjectRef, url: JSStringRef, line: int, exc: ptr JSValueRef): JSValueRef =
  result = JS_Eval(ctx, script, cast[csize_t](len($script)), url, JS_EVAL_TYPE_GLOBAL.int32)
  if JS_IsException(result) != 0 and exc != nil:
    exc[] = JS_GetException(ctx)

## Type checking helpers (compatibility)
proc JSValueIsUndefined*(ctx: JSContextRef, value: JSValueRef): bool =
  JS_IsUndefined(value) != 0

proc JSValueIsNull*(ctx: JSContextRef, value: JSValueRef): bool =
  JS_IsNull(value) != 0

proc JSValueIsBoolean*(ctx: JSContextRef, value: JSValueRef): bool =
  JS_IsBool(value) != 0

proc JSValueIsNumber*(ctx: JSContextRef, value: JSValueRef): bool =
  JS_IsNumber(value) != 0

proc JSValueIsString*(ctx: JSContextRef, value: JSValueRef): bool =
  JS_IsString(ctx, value) != 0

proc JSValueIsObject*(ctx: JSContextRef, value: JSValueRef, exc: ptr JSValueRef): bool =
  JS_IsObject(value) != 0

proc JSValueIsArray*(ctx: JSContextRef, value: JSValueRef, exc: ptr JSValueRef): bool =
  JS_IsArray(ctx, value) != 0

## Additional JSC compatibility stubs
proc JSValueProtect*(ctx: JSContextRef, value: JSValueRef) =
  ## Protect a value from GC - not needed in QuickJS (uses reference counting)
  discard

proc JSValueToNumber*(ctx: JSContextRef, value: JSValueRef, exc: ptr JSValueRef): float64 =
  ## Convert JS value to number
  var f: float64
  if JS_ToFloat64(ctx, f, value) == 0:
    return f
  return 0.0

proc JSValueToObject*(ctx: JSContextRef, value: JSValueRef, exc: ptr JSValueRef): JSObjectRef =
  ## Convert JS value to object
  if JS_IsObject(value) != 0:
    return cast[JSObjectRef](value.u.ptr_val)
  return nil

## String handling compatibility (QuickJS uses cstrings directly)
proc JSValueToStringCopy*(ctx: JSContextRef, value: JSValueRef, exc: ptr JSValueRef): JSStringRef =
  ## Convert JS value to string - for QuickJS we just return the cstring
  ## Note: caller must free with JSStringRelease
  let cstr = JS_ToCString(ctx, value)
  if cstr != nil:
    # Duplicate since caller expects to release
    let len = len(cstr)
    let copy = cast[cstring](allocShared(len + 1))
    copyMem(copy, cstr, len + 1)
    JS_FreeCString(ctx, cstr)
    return copy
  return nil

proc JSStringRelease*(str: JSStringRef) =
  ## Release a string reference
  if str != nil:
    deallocShared(cast[pointer](str))

proc toString*(str: JSStringRef): string =
  ## Convert JSStringRef to Nim string
  if str == nil: return ""
  return $str

proc toJSString*(s: string): JSStringRef =
  ## Convert Nim string to JSStringRef
  ## SECURITY: This creates a copy that is NOT auto-freed.
  ## The caller MUST call JSStringRelease when done.
  if s.len == 0: return ""
  let copy = cast[cstring](allocShared(s.len + 1))
  copyMem(copy, s.cstring, s.len + 1)
  return copy

proc len*(s: JSStringRef): int =
  ## Get length of JS string
  if s == nil: return 0
  return len($s)
