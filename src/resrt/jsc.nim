## JavaScriptCore C API bindings for Nim
## 
## Low-level bindings to JavaScriptCore framework

when defined(macosx) or defined(ios):
  {.passL: "-framework JavaScriptCore".}
  {.emit: """
  #include <JavaScriptCore/JavaScript.h>
  """.}
elif defined(linux):
  {.passL: "-ljavascriptcoregtk-4.0".}
  {.emit: """
  #include <JavaScriptCore/JavaScript.h>
  """.}
else:
  {.error: "Platform not supported".}

## Opaque types
type
  JSContextRef* = distinct pointer
  JSGlobalContextRef* = distinct pointer
  JSContextGroupRef* = distinct pointer
  JSObjectRef* = distinct pointer
  JSValueRef* = distinct pointer
  JSStringRef* = distinct pointer
  JSClassRef* = distinct pointer

## Value types
const
  kJSTypeUndefined* = 0
  kJSTypeNull* = 1
  kJSTypeBoolean* = 2
  kJSTypeNumber* = 3
  kJSTypeString* = 4
  kJSTypeObject* = 5
  kJSTypeSymbol* = 6

## Context management
proc JSContextGroupCreate*(): JSContextGroupRef {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSContextGroupRelease*(group: JSContextGroupRef) {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSGlobalContextCreate*(globalObjectClass: JSClassRef): JSGlobalContextRef {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSGlobalContextCreateInGroup*(group: JSContextGroupRef, globalObjectClass: JSClassRef): JSGlobalContextRef {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSGlobalContextRelease*(ctx: JSGlobalContextRef) {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSContextGetGlobalObject*(ctx: JSContextRef): JSObjectRef {.importc, header: "<JavaScriptCore/JavaScript.h>".}


## Value creation
proc JSValueMakeUndefined*(ctx: JSContextRef): JSValueRef {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSValueMakeNull*(ctx: JSContextRef): JSValueRef {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSValueMakeBoolean*(ctx: JSContextRef, boolean: bool): JSValueRef {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSValueMakeNumber*(ctx: JSContextRef, number: float64): JSValueRef {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSValueMakeString*(ctx: JSContextRef, string: JSStringRef): JSValueRef {.importc, header: "<JavaScriptCore/JavaScript.h>".}

## String operations
proc JSStringCreateWithUTF8CString*(string: cstring): JSStringRef {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSStringRelease*(string: JSStringRef) {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSStringGetMaximumUTF8CStringSize*(string: JSStringRef): csize_t {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSStringGetUTF8CString*(string: JSStringRef, buffer: cstring, bufferSize: csize_t): csize_t {.importc, header: "<JavaScriptCore/JavaScript.h>".}

## Object operations
proc JSObjectMake*(ctx: JSContextRef, jsClass: JSClassRef, data: pointer): JSObjectRef {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSObjectMakeArray*(ctx: JSContextRef, argumentCount: csize_t, arguments: ptr JSValueRef, exception: ptr JSValueRef): JSObjectRef {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSObjectGetProperty*(ctx: JSContextRef, obj: JSObjectRef, propertyName: JSStringRef, exception: ptr JSValueRef): JSValueRef {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSObjectSetProperty*(ctx: JSContextRef, obj: JSObjectRef, propertyName: JSStringRef, value: JSValueRef, attributes: cuint, exception: ptr JSValueRef) {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSObjectGetPropertyAtIndex*(ctx: JSContextRef, obj: JSObjectRef, propertyIndex: cuint, exception: ptr JSValueRef): JSValueRef {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSObjectSetPropertyAtIndex*(ctx: JSContextRef, obj: JSObjectRef, propertyIndex: cuint, value: JSValueRef, exception: ptr JSValueRef) {.importc, header: "<JavaScriptCore/JavaScript.h>".}

## Function operations
proc JSObjectMakeFunctionWithCallback*(ctx: JSContextRef, name: JSStringRef, callAsFunction: pointer): JSObjectRef {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSObjectCallAsFunction*(ctx: JSContextRef, obj: JSObjectRef, thisObject: JSObjectRef, argumentCount: csize_t, arguments: ptr JSValueRef, exception: ptr JSValueRef): JSValueRef {.importc, header: "<JavaScriptCore/JavaScript.h>".}

## Script execution
proc JSEvaluateScript*(ctx: JSContextRef, script: JSStringRef, thisObject: JSObjectRef, sourceURL: JSStringRef, startingLineNumber: cint, exception: ptr JSValueRef): JSValueRef {.importc, header: "<JavaScriptCore/JavaScript.h>".}

## Type checking
proc JSValueGetType*(ctx: JSContextRef, value: JSValueRef): cint {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSValueIsUndefined*(ctx: JSContextRef, value: JSValueRef): bool {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSValueIsNull*(ctx: JSContextRef, value: JSValueRef): bool {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSValueIsBoolean*(ctx: JSContextRef, value: JSValueRef): bool {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSValueIsNumber*(ctx: JSContextRef, value: JSValueRef): bool {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSValueIsString*(ctx: JSContextRef, value: JSValueRef): bool {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSValueIsObject*(ctx: JSContextRef, value: JSValueRef): bool {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSValueIsArray*(ctx: JSContextRef, value: JSValueRef): bool {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSValueIsStrictEqual*(ctx: JSContextRef, a: JSValueRef, b: JSValueRef): bool {.importc, header: "<JavaScriptCore/JavaScript.h>".}

## Type conversion
proc JSValueToBoolean*(ctx: JSContextRef, value: JSValueRef): bool {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSValueToNumber*(ctx: JSContextRef, value: JSValueRef, exception: ptr JSValueRef): float64 {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSValueToStringCopy*(ctx: JSContextRef, value: JSValueRef, exception: ptr JSValueRef): JSStringRef {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSValueToObject*(ctx: JSContextRef, value: JSValueRef, exception: ptr JSValueRef): JSObjectRef {.importc, header: "<JavaScriptCore/JavaScript.h>".}

## GC protection
proc JSValueProtect*(ctx: JSContextRef, value: JSValueRef) {.importc, header: "<JavaScriptCore/JavaScript.h>".}
proc JSValueUnprotect*(ctx: JSContextRef, value: JSValueRef) {.importc, header: "<JavaScriptCore/JavaScript.h>".}

## GC
proc JSGarbageCollect*(ctx: JSContextRef) {.importc, header: "<JavaScriptCore/JavaScript.h>".}
