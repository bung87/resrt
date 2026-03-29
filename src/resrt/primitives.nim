## ReScript Primitive Implementations
##
## Implements the Caml_* functions that ReScript compiler generates

import std/[strutils, sequtils, tables]
import runtime

# Callback type for primitive functions
type PrimitiveCallback* = proc(ctx: JSGlobalContextRef, thisObj: JSObjectRef, args: seq[JSValueRef]): JSValueRef {.cdecl.}

var primitiveRegistry*: Table[string, Table[string, PrimitiveCallback]]

proc registerPrimitive*(moduleName, funcName: string, callback: PrimitiveCallback) =
  ## Register a primitive function
  if not primitiveRegistry.hasKey(moduleName):
    primitiveRegistry[moduleName] = initTable[string, PrimitiveCallback]()
  primitiveRegistry[moduleName][funcName] = callback

proc installPrimitives*(runtime: Runtime) =
  ## Install all primitive functions into the runtime
  
  # Caml_obj primitives
  let camlObj = JSObjectMake(runtime.ctx, nil, nil)
  runtime.setGlobal("Caml_obj", camlObj)
  
  # Caml_array primitives
  let camlArray = JSObjectMake(runtime.ctx, nil, nil)
  runtime.setGlobal("Caml_array", camlArray)
  
  # Caml_string primitives
  let camlString = JSObjectMake(runtime.ctx, nil, nil)
  runtime.setGlobal("Caml_string", camlString)
  
  # Belt_Array primitives
  let beltArray = JSObjectMake(runtime.ctx, nil, nil)
  runtime.setGlobal("Belt_Array", beltArray)
  
  # Belt_Int primitives
  let beltInt = JSObjectMake(runtime.ctx, nil, nil)
  runtime.setGlobal("Belt_Int", beltInt)

# Console implementation
proc setupConsole*(runtime: Runtime) =
  ## Setup console.log, console.error, etc.
  
  let console = JSObjectMake(runtime.ctx, nil, nil)
  
  # console.log
  proc consoleLog(ctx: JSContextRef, obj: JSObjectRef, argCount: csize_t, 
                  args: ptr JSValueRef, exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    var parts: seq[string]
    for i in 0..<argCount.int:
      let arg = cast[ptr UncheckedArray[JSValueRef]](args)[i]
      let str = JSValueToStringCopy(ctx, arg, exception)
      let maxSize = JSStringGetMaximumUTF8CStringSize(str)
      var buffer = newString(maxSize.int)
      let written = JSStringGetUTF8CString(str, buffer.cstring, maxSize)
      if written > 0:
        parts.add(buffer[0..<written.int-1])
      JSStringRelease(str)
    
    echo parts.join(" ")
    result = JSValueMakeUndefined(ctx)
  
  let logName = "log".toJSString
  let logFunc = JSObjectMakeFunctionWithCallback(runtime.ctx, logName, cast[pointer](consoleLog))
  JSObjectSetProperty(runtime.ctx, console, logName, logFunc, 0, nil)
  JSStringRelease(logName)
  
  # console.error
  proc consoleError(ctx: JSContextRef, obj: JSObjectRef, argCount: csize_t,
                    args: ptr JSValueRef, exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    var parts: seq[string]
    for i in 0..<argCount.int:
      let arg = cast[ptr UncheckedArray[JSValueRef]](args)[i]
      let str = JSValueToStringCopy(ctx, arg, exception)
      let maxSize = JSStringGetMaximumUTF8CStringSize(str)
      var buffer = newString(maxSize.int)
      let written = JSStringGetUTF8CString(str, buffer.cstring, maxSize)
      if written > 0:
        parts.add(buffer[0..<written.int-1])
      JSStringRelease(str)
    
    stderr.writeLine(parts.join(" "))
    result = JSValueMakeUndefined(ctx)
  
  let errName = "error".toJSString
  let errFunc = JSObjectMakeFunctionWithCallback(runtime.ctx, errName, cast[pointer](consoleError))
  JSObjectSetProperty(runtime.ctx, console, errName, errFunc, 0, nil)
  JSStringRelease(errName)
  
  # Set console global
  runtime.setGlobal("console", console)
