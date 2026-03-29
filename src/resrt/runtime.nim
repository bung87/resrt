## resrt Runtime - High-level Nim API

import std/[strutils, tables, os, strformat]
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
  result.ctx = JSGlobalContextCreateInGroup(result.group, cast[JSClassRef](nil))
  result.globals = initTable[string, JSValueRef]()
  
  # Setup global objects (exports, module, console)
  let ctx = cast[JSContextRef](result.ctx)
  let global = ctx.JSContextGetGlobalObject()
  
  # Create exports object
  let exports = JSObjectMake(ctx, cast[JSClassRef](nil), nil)
  let exportsName = "exports".toJSString
  JSObjectSetProperty(ctx, global, exportsName, cast[JSValueRef](exports), 0, nil)
  JSStringRelease(exportsName)
  
  # Create module.exports
  let moduleObj = JSObjectMake(ctx, cast[JSClassRef](nil), nil)
  let moduleName = "module".toJSString
  let exportsName2 = "exports".toJSString
  JSObjectSetProperty(ctx, moduleObj, exportsName2, cast[JSValueRef](exports), 0, nil)
  JSObjectSetProperty(ctx, global, moduleName, cast[JSValueRef](moduleObj), 0, nil)
  JSStringRelease(moduleName)
  JSStringRelease(exportsName2)
  
  # Create globalThis
  let globalThisName = "globalThis".toJSString
  JSObjectSetProperty(ctx, global, globalThisName, cast[JSValueRef](global), 0, nil)
  JSStringRelease(globalThisName)
  
  # Create require() stub
  proc requireStub(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef,
                   argCount: csize_t, args: ptr JSValueRef, 
                   exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    ## Stub require() function - returns modules from global or empty object
    if argCount > 0:
      let argsArray = cast[ptr UncheckedArray[JSValueRef]](args)
      let moduleName = JSValueToStringCopy(ctx, argsArray[0], exception)
      let name = moduleName.toString
      JSStringRelease(moduleName)
      
      # Map rescript stdlib paths to our global module names
      var globalName = name
      if name.contains("belt_Array"):
        globalName = "Belt_Array"
      elif name.contains("belt_Int"):
        globalName = "Belt_Int"
      elif name.contains("caml_obj"):
        globalName = "Caml_obj"
      elif name.contains("caml_array"):
        globalName = "Caml_array"
      elif name.contains("caml_int32"):
        globalName = "Caml_int32"
      elif name.contains("caml_int64"):
        globalName = "Caml_int64"
      
      # Get global object
      let globalObj = ctx.JSContextGetGlobalObject()
      
      # Try to get from global (primitives install modules there)
      let nameStr = globalName.toJSString
      let moduleObj = JSObjectGetProperty(ctx, globalObj, nameStr, exception)
      JSStringRelease(nameStr)
      
      # Check if we got something meaningful
      if JSValueIsUndefined(ctx, moduleObj) == false and 
         JSValueIsNull(ctx, moduleObj) == false:
        return moduleObj
    
    return cast[JSValueRef](JSObjectMake(ctx, cast[JSClassRef](nil), nil))
  
  let requireName = "require".toJSString
  let requireFunc = JSObjectMakeFunctionWithCallback(ctx, requireName, cast[pointer](requireStub))
  JSObjectSetProperty(ctx, global, requireName, cast[JSValueRef](requireFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(requireName)

proc destroy*(runtime: Runtime) =
  ## Clean up runtime resources
  JSGlobalContextRelease(runtime.ctx)
  JSContextGroupRelease(runtime.group)

proc execute*(runtime: Runtime, code: string, sourceUrl: string = "<main>"): JSValueRef =
  ## Execute JavaScript code and return the result
  var exception: JSValueRef = cast[JSValueRef](nil)
  let ctx = cast[JSContextRef](runtime.ctx)
  
  let script = code.toJSString
  let source = sourceUrl.toJSString
  
  result = JSEvaluateScript(ctx, script, cast[JSObjectRef](nil), source, 1, addr exception)
  
  JSStringRelease(script)
  JSStringRelease(source)
  
  if cast[pointer](exception) != nil:
    let msg = JSValueToStringCopy(ctx, exception, cast[ptr JSValueRef](nil))
    let errorMsg = msg.toString
    JSStringRelease(msg)
    raise newException(RuntimeError, "JavaScript Error: " & errorMsg)

proc setGlobal*(runtime: Runtime, name: string, value: JSValueRef) =
  ## Set a global variable
  let ctx = cast[JSContextRef](runtime.ctx)
  let global = ctx.JSContextGetGlobalObject()
  let nameStr = name.toJSString
  JSObjectSetProperty(ctx, global, nameStr, value, 0, cast[ptr JSValueRef](nil))
  JSStringRelease(nameStr)

proc getGlobal*(runtime: Runtime, name: string): JSValueRef =
  ## Get a global variable
  let ctx = cast[JSContextRef](runtime.ctx)
  let global = ctx.JSContextGetGlobalObject()
  let nameStr = name.toJSString
  result = JSObjectGetProperty(ctx, global, nameStr, cast[ptr JSValueRef](nil))
  JSStringRelease(nameStr)

# Value conversion helpers
proc toJSValue*(runtime: Runtime, n: int): JSValueRef =
  ## Convert Nim int to JS value
  let ctx = cast[JSContextRef](runtime.ctx)
  JSValueMakeNumber(ctx, n.float64)

proc toJSValue*(runtime: Runtime, n: float64): JSValueRef =
  ## Convert Nim float to JS value
  let ctx = cast[JSContextRef](runtime.ctx)
  JSValueMakeNumber(ctx, n)

proc toJSValue*(runtime: Runtime, s: string): JSValueRef =
  ## Convert Nim string to JS value
  let ctx = cast[JSContextRef](runtime.ctx)
  let str = s.toJSString
  result = JSValueMakeString(ctx, str)
  JSStringRelease(str)

proc toJSValue*(runtime: Runtime, b: bool): JSValueRef =
  ## Convert Nim bool to JS value
  let ctx = cast[JSContextRef](runtime.ctx)
  JSValueMakeBoolean(ctx, b)

proc toInt*(runtime: Runtime, value: JSValueRef): int =
  ## Convert JS value to Nim int
  let ctx = cast[JSContextRef](runtime.ctx)
  var exception: JSValueRef = cast[JSValueRef](nil)
  result = JSValueToNumber(ctx, value, addr exception).int

proc toFloat*(runtime: Runtime, value: JSValueRef): float64 =
  ## Convert JS value to Nim float
  let ctx = cast[JSContextRef](runtime.ctx)
  var exception: JSValueRef = cast[JSValueRef](nil)
  result = JSValueToNumber(ctx, value, addr exception)

proc toStr*(runtime: Runtime, value: JSValueRef): string =
  ## Convert JS value to Nim string
  let ctx = cast[JSContextRef](runtime.ctx)
  var exception: JSValueRef = cast[JSValueRef](nil)
  let str = JSValueToStringCopy(ctx, value, addr exception)
  result = str.toString
  JSStringRelease(str)

proc isUndefined*(runtime: Runtime, value: JSValueRef): bool =
  let ctx = cast[JSContextRef](runtime.ctx)
  JSValueIsUndefined(ctx, value)

proc isNull*(runtime: Runtime, value: JSValueRef): bool =
  let ctx = cast[JSContextRef](runtime.ctx)
  JSValueIsNull(ctx, value)

proc isNumber*(runtime: Runtime, value: JSValueRef): bool =
  let ctx = cast[JSContextRef](runtime.ctx)
  JSValueIsNumber(ctx, value)

proc isString*(runtime: Runtime, value: JSValueRef): bool =
  let ctx = cast[JSContextRef](runtime.ctx)
  JSValueIsString(ctx, value)

proc isObject*(runtime: Runtime, value: JSValueRef): bool =
  let ctx = cast[JSContextRef](runtime.ctx)
  JSValueIsObject(ctx, value)

proc isArray*(runtime: Runtime, value: JSValueRef): bool =
  let ctx = cast[JSContextRef](runtime.ctx)
  JSValueIsArray(ctx, value)
