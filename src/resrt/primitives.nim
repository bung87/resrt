## ReScript Primitive Implementations
##
## Implements the Caml_* functions that ReScript compiler generates

import std/[strutils, sequtils, tables, math]
import runtime

# Console implementation
proc setupConsole*(runtime: Runtime) =
  ## Setup console.log, console.error, etc.
  
  proc consoleLog(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef,
                  argCount: csize_t, args: ptr JSValueRef, 
                  exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    ## console.log implementation
    if argCount == 0:
      echo ""
      return JSValueMakeUndefined(ctx)
    
    var parts: seq[string]
    let argsArray = cast[ptr UncheckedArray[JSValueRef]](args)
    for i in 0..<argCount.int:
      let arg = argsArray[i]
      # Convert to string
      let str = JSValueToStringCopy(ctx, arg, exception)
      parts.add(str.toString)
      JSStringRelease(str)
    
    echo parts.join(" ")
    result = JSValueMakeUndefined(ctx)
  
  let ctx = cast[JSContextRef](runtime.ctx)
  let console = JSObjectMake(ctx, cast[JSClassRef](nil), nil)
  
  # console.log
  let logName = "log".toJSString
  let logFunc = JSObjectMakeFunctionWithCallback(ctx, logName, cast[pointer](consoleLog))
  JSObjectSetProperty(ctx, console, logName, cast[JSValueRef](logFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(logName)
  
  # console.error (same implementation)
  let errName = "error".toJSString
  let errFunc = JSObjectMakeFunctionWithCallback(ctx, errName, cast[pointer](consoleLog))
  JSObjectSetProperty(ctx, console, errName, cast[JSValueRef](errFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(errName)
  
  runtime.setGlobal("console", cast[JSValueRef](console))

# Caml_obj primitives
proc installCamlObj*(runtime: Runtime) =
  ## Install Caml_obj (object operations)
  
  let ctx = cast[JSContextRef](runtime.ctx)
  let camlObj = JSObjectMake(ctx, cast[JSClassRef](nil), nil)
  
  # caml_obj_dup - deep copy
  proc camlObjDup(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef,
                  argCount: csize_t, args: ptr JSValueRef, 
                  exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 1:
      return JSValueMakeUndefined(ctx)
    
    let arg = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    
    # For primitives, return as-is
    if JSValueIsObject(ctx, arg) == false:
      return arg
    
    # For objects, create a shallow copy (simplified)
    let src = JSValueToObject(ctx, arg, exception)
    let dst = JSObjectMake(ctx, cast[JSClassRef](nil), nil)
    
    # Copy properties
    # Note: Full implementation would enumerate all properties
    result = cast[JSValueRef](dst)
  
  let dupName = "caml_obj_dup".toJSString
  let dupFunc = JSObjectMakeFunctionWithCallback(ctx, dupName, cast[pointer](camlObjDup))
  JSObjectSetProperty(ctx, camlObj, dupName, cast[JSValueRef](dupFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(dupName)
  
  # caml_obj_equal - deep equality
  proc camlObjEqual(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef,
                    argCount: csize_t, args: ptr JSValueRef, 
                    exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 2:
      return JSValueMakeBoolean(ctx, true)
    
    let a = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let b = cast[ptr UncheckedArray[JSValueRef]](args)[1]
    
    # Use strict equality
    let equal = JSValueIsStrictEqual(ctx, a, b)
    return JSValueMakeBoolean(ctx, equal)
  
  let eqName = "caml_obj_equal".toJSString
  let eqFunc = JSObjectMakeFunctionWithCallback(ctx, eqName, cast[pointer](camlObjEqual))
  JSObjectSetProperty(ctx, camlObj, eqName, cast[JSValueRef](eqFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(eqName)
  
  runtime.setGlobal("Caml_obj", cast[JSValueRef](camlObj))

# Caml_array primitives
proc installCamlArray*(runtime: Runtime) =
  ## Install Caml_array (array operations)
  
  let ctx = cast[JSContextRef](runtime.ctx)
  let camlArray = JSObjectMake(ctx, cast[JSClassRef](nil), nil)
  
  # caml_array_sub
  proc camlArraySub(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef,
                    argCount: csize_t, args: ptr JSValueRef, 
                    exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 3:
      return cast[JSValueRef](JSObjectMakeArray(ctx, 0, cast[ptr JSValueRef](nil), exception))
    
    let arr = JSValueToObject(ctx, cast[ptr UncheckedArray[JSValueRef]](args)[0], exception)
    let offset = JSValueToNumber(ctx, cast[ptr UncheckedArray[JSValueRef]](args)[1], exception).int
    let len = JSValueToNumber(ctx, cast[ptr UncheckedArray[JSValueRef]](args)[2], exception).int
    
    let resultArr = JSObjectMakeArray(ctx, 0, cast[ptr JSValueRef](nil), exception)
    for i in 0..<len:
      let item = JSObjectGetPropertyAtIndex(ctx, arr, cuint(offset + i), exception)
      JSObjectSetPropertyAtIndex(ctx, resultArr, cuint(i), item, exception)
    
    # Set length
    let lenName = "length".toJSString
    JSObjectSetProperty(ctx, resultArr, lenName, JSValueMakeNumber(ctx, len.float64), 0, exception)
    JSStringRelease(lenName)
    
    return cast[JSValueRef](resultArr)
  
  let subName = "caml_array_sub".toJSString
  let subFunc = JSObjectMakeFunctionWithCallback(ctx, subName, cast[pointer](camlArraySub))
  JSObjectSetProperty(ctx, camlArray, subName, cast[JSValueRef](subFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(subName)
  
  # caml_array_concat
  proc camlArrayConcat(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef,
                       argCount: csize_t, args: ptr JSValueRef, 
                       exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 1:
      return cast[JSValueRef](JSObjectMakeArray(ctx, 0, cast[ptr JSValueRef](nil), exception))
    
    let arrays = JSValueToObject(ctx, cast[ptr UncheckedArray[JSValueRef]](args)[0], exception)
    
    # Get number of arrays
    let lenName = "length".toJSString
    let lenVal = JSObjectGetProperty(ctx, arrays, lenName, exception)
    let numArrays = JSValueToNumber(ctx, lenVal, exception).int
    JSStringRelease(lenName)
    
    let resultArr = JSObjectMakeArray(ctx, 0, cast[ptr JSValueRef](nil), exception)
    var resultIndex: cuint = 0
    
    for i in 0..<numArrays:
      let arr = JSObjectGetPropertyAtIndex(ctx, arrays, cuint(i), exception)
      if JSValueIsObject(ctx, arr) == false:
        continue
      
      let srcArr = JSValueToObject(ctx, arr, exception)
      let srcLenVal = JSObjectGetProperty(ctx, srcArr, lenName, exception)
      let srcLen = JSValueToNumber(ctx, srcLenVal, exception).int
      
      for j in 0..<srcLen:
        let item = JSObjectGetPropertyAtIndex(ctx, srcArr, cuint(j), exception)
        JSObjectSetPropertyAtIndex(ctx, resultArr, resultIndex, item, exception)
        resultIndex += 1
    
    JSStringRelease(lenName)
    return cast[JSValueRef](resultArr)
  
  let concatName = "caml_array_concat".toJSString
  let concatFunc = JSObjectMakeFunctionWithCallback(ctx, concatName, cast[pointer](camlArrayConcat))
  JSObjectSetProperty(ctx, camlArray, concatName, cast[JSValueRef](concatFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(concatName)
  
  runtime.setGlobal("Caml_array", cast[JSValueRef](camlArray))

# Belt_Array primitives
proc installBeltArray*(runtime: Runtime) =
  ## Install Belt_Array (Belt standard library)
  
  let ctx = cast[JSContextRef](runtime.ctx)
  let beltArray = JSObjectMake(ctx, cast[JSClassRef](nil), nil)
  
  # Belt.Array.map
  proc beltArrayMap(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef,
                    argCount: csize_t, args: ptr JSValueRef, 
                    exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 2:
      return cast[JSValueRef](JSObjectMakeArray(ctx, 0, cast[ptr JSValueRef](nil), exception))
    
    let arr = JSValueToObject(ctx, cast[ptr UncheckedArray[JSValueRef]](args)[0], exception)
    let callback = JSValueToObject(ctx, cast[ptr UncheckedArray[JSValueRef]](args)[1], exception)
    
    let lenName = "length".toJSString
    let lenVal = JSObjectGetProperty(ctx, arr, lenName, exception)
    let len = JSValueToNumber(ctx, lenVal, exception).int
    JSStringRelease(lenName)
    
    let resultArr = JSObjectMakeArray(ctx, 0, cast[ptr JSValueRef](nil), exception)
    
    for i in 0..<len:
      let item = JSObjectGetPropertyAtIndex(ctx, arr, cuint(i), exception)
      let cbResult = JSObjectCallAsFunction(ctx, callback, cast[JSObjectRef](nil), 1, addr item, exception)
      JSObjectSetPropertyAtIndex(ctx, resultArr, cuint(i), cbResult, exception)
    
    return cast[JSValueRef](resultArr)
  
  let mapName = "map".toJSString
  let mapFunc = JSObjectMakeFunctionWithCallback(ctx, mapName, cast[pointer](beltArrayMap))
  JSObjectSetProperty(ctx, beltArray, mapName, cast[JSValueRef](mapFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(mapName)
  
  # Belt.Array.reduce
  proc beltArrayReduce(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef,
                       argCount: csize_t, args: ptr JSValueRef, 
                       exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 3:
      return JSValueMakeUndefined(ctx)
    
    let arr = JSValueToObject(ctx, cast[ptr UncheckedArray[JSValueRef]](args)[0], exception)
    let initial = cast[ptr UncheckedArray[JSValueRef]](args)[1]
    let callback = JSValueToObject(ctx, cast[ptr UncheckedArray[JSValueRef]](args)[2], exception)
    
    let lenName = "length".toJSString
    let lenVal = JSObjectGetProperty(ctx, arr, lenName, exception)
    let len = JSValueToNumber(ctx, lenVal, exception).int
    JSStringRelease(lenName)
    
    var acc = initial
    for i in 0..<len:
      let item = JSObjectGetPropertyAtIndex(ctx, arr, cuint(i), exception)
      var cbArgs: array[2, JSValueRef] = [acc, item]
      acc = JSObjectCallAsFunction(ctx, callback, cast[JSObjectRef](nil), 2, addr cbArgs[0], exception)
    
    return acc
  
  let reduceName = "reduce".toJSString
  let reduceFunc = JSObjectMakeFunctionWithCallback(ctx, reduceName, cast[pointer](beltArrayReduce))
  JSObjectSetProperty(ctx, beltArray, reduceName, cast[JSValueRef](reduceFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(reduceName)
  
  # Belt.Array.makeBy
  proc beltArrayMakeBy(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef,
                       argCount: csize_t, args: ptr JSValueRef, 
                       exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 2:
      return cast[JSValueRef](JSObjectMakeArray(ctx, 0, cast[ptr JSValueRef](nil), exception))
    
    let len = JSValueToNumber(ctx, cast[ptr UncheckedArray[JSValueRef]](args)[0], exception).int
    let callback = JSValueToObject(ctx, cast[ptr UncheckedArray[JSValueRef]](args)[1], exception)
    
    let resultArr = JSObjectMakeArray(ctx, 0, cast[ptr JSValueRef](nil), exception)
    
    for i in 0..<len:
      let idxVal = JSValueMakeNumber(ctx, float64(i))
      let cbResult = JSObjectCallAsFunction(ctx, callback, cast[JSObjectRef](nil), 1, addr idxVal, exception)
      JSObjectSetPropertyAtIndex(ctx, resultArr, cuint(i), cbResult, exception)
    
    return cast[JSValueRef](resultArr)
  
  let makeByName = "makeBy".toJSString
  let makeByFunc = JSObjectMakeFunctionWithCallback(ctx, makeByName, cast[pointer](beltArrayMakeBy))
  JSObjectSetProperty(ctx, beltArray, makeByName, cast[JSValueRef](makeByFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(makeByName)
  
  runtime.setGlobal("Belt_Array", cast[JSValueRef](beltArray))

# Belt_Int primitives
proc installBeltInt*(runtime: Runtime) =
  ## Install Belt_Int
  
  let ctx = cast[JSContextRef](runtime.ctx)
  let beltInt = JSObjectMake(ctx, cast[JSClassRef](nil), nil)
  
  # Belt.Int.toString
  proc beltIntToString(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef,
                       argCount: csize_t, args: ptr JSValueRef, 
                       exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 1:
      let s = "0".toJSString
      result = JSValueMakeString(ctx, s)
      JSStringRelease(s)
      return result
    
    let n = JSValueToNumber(ctx, cast[ptr UncheckedArray[JSValueRef]](args)[0], exception).int
    let s = $n
    let jsStr = s.toJSString
    result = JSValueMakeString(ctx, jsStr)
    JSStringRelease(jsStr)
  
  let toStrName = "toString".toJSString
  let toStrFunc = JSObjectMakeFunctionWithCallback(ctx, toStrName, cast[pointer](beltIntToString))
  JSObjectSetProperty(ctx, beltInt, toStrName, cast[JSValueRef](toStrFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(toStrName)
  
  runtime.setGlobal("Belt_Int", cast[JSValueRef](beltInt))

# Caml_int32 primitives
proc installCamlInt32*(runtime: Runtime) =
  ## Install Caml_int32
  
  let ctx = cast[JSContextRef](runtime.ctx)
  let camlInt32 = JSObjectMake(ctx, cast[JSClassRef](nil), nil)
  
  # div
  proc camlInt32Div(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef,
                    argCount: csize_t, args: ptr JSValueRef, 
                    exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 2:
      return JSValueMakeNumber(ctx, 0)
    
    let a = JSValueToNumber(ctx, cast[ptr UncheckedArray[JSValueRef]](args)[0], exception).int
    let b = JSValueToNumber(ctx, cast[ptr UncheckedArray[JSValueRef]](args)[1], exception).int
    
    if b == 0:
      return JSValueMakeNumber(ctx, 0)
    
    return JSValueMakeNumber(ctx, (a div b).float64)
  
  let divName = "div".toJSString
  let divFunc = JSObjectMakeFunctionWithCallback(ctx, divName, cast[pointer](camlInt32Div))
  JSObjectSetProperty(ctx, camlInt32, divName, cast[JSValueRef](divFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(divName)
  
  runtime.setGlobal("Caml_int32", cast[JSValueRef](camlInt32))

# Caml_int64 primitives
proc installCamlInt64*(runtime: Runtime) =
  ## Install Caml_int64 (64-bit integer operations)
  ## Int64 in ReScript is represented as [low_32bits, high_32bits] using JS numbers
  
  let ctx = cast[JSContextRef](runtime.ctx)
  let camlInt64 = JSObjectMake(ctx, cast[JSClassRef](nil), nil)
  
  # Helper to extract int64 from [low, high] array
  proc toInt64(ctx: JSContextRef, arr: JSObjectRef, exception: ptr JSValueRef): int64 =
    let low = JSObjectGetPropertyAtIndex(ctx, arr, 0, exception)
    let high = JSObjectGetPropertyAtIndex(ctx, arr, 1, exception)
    let lowVal = JSValueToNumber(ctx, low, exception).uint64
    let highVal = JSValueToNumber(ctx, high, exception).uint64
    # Use unsigned math to avoid overflow, then cast to signed
    return cast[int64]((highVal shl 32'u64) or (lowVal and 0xFFFFFFFF'u64))
  
  # Helper to create [low, high] array from int64
  proc fromInt64(ctx: JSContextRef, n: int64, exception: ptr JSValueRef): JSObjectRef =
    let resultArr = JSObjectMakeArray(ctx, 0, cast[ptr JSValueRef](nil), exception)
    let low = n and 0xFFFFFFFF
    let high = (n shr 32) and 0xFFFFFFFF
    JSObjectSetPropertyAtIndex(ctx, resultArr, 0, JSValueMakeNumber(ctx, float64(low)), exception)
    JSObjectSetPropertyAtIndex(ctx, resultArr, 1, JSValueMakeNumber(ctx, float64(high)), exception)
    return resultArr
  
  # add - add two int64s
  proc camlInt64Add(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef,
                    argCount: csize_t, args: ptr JSValueRef, 
                    exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 2:
      return cast[JSValueRef](JSObjectMakeArray(ctx, 0, cast[ptr JSValueRef](nil), exception))
    
    let aArr = JSValueToObject(ctx, cast[ptr UncheckedArray[JSValueRef]](args)[0], exception)
    let bArr = JSValueToObject(ctx, cast[ptr UncheckedArray[JSValueRef]](args)[1], exception)
    
    let a = toInt64(ctx, aArr, exception)
    let b = toInt64(ctx, bArr, exception)
    
    return cast[JSValueRef](fromInt64(ctx, a + b, exception))
  
  let addName = "add".toJSString
  let addFunc = JSObjectMakeFunctionWithCallback(ctx, addName, cast[pointer](camlInt64Add))
  JSObjectSetProperty(ctx, camlInt64, addName, cast[JSValueRef](addFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(addName)
  
  # sub - subtract two int64s
  proc camlInt64Sub(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef,
                    argCount: csize_t, args: ptr JSValueRef, 
                    exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 2:
      return cast[JSValueRef](JSObjectMakeArray(ctx, 0, cast[ptr JSValueRef](nil), exception))
    
    let aArr = JSValueToObject(ctx, cast[ptr UncheckedArray[JSValueRef]](args)[0], exception)
    let bArr = JSValueToObject(ctx, cast[ptr UncheckedArray[JSValueRef]](args)[1], exception)
    
    let a = toInt64(ctx, aArr, exception)
    let b = toInt64(ctx, bArr, exception)
    
    return cast[JSValueRef](fromInt64(ctx, a - b, exception))
  
  let subName = "sub".toJSString
  let subFunc = JSObjectMakeFunctionWithCallback(ctx, subName, cast[pointer](camlInt64Sub))
  JSObjectSetProperty(ctx, camlInt64, subName, cast[JSValueRef](subFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(subName)
  
  # mul - multiply two int64s
  proc camlInt64Mul(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef,
                    argCount: csize_t, args: ptr JSValueRef, 
                    exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 2:
      return cast[JSValueRef](JSObjectMakeArray(ctx, 0, cast[ptr JSValueRef](nil), exception))
    
    let aArr = JSValueToObject(ctx, cast[ptr UncheckedArray[JSValueRef]](args)[0], exception)
    let bArr = JSValueToObject(ctx, cast[ptr UncheckedArray[JSValueRef]](args)[1], exception)
    
    let a = toInt64(ctx, aArr, exception)
    let b = toInt64(ctx, bArr, exception)
    
    # Use unchecked multiplication to handle overflow like C/JS would
    let result = cast[int64](cast[uint64](a) * cast[uint64](b))
    return cast[JSValueRef](fromInt64(ctx, result, exception))
  
  let mulName = "mul".toJSString
  let mulFunc = JSObjectMakeFunctionWithCallback(ctx, mulName, cast[pointer](camlInt64Mul))
  JSObjectSetProperty(ctx, camlInt64, mulName, cast[JSValueRef](mulFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(mulName)
  
  # div - divide two int64s
  proc camlInt64Div(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef,
                    argCount: csize_t, args: ptr JSValueRef, 
                    exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 2:
      return cast[JSValueRef](JSObjectMakeArray(ctx, 0, cast[ptr JSValueRef](nil), exception))
    
    let aArr = JSValueToObject(ctx, cast[ptr UncheckedArray[JSValueRef]](args)[0], exception)
    let bArr = JSValueToObject(ctx, cast[ptr UncheckedArray[JSValueRef]](args)[1], exception)
    
    let a = toInt64(ctx, aArr, exception)
    let b = toInt64(ctx, bArr, exception)
    
    if b == 0:
      return cast[JSValueRef](JSObjectMakeArray(ctx, 0, cast[ptr JSValueRef](nil), exception))
    
    return cast[JSValueRef](fromInt64(ctx, a div b, exception))
  
  let divName = "div".toJSString
  let divFunc = JSObjectMakeFunctionWithCallback(ctx, divName, cast[pointer](camlInt64Div))
  JSObjectSetProperty(ctx, camlInt64, divName, cast[JSValueRef](divFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(divName)
  
  # of_int - convert int to int64
  proc camlInt64OfInt(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef,
                      argCount: csize_t, args: ptr JSValueRef, 
                      exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    let n = if argCount > 0: JSValueToNumber(ctx, cast[ptr UncheckedArray[JSValueRef]](args)[0], exception).int64 else: 0'i64
    return cast[JSValueRef](fromInt64(ctx, n, exception))
  
  let ofIntName = "of_int".toJSString
  let ofIntFunc = JSObjectMakeFunctionWithCallback(ctx, ofIntName, cast[pointer](camlInt64OfInt))
  JSObjectSetProperty(ctx, camlInt64, ofIntName, cast[JSValueRef](ofIntFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(ofIntName)
  
  # to_int - convert int64 to int (truncates)
  proc camlInt64ToInt(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef,
                      argCount: csize_t, args: ptr JSValueRef, 
                      exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 1:
      return JSValueMakeNumber(ctx, 0)
    
    let arr = JSValueToObject(ctx, cast[ptr UncheckedArray[JSValueRef]](args)[0], exception)
    let n = toInt64(ctx, arr, exception)
    return JSValueMakeNumber(ctx, float64(n and 0xFFFFFFFF))
  
  let toIntName = "to_int".toJSString
  let toIntFunc = JSObjectMakeFunctionWithCallback(ctx, toIntName, cast[pointer](camlInt64ToInt))
  JSObjectSetProperty(ctx, camlInt64, toIntName, cast[JSValueRef](toIntFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(toIntName)
  
  # one - return int64(1)
  proc camlInt64One(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef,
                    argCount: csize_t, args: ptr JSValueRef, 
                    exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    return cast[JSValueRef](fromInt64(ctx, 1, exception))
  
  let oneName = "one".toJSString
  let oneFunc = JSObjectMakeFunctionWithCallback(ctx, oneName, cast[pointer](camlInt64One))
  JSObjectSetProperty(ctx, camlInt64, oneName, cast[JSValueRef](oneFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(oneName)
  
  # zero - return int64(0)
  proc camlInt64Zero(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef,
                     argCount: csize_t, args: ptr JSValueRef, 
                     exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    return cast[JSValueRef](fromInt64(ctx, 0, exception))
  
  let zeroName = "zero".toJSString
  let zeroFunc = JSObjectMakeFunctionWithCallback(ctx, zeroName, cast[pointer](camlInt64Zero))
  JSObjectSetProperty(ctx, camlInt64, zeroName, cast[JSValueRef](zeroFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(zeroName)
  
  runtime.setGlobal("Caml_int64", cast[JSValueRef](camlInt64))

# Global exception ID counter
var gExnIdCounter = 0

# Caml_exceptions primitives
proc installCamlExceptions*(runtime: Runtime) =
  ## Install Caml_exceptions (exception handling)
  
  let ctx = cast[JSContextRef](runtime.ctx)
  let camlExn = JSObjectMake(ctx, cast[JSClassRef](nil), nil)
  
  # create - create a new exception identifier
  proc camlExnCreate(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef,
                     argCount: csize_t, args: ptr JSValueRef, 
                     exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    gExnIdCounter += 1
    return JSValueMakeNumber(ctx, float64(gExnIdCounter))
  
  let createName = "create".toJSString
  let createFunc = JSObjectMakeFunctionWithCallback(ctx, createName, cast[pointer](camlExnCreate))
  JSObjectSetProperty(ctx, camlExn, createName, cast[JSValueRef](createFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(createName)
  
  # raise_error - raise a JavaScript Error
  proc camlExnRaise(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef,
                    argCount: csize_t, args: ptr JSValueRef, 
                    exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount > 0 and cast[pointer](exception) != nil:
      let argsArray = cast[ptr UncheckedArray[JSValueRef]](args)
      exception[] = argsArray[0]
    return JSValueMakeUndefined(ctx)
  
  let raiseName = "raise_error".toJSString
  let raiseFunc = JSObjectMakeFunctionWithCallback(ctx, raiseName, cast[pointer](camlExnRaise))
  JSObjectSetProperty(ctx, camlExn, raiseName, cast[JSValueRef](raiseFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(raiseName)
  
  runtime.setGlobal("Caml_exceptions", cast[JSValueRef](camlExn))

# Install all primitives
proc installPrimitives*(runtime: Runtime) =
  ## Install all primitive functions
  runtime.setupConsole()
  runtime.installCamlObj()
  runtime.installCamlArray()
  runtime.installBeltArray()
  runtime.installBeltInt()
  runtime.installCamlInt32()
  runtime.installCamlInt64()
  runtime.installCamlExceptions()
