## Module Resolution for resrt
##
## Provides Node.js-style module resolution including node_modules lookup

import std/[os, strutils, json, tables]
import runtime, jsc

# Module cache to avoid reloading
type
  ModuleCache = ref object
    modules: Table[string, JSValueRef]

var gModuleCache: ModuleCache = nil
var gBasePath: string = ""

proc initModuleCache*(ctx: JSContextRef) =
  ## Initialize module cache
  gModuleCache = ModuleCache(modules: initTable[string, JSValueRef]())

proc setModuleBasePath*(basePath: string) =
  ## Set the base path for module resolution
  gBasePath = basePath

proc resolveModulePath*(basePath: string, moduleName: string): string =
  ## Resolve a module name to a file path
  ## Follows Node.js module resolution algorithm
  
  # 1. Check if it's a core module (built-in)
  if moduleName in ["fs", "http", "net", "child_process", "process", "path"]:
    return ""  # Core modules are handled specially
  
  # 2. Check if it's a relative or absolute path
  if moduleName.startsWith("./") or moduleName.startsWith("../") or moduleName.startsWith("/"):
    let resolvedPath = if moduleName.startsWith("/"): moduleName 
                       else: basePath / moduleName
    
    # Try exact file
    if fileExists(resolvedPath):
      return resolvedPath
    
    # Try with .js extension
    if fileExists(resolvedPath & ".js"):
      return resolvedPath & ".js"
    
    # Try with .mjs extension  
    if fileExists(resolvedPath & ".mjs"):
      return resolvedPath & ".mjs"
    
    # Try index.js in directory
    if dirExists(resolvedPath) and fileExists(resolvedPath / "index.js"):
      return resolvedPath / "index.js"
    
    return ""
  
  # 3. Lookup in node_modules
  var currentDir = basePath
  while currentDir.len > 0:
    let nodeModulesPath = currentDir / "node_modules" / moduleName
    
    # Check for package.json
    let packageJsonPath = nodeModulesPath / "package.json"
    if fileExists(packageJsonPath):
      try:
        let jsonContent = readFile(packageJsonPath)
        let json = parseJson(jsonContent)
        if json.hasKey("main"):
          let mainFile = json["main"].getStr()
          let mainPath = nodeModulesPath / mainFile
          if fileExists(mainPath):
            return mainPath
      except:
        discard
    
    # Try index.js
    let indexPath = nodeModulesPath / "index.js"
    if fileExists(indexPath):
      return indexPath
    
    # Try <moduleName>.js
    let modulePath = nodeModulesPath & ".js"
    if fileExists(modulePath):
      return modulePath
    
    # Go up one directory
    let parentDir = parentDir(currentDir)
    if parentDir == currentDir:
      break
    currentDir = parentDir
  
  return ""

proc loadModule*(ctx: JSContextRef, modulePath: string): JSValueRef =
  ## Load and execute a module file
  
  if gModuleCache != nil and modulePath in gModuleCache.modules:
    return JS_DupValue(ctx, gModuleCache.modules[modulePath])
  
  try:
    let code = readFile(modulePath)
    
    # Wrap in module pattern
    let wrappedCode = """
    (function(exports, require, module, __filename, __dirname) {
    """ & code & """
    })
    """
    
    let fn = JS_Eval(ctx, wrappedCode.cstring, wrappedCode.len.csize_t, 
                     modulePath.cstring, JS_EVAL_TYPE_GLOBAL.int32)
    
    if JS_IsException(fn) != 0:
      return JS_NULL()
    
    # Create module object
    let moduleCode = "({exports: {}})"
    let moduleObj = JS_Eval(ctx, moduleCode.cstring, moduleCode.len.csize_t, 
                            "<module>", JS_EVAL_TYPE_GLOBAL.int32)
    
    let exportsProp = JS_GetPropertyStr(ctx, moduleObj, "exports")
    
    # Call the wrapper
    let filename = modulePath
    let dirname = parentDir(modulePath)
    
    var callArgs: array[5, JSValueRef] = [
      exportsProp,
      JS_NULL(),  # require - TODO
      moduleObj,
      JS_NewString(ctx, filename.cstring),
      JS_NewString(ctx, dirname.cstring)
    ]
    
    discard JS_Call(ctx, fn, JS_UNDEFINED(), 5, addr callArgs[0])
    
    JS_FreeValue(ctx, fn)
    JS_FreeValue(ctx, moduleObj)
    
    # Cache the exports
    if gModuleCache != nil:
      gModuleCache.modules[modulePath] = JS_DupValue(ctx, exportsProp)
    
    return exportsProp
    
  except Exception as e:
    echo "[resrt] Failed to load module ", modulePath, ": ", e.msg
    return JS_NULL()

proc installRequire*(runtime: Runtime) =
  ## Install require() function for CommonJS modules
  
  let ctx = runtime.ctx
  let globalObj = JS_GetGlobalObject(ctx)
  
  # Initialize module cache and set base path
  initModuleCache(ctx)
  setModuleBasePath(runtime.baseDir)
  
  # Create require function
  proc requireFn(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, 
                 argCount: csize_t, args: ptr JSValueRef, 
                 exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    
    if argCount < 1:
      return JS_NULL()
    
    let moduleNameVal = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let moduleNameCStr = JS_ToCString(ctx, moduleNameVal)
    let moduleName = if moduleNameCStr != nil: $moduleNameCStr else: ""
    JS_FreeCString(ctx, moduleNameCStr)
    
    if moduleName.len == 0:
      return JS_NULL()
    
    # Use global base path
    let basePath = gBasePath
    
    # Handle core modules
    case moduleName
    of "fs", "http", "net", "child_process":
      # Return the global object for built-in modules
      let globalVal = JS_GetGlobalObject(ctx)
      let prop = JS_GetPropertyStr(ctx, globalVal, moduleName.cstring)
      JS_FreeValue(ctx, globalVal)
      return prop
    of "process":
      let globalVal = JS_GetGlobalObject(ctx)
      let prop = JS_GetPropertyStr(ctx, globalVal, "process")
      JS_FreeValue(ctx, globalVal)
      return prop
    else:
      # Resolve and load the module
      let modulePath = resolveModulePath(basePath, moduleName)
      if modulePath.len == 0:
        echo "[resrt] Cannot find module: ", moduleName
        return JS_NULL()
      
      return loadModule(ctx, modulePath)
  
  let requireName = "require".toJSString
  let requireFunc = JSObjectMakeFunctionWithCallback(ctx, requireName, cast[pointer](requireFn))
  JSObjectSetProperty(ctx, cast[JSObjectRef](globalObj.u.ptr_val), requireName, requireFunc.toJSValue, 0, cast[ptr JSValueRef](nil))
  JSStringRelease(requireName)
  
  JS_FreeValue(ctx, globalObj)
