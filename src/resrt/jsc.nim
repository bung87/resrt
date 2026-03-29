## QuickJS JavaScript Engine Bindings
##
## This replaces the old JavaScriptCore (JSC) bindings with QuickJS.
## QuickJS is small (~1MB), fast, and cross-platform.

import std/[strutils, os]

const quickjsDir = currentSourcePath().parentDir / "quickjs"

{.passC: "-I" & quickjsDir & " -DCONFIG_VERSION='\"2021-03-27\"' -DJS_PTR64".}
{.passL: "-lm -lpthread".}

{.compile: quickjsDir / "quickjs.c".}
{.compile: quickjsDir / "cutils.c".}
{.compile: quickjsDir / "libregexp.c".}
{.compile: quickjsDir / "libunicode.c".}
{.compile: quickjsDir / "libbf.c".}
{.compile: quickjsDir / "quickjs-libc.c".}

const headerquickjs = quickjsDir / "quickjs.h"

# Import QuickJS types and functions directly from C header
type
  JSRuntime* {.importc: "JSRuntime", header: headerquickjs, incompleteStruct.} = object
  JSContext* {.importc: "JSContext", header: headerquickjs, incompleteStruct.} = object
  JSObject* {.importc: "JSObject", header: headerquickjs, incompleteStruct.} = object

# JSValue is either a pointer or uint64 depending on config
# Import it directly from C
proc JS_NewRuntime*(): ptr JSRuntime {.importc, header: headerquickjs.}
proc JS_FreeRuntime*(rt: ptr JSRuntime) {.importc, header: headerquickjs.}
proc JS_NewContext*(rt: ptr JSRuntime): ptr JSContext {.importc, header: headerquickjs.}
proc JS_FreeContext*(ctx: ptr JSContext) {.importc, header: headerquickjs.}
proc JS_GetRuntime*(ctx: ptr JSContext): ptr JSRuntime {.importc, header: headerquickjs.}
proc JS_GetGlobalObject*(ctx: ptr JSContext): pointer {.importc, header: headerquickjs.}

# For now, let's use a simplified approach - we need to handle JSValue specially
# Since JSValue definition varies, we'll use imported functions that work with it

# Evaluation
proc JS_Eval*(ctx: ptr JSContext, input: cstring, input_len: csize_t, filename: cstring, eval_flags: cint): pointer {.importc, header: headerquickjs.}

const
  JS_EVAL_TYPE_GLOBAL* = 0
  JS_EVAL_TYPE_MODULE* = 1

# Type checking (these return int 0/1)
proc JS_IsUndefined*(v: pointer): cint {.importc, header: headerquickjs.}
proc JS_IsNull*(v: pointer): cint {.importc, header: headerquickjs.}
proc JS_IsBool*(v: pointer): cint {.importc, header: headerquickjs.}
proc JS_IsNumber*(v: pointer): cint {.importc, header: headerquickjs.}
proc JS_IsString*(ctx: ptr JSContext, v: pointer): cint {.importc, header: headerquickjs.}
proc JS_IsObject*(v: pointer): cint {.importc, header: headerquickjs.}
proc JS_IsArray*(ctx: ptr JSContext, v: pointer): cint {.importc, header: headerquickjs.}
proc JS_IsException*(v: pointer): cint {.importc, header: headerquickjs.}

# Exceptions
proc JS_GetException*(ctx: ptr JSContext): pointer {.importc, header: headerquickjs.}

# String operations
proc JS_ToCString*(ctx: ptr JSContext, val: pointer): cstring {.importc, header: headerquickjs.}
proc JS_FreeCString*(ctx: ptr JSContext, p: cstring) {.importc, header: headerquickjs.}

# Value creation
proc JS_NewInt32*(ctx: ptr JSContext, val: cint): pointer {.importc, header: headerquickjs.}
proc JS_NewFloat64*(ctx: ptr JSContext, val: cdouble): pointer {.importc, header: headerquickjs.}
proc JS_NewString*(ctx: ptr JSContext, str: cstring): pointer {.importc, header: headerquickjs.}
proc JS_NewObject*(ctx: ptr JSContext): pointer {.importc, header: headerquickjs.}
proc JS_NewArray*(ctx: ptr JSContext): pointer {.importc, header: headerquickjs.}
proc JS_NewCFunction*(ctx: ptr JSContext, fn: pointer, name: cstring, length: cint): pointer {.importc, header: headerquickjs.}

# Value operations
proc JS_DupValue*(ctx: ptr JSContext, v: pointer): pointer {.importc, header: headerquickjs.}
proc JS_FreeValue*(ctx: ptr JSContext, v: pointer) {.importc, header: headerquickjs.}
proc JS_GetPropertyStr*(ctx: ptr JSContext, this_obj: pointer, prop: cstring): pointer {.importc, header: headerquickjs.}
proc JS_SetPropertyStr*(ctx: ptr JSContext, this_obj: pointer, prop: cstring, val: pointer): cint {.importc, header: headerquickjs.}
proc JS_GetPropertyUint32*(ctx: ptr JSContext, this_obj: pointer, idx: uint32): pointer {.importc, header: headerquickjs.}
proc JS_SetPropertyUint32*(ctx: ptr JSContext, this_obj: pointer, idx: uint32, val: pointer): cint {.importc, header: headerquickjs.}
proc JS_Call*(ctx: ptr JSContext, fn_obj: pointer, this_obj: pointer, argc: cint, argv: ptr pointer): pointer {.importc, header: headerquickjs.}
proc JS_StrictEq*(ctx: ptr JSContext, op1: pointer, op2: pointer): cint {.importc, header: headerquickjs.}

# Type conversion
proc JS_ToInt32*(ctx: ptr JSContext, pres: var cint, val: pointer): cint {.importc, header: headerquickjs.}
proc JS_ToFloat64*(ctx: ptr JSContext, pres: var cdouble, val: pointer): cint {.importc, header: headerquickjs.}
proc JS_ToBool*(ctx: ptr JSContext, val: pointer): cint {.importc, header: headerquickjs.}

## Type aliases for compatibility
type
  JSContextRef* = ptr JSContext
  JSObjectRef* = pointer
  JSValueRef* = pointer
  JSStringRef* = cstring
  JSContextGroupRef* = pointer
  JSGlobalContextRef* = ptr JSContext
  JSClassRef* = pointer

## Context management (compatibility layer)
proc JSContextGroupCreate*(): JSContextGroupRef = nil
proc JSContextGroupRelease*(group: JSContextGroupRef) = discard
proc JSGlobalContextCreate*(globalObjectClass: JSClassRef): JSGlobalContextRef =
  let rt = JS_NewRuntime()
  return JS_NewContext(rt)
proc JSGlobalContextCreateInGroup*(group: JSContextGroupRef, globalObjectClass: JSClassRef): JSGlobalContextRef =
  JSGlobalContextCreate(globalObjectClass)
proc JSGlobalContextRelease*(ctx: JSGlobalContextRef) =
  if ctx != nil:
    let rt = JS_GetRuntime(ctx)
    JS_FreeContext(ctx)
    JS_FreeRuntime(rt)

## Value creation helpers
proc JSValueMakeUndefined*(ctx: JSContextRef): JSValueRef = nil
proc JSValueMakeNull*(ctx: JSContextRef): JSValueRef = nil
proc JSValueMakeBoolean*(ctx: JSContextRef, b: bool): JSValueRef =
  if b: cast[pointer](1) else: cast[pointer](0)  # Simplified - actual implementation depends on JSValue representation
proc JSValueMakeNumber*(ctx: JSContextRef, n: float64): JSValueRef = JS_NewFloat64(ctx, n)
proc JSValueMakeString*(ctx: JSContextRef, s: JSStringRef): JSValueRef = JS_NewString(ctx, s)

## Object operations
proc JSObjectMake*(ctx: JSContextRef, cls: JSClassRef, data: pointer): JSObjectRef = JS_NewObject(ctx)
proc JSObjectMakeArray*(ctx: JSContextRef, count: csize_t, args: ptr JSValueRef, exc: ptr JSValueRef): JSObjectRef = JS_NewArray(ctx)
proc JSObjectGetProperty*(ctx: JSContextRef, obj: JSObjectRef, name: JSStringRef, exc: ptr JSValueRef): JSValueRef =
  return JS_GetPropertyStr(ctx, obj, name)
proc JSObjectSetProperty*(ctx: JSContextRef, obj: JSObjectRef, name: JSStringRef, val: JSValueRef, attrs: cuint, exc: ptr JSValueRef) =
  discard JS_SetPropertyStr(ctx, obj, name, val)
proc JSObjectGetPropertyAtIndex*(ctx: JSContextRef, obj: JSObjectRef, idx: cuint, exc: ptr JSValueRef): JSValueRef =
  return JS_GetPropertyUint32(ctx, obj, idx)
proc JSObjectSetPropertyAtIndex*(ctx: JSContextRef, obj: JSObjectRef, idx: cuint, val: JSValueRef, exc: ptr JSValueRef) =
  discard JS_SetPropertyUint32(ctx, obj, idx, val)
proc JSObjectMakeFunctionWithCallback*(ctx: JSContextRef, name: JSStringRef, fn: pointer): JSObjectRef =
  return JS_NewCFunction(ctx, fn, name, 0)
proc JSObjectCallAsFunction*(ctx: JSContextRef, fn: JSObjectRef, thisObj: JSObjectRef, argc: csize_t, argv: ptr JSValueRef, exc: ptr JSValueRef): JSValueRef =
  return JS_Call(ctx, fn, if thisObj != nil: thisObj else: nil, cast[cint](argc), cast[ptr pointer](argv))

## Script execution
proc JSEvaluateScript*(ctx: JSContextRef, script: JSStringRef, thisObj: JSObjectRef, url: JSStringRef, line: int, exc: ptr JSValueRef): JSValueRef =
  result = JS_Eval(ctx, script, cast[csize_t](len($script)), url, JS_EVAL_TYPE_GLOBAL.cint)
  if JS_IsException(result) != 0 and exc != nil:
    exc[] = JS_GetException(ctx)

## Type checking helpers (converting cint to bool)
proc JSValueGetType*(ctx: JSContextRef, v: JSValueRef): cint = 0  # Placeholder
proc JSValueToBoolean*(ctx: JSContextRef, v: JSValueRef): bool = JS_ToBool(ctx, v) != 0
proc JSValueToNumber*(ctx: JSContextRef, v: JSValueRef, exc: ptr JSValueRef): float64 =
  var d: cdouble
  if JS_ToFloat64(ctx, d, v) != 0:
    if exc != nil: exc[] = JS_GetException(ctx)
    return 0.0
  return d
proc JSValueToStringCopy*(ctx: JSContextRef, v: JSValueRef, exc: ptr JSValueRef): JSStringRef =
  return JS_ToCString(ctx, v)
proc JSValueToObject*(ctx: JSContextRef, v: JSValueRef, exc: ptr JSValueRef): JSObjectRef = return v

## Context helpers
proc JSContextGetGlobalObject*(ctx: JSContextRef): JSObjectRef =
  return JS_GetGlobalObject(ctx)

## String operations (compatibility)
proc JSStringCreateWithUTF8CString*(str: cstring): JSStringRef = str
proc JSStringRelease*(str: JSStringRef) = discard
proc JSStringGetMaximumUTF8CStringSize*(str: JSStringRef): csize_t =
  if str == nil: 0 else: cast[csize_t](len($str) + 1)
proc JSStringGetUTF8CString*(str: JSStringRef, buffer: cstring, size: csize_t): csize_t =
  if str == nil or buffer == nil: return 0
  let s = $str
  let n = min(s.len, size.int - 1)
  copyMem(buffer, unsafeAddr s[0], n)
  cast[ptr char](cast[int](buffer) + n)[] = '\0'
  return cast[csize_t](n + 1)

## GC (QuickJS uses refcounting mostly)
proc JSValueProtect*(ctx: JSContextRef, v: JSValueRef) = discard
proc JSValueUnprotect*(ctx: JSContextRef, v: JSValueRef) = discard
proc JSGarbageCollect*(ctx: JSContextRef) = discard
