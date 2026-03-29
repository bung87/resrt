## File System API for resrt
##
## Provides Node.js-compatible fs module

import std/[os, strutils, asyncfile, asyncdispatch, sequtils]
import runtime

proc installFsModule*(runtime: Runtime) =
  ## Install fs module for file system operations
  
  let ctx = cast[JSContextRef](runtime.ctx)
  let fs = JSObjectMake(ctx, cast[JSClassRef](nil), nil)
  
  # fs.readFileSync
  proc readFileSync(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, argCount: csize_t,
                    args: ptr JSValueRef, exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 1:
      return JSValueMakeNull(ctx)
    
    let pathStr = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let pathJs = JSValueToStringCopy(ctx, pathStr, exception)
    let path = pathJs.toString
    JSStringRelease(pathJs)
    
    try:
      let content = readFile(path)
      let jsStr = content.toJSString
      result = JSValueMakeString(ctx, jsStr)
      JSStringRelease(jsStr)
    except:
      result = JSValueMakeNull(ctx)
  
  let rfsName = "readFileSync".toJSString
  let rfsFunc = JSObjectMakeFunctionWithCallback(ctx, rfsName, cast[pointer](readFileSync))
  JSObjectSetProperty(ctx, fs, rfsName, cast[JSValueRef](rfsFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(rfsName)
  
  # fs.writeFileSync
  proc writeFileSync(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, argCount: csize_t,
                     args: ptr JSValueRef, exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 2:
      return JSValueMakeUndefined(ctx)
    
    let pathStr = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let dataStr = cast[ptr UncheckedArray[JSValueRef]](args)[1]
    
    let pathJs = JSValueToStringCopy(ctx, pathStr, exception)
    let path = pathJs.toString
    JSStringRelease(pathJs)
    
    let dataJs = JSValueToStringCopy(ctx, dataStr, exception)
    let data = dataJs.toString
    JSStringRelease(dataJs)
    
    try:
      writeFile(path, data)
    except:
      discard
    
    return JSValueMakeUndefined(ctx)
  
  let wfsName = "writeFileSync".toJSString
  let wfsFunc = JSObjectMakeFunctionWithCallback(ctx, wfsName, cast[pointer](writeFileSync))
  JSObjectSetProperty(ctx, fs, wfsName, cast[JSValueRef](wfsFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(wfsName)
  
  # fs.existsSync
  proc existsSync(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, argCount: csize_t,
                  args: ptr JSValueRef, exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 1:
      return JSValueMakeBoolean(ctx, false)
    
    let pathStr = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let pathJs = JSValueToStringCopy(ctx, pathStr, exception)
    let path = pathJs.toString
    JSStringRelease(pathJs)
    
    return JSValueMakeBoolean(ctx, fileExists(path))
  
  let esName = "existsSync".toJSString
  let esFunc = JSObjectMakeFunctionWithCallback(ctx, esName, cast[pointer](existsSync))
  JSObjectSetProperty(ctx, fs, esName, cast[JSValueRef](esFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(esName)
  
  # fs.mkdirSync
  proc mkdirSync(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, argCount: csize_t,
                 args: ptr JSValueRef, exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 1:
      return JSValueMakeUndefined(ctx)
    
    let pathStr = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let pathJs = JSValueToStringCopy(ctx, pathStr, exception)
    let path = pathJs.toString
    JSStringRelease(pathJs)
    
    try:
      createDir(path)
    except:
      discard
    
    return JSValueMakeUndefined(ctx)
  
  let msName = "mkdirSync".toJSString
  let msFunc = JSObjectMakeFunctionWithCallback(ctx, msName, cast[pointer](mkdirSync))
  JSObjectSetProperty(ctx, fs, msName, cast[JSValueRef](msFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(msName)
  
  # fs.readdirSync
  proc readdirSync(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, argCount: csize_t,
                   args: ptr JSValueRef, exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 1:
      return cast[JSValueRef](JSObjectMakeArray(ctx, 0, cast[ptr JSValueRef](nil), exception))
    
    let pathStr = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let pathJs = JSValueToStringCopy(ctx, pathStr, exception)
    let path = pathJs.toString
    JSStringRelease(pathJs)
    
    try:
      let entries = getCurrentDir() / path
      let files = toSeq(walkDir(entries))
      let arr = JSObjectMakeArray(ctx, 0, cast[ptr JSValueRef](nil), exception)
      
      for i, file in files:
        let name = file.path.extractFilename
        let jsName = name.toJSString
        let jsStr = JSValueMakeString(ctx, jsName)
        JSObjectSetPropertyAtIndex(ctx, arr, cuint(i), jsStr, exception)
        JSStringRelease(jsName)
      
      return cast[JSValueRef](arr)
    except:
      return cast[JSValueRef](JSObjectMakeArray(ctx, 0, cast[ptr JSValueRef](nil), exception))
  
  let rdsName = "readdirSync".toJSString
  let rdsFunc = JSObjectMakeFunctionWithCallback(ctx, rdsName, cast[pointer](readdirSync))
  JSObjectSetProperty(ctx, fs, rdsName, cast[JSValueRef](rdsFunc), 0, cast[ptr JSValueRef](nil))
  JSStringRelease(rdsName)
  
  runtime.setGlobal("fs", cast[JSValueRef](fs))
