## resrt Runtime - High-level Nim API

import std/[strutils, tables, os]
import jsc

export jsc

type
  RuntimeError* = object of CatchableError
  
  Runtime* = object
    ctx*: JSGlobalContextRef
    group*: JSContextGroupRef
    globals*: Table[string, JSValueRef]

proc toString*(str: JSStringRef): string =
  ## Convert JSStringRef to Nim string
  let maxSize = JSStringGetMaximumUTF8CStringSize(str)
  var buffer = newString(maxSize.int)
  let written = JSStringGetUTF8CString(str, buffer.cstring, maxSize)
  if written > 0:
    result = buffer[0..<written.int-1]  # -1 to exclude null terminator
  else:
    result = ""

proc toJSString*(s: string): JSStringRef =
  ## Convert Nim string to JSStringRef
  JSStringCreateWithUTF8CString(s.cstring)

proc newRuntime*(): Runtime =
  ## Create a new resrt runtime instance
  result.group = JSContextGroupCreate()
  result.ctx = JSGlobalContextCreateInGroup(result.group, nil)
  result.globals = initTable[string, JSValueRef]()
  
  # Setup global objects (exports, module, console)
  let global = result.ctx.JSContextGetGlobalObject()
  
  # Create exports object
  let exports = JSObjectMake(result.ctx, nil, nil)
  let exportsName = "exports".toJSString
  JSObjectSetProperty(result.ctx, global, exportsName, exports, 0, nil)
  JSStringRelease(exportsName)
  
  # Create module.exports
  let moduleObj = JSObjectMake(result.ctx, nil, nil)
  let moduleName = "module".toJSString
  let exportsName2 = "exports".toJSString
  JSObjectSetProperty(result.ctx, moduleObj, exportsName2, exports, 0, nil)
  JSObjectSetProperty(result.ctx, global, moduleName, moduleObj, 0, nil)
  JSStringRelease(moduleName)
  JSStringRelease(exportsName2)
  
  # Create globalThis
  let globalThisName = "globalThis".toJSString
  JSObjectSetProperty(result.ctx, global, globalThisName, global, 0, nil)
  JSStringRelease(globalThisName)

proc destroy*(runtime: Runtime) =
  ## Clean up runtime resources
  JSGlobalContextRelease(runtime.ctx)
  JSContextGroupRelease(runtime.group)

proc execute*(runtime: Runtime, code: string, sourceUrl: string = "<main>"): JSValueRef =
  ## Execute JavaScript code and return the result
  var exception: JSValueRef = nil
  
  let script = code.toJSString
  let source = sourceUrl.toJSString
  
  result = JSEvaluateScript(runtime.ctx, script, nil, source, 1, addr exception)
  
  JSStringRelease(script)
  JSStringRelease(source)
  
  if exception != nil:
    let msg = JSValueToStringCopy(runtime.ctx, exception, nil)
    let errorMsg = msg.toString
    JSStringRelease(msg)
    raise newException(RuntimeError, "JavaScript Error: " & errorMsg)

proc setGlobal*(runtime: Runtime, name: string, value: JSValueRef) =
  ## Set a global variable
  let global = runtime.ctx.JSContextGetGlobalObject()
  let nameStr = name.toJSString
  JSObjectSetProperty(runtime.ctx, global, nameStr, value, 0, nil)
  JSStringRelease(nameStr)

proc getGlobal*(runtime: Runtime, name: string): JSValueRef =
  ## Get a global variable
  let global = runtime.ctx.JSContextGetGlobalObject()
  let nameStr = name.toJSString
  result = JSObjectGetProperty(runtime.ctx, global, nameStr, nil)
  JSStringRelease(nameStr)

# Value conversion helpers
proc toJSValue*(runtime: Runtime, n: int): JSValueRef =
  ## Convert Nim int to JS value
  JSValueMakeNumber(runtime.ctx, n.float64)

proc toJSValue*(runtime: Runtime, n: float64): JSValueRef =
  ## Convert Nim float to JS value
  JSValueMakeNumber(runtime.ctx, n)

proc toJSValue*(runtime: Runtime, s: string): JSValueRef =
  ## Convert Nim string to JS value
  let str = s.toJSString
  result = JSValueMakeString(runtime.ctx, str)
  JSStringRelease(str)

proc toJSValue*(runtime: Runtime, b: bool): JSValueRef =
  ## Convert Nim bool to JS value
  JSValueMakeBoolean(runtime.ctx, b)

proc toInt*(runtime: Runtime, value: JSValueRef): int =
  ## Convert JS value to Nim int
  var exception: JSValueRef = nil
  result = JSValueToNumber(runtime.ctx, value, addr exception).int

proc toFloat*(runtime: Runtime, value: JSValueRef): float64 =
  ## Convert JS value to Nim float
  var exception: JSValueRef = nil
  result = JSValueToNumber(runtime.ctx, value, addr exception)

proc toStr*(runtime: Runtime, value: JSValueRef): string =
  ## Convert JS value to Nim string
  var exception: JSValueRef = nil
  let str = JSValueToStringCopy(runtime.ctx, value, addr exception)
  result = str.toString
  JSStringRelease(str)

proc isUndefined*(runtime: Runtime, value: JSValueRef): bool =
  JSValueIsUndefined(runtime.ctx, value)

proc isNull*(runtime: Runtime, value: JSValueRef): bool =
  JSValueIsNull(runtime.ctx, value)

proc isNumber*(runtime: Runtime, value: JSValueRef): bool =
  JSValueIsNumber(runtime.ctx, value)

proc isString*(runtime: Runtime, value: JSValueRef): bool =
  JSValueIsString(runtime.ctx, value)

proc isObject*(runtime: Runtime, value: JSValueRef): bool =
  JSValueIsObject(runtime.ctx, value)

proc isArray*(runtime: Runtime, value: JSValueRef): bool =
  JSValueIsArray(runtime.ctx, value)
