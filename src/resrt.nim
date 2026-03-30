## resrt - ReScript Runtime via QuickJS
## 
## A lightweight backend runtime for ReScript that uses
## QuickJS instead of V8/Node.js or JavaScriptCore.

import std/[os, strutils, strformat]
import resrt/[runtime, primitives, fs, http, http_server, process, net, child_process, modules, websocket, compiler]

const 
  Version = "0.4.0-quickjs"
  ProgramName = "resrt"

type
  MessageKind = enum
    mkInfo, mkError, mkWarning, mkSuccess

proc logMessage(kind: MessageKind, msg: string, useStderr: bool = false) =
  ## Unified message logging with ANSI colors
  when defined(windows):
    let prefix = case kind
      of mkInfo: "[resrt]"
      of mkError: "[resrt] Error:"
      of mkWarning: "[resrt] Warning:"
      of mkSuccess: "[resrt]"
    let output = if useStderr or kind in {mkError, mkWarning}: stderr else: stdout
    output.writeLine &"{prefix} {msg}"
  else:
    let (color, prefix) = case kind
      of mkInfo: ("", "[resrt]")
      of mkError: ("\e[31m", "[resrt] Error:")
      of mkWarning: ("\e[33m", "[resrt] Warning:")
      of mkSuccess: ("\e[32m", "[resrt]")
    let suffix = if kind != mkInfo: "\e[0m" else: ""
    let output = if useStderr or kind in {mkError, mkWarning}: stderr else: stdout
    output.writeLine &"{color}{prefix}{suffix} {msg}"

proc printUsage() =
  echo &"{ProgramName} v{Version}"
  echo ""
  echo "Usage:"
  echo &"  {ProgramName} <file.res>      # Compile and run ReScript"
  echo &"  {ProgramName} <file.js>       # Run JavaScript"
  echo &"  {ProgramName} -e <code>       # Execute inline code"
  echo &"  {ProgramName} build [dir]     # Build ReScript project"
  echo &"  {ProgramName} --version       # Show version"
  echo &"  {ProgramName} --help          # Show this help"
  echo ""
  echo "Environment variables:"
  echo "  RESCRIPT_CMD    Path to rescript compiler"
  echo "  RESRT_DEBUG     Enable debug output (set to 1)"

proc printVersion() =
  echo &"{ProgramName} v{Version}"
  echo "ReScript Runtime via QuickJS"
  echo ""
  echo "A lightweight, cross-platform runtime for ReScript"
  echo "Written in Nim"

proc printError(msg: string) =
  ## Print error message with helpful formatting
  logMessage(mkError, msg, useStderr = true)

proc printWarning(msg: string) =
  ## Print warning message
  logMessage(mkWarning, msg, useStderr = true)

proc printSuccess(msg: string) =
  ## Print success message
  logMessage(mkSuccess, msg)

proc runFile(filepath: string, debug: bool = false) =
  ## Run a .res or .js file
  if not fileExists(filepath):
    printError(&"File not found: {filepath}")
    quit(1)
  
  let ext = filepath.splitFile().ext.toLowerAscii()
  
  case ext:
  of ".res":
    # Handle ReScript file - compile if needed
    let (success, jsPath, message) = handleResFile(filepath)
    
    if not success:
      printError(message)
      quit(1)
    
    if debug:
      echo &"[resrt] {message}"
    
    # Run the compiled JS
    runFile(jsPath, debug)
      
  of ".js", ".bs.js":
    if debug:
      echo &"[resrt] Running {filepath}..."
    
    # Create runtime with base directory
    let baseDir = parentDir(absolutePath(filepath))
    var rt = newRuntime(baseDir)
    defer: rt.destroy()
    
    # Setup all modules
    rt.installPrimitives()
    rt.installFsModule()
    rt.installHttpModule()
    rt.installHttpServer()
    rt.installProcessModule()
    rt.installNetModule()
    rt.installChildProcessModule()
    rt.installRequire()
    rt.installWebSocketModule()
    
    # Read and execute file as CommonJS/Script
    try:
      let code = readFile(filepath)
      var result = rt.execute(code, filepath)
      JS_FreeValue(rt.ctx, result)
      # Run event loop if HTTP/TCP servers are active
      rt.runHttpServerLoop()
      rt.runNetEventLoop()
    except RuntimeError as e:
      printError(e.msg)
      quit(1)
  
  of ".mjs":
    if debug:
      echo &"[resrt] Running ES Module {filepath}..."
    
    # Create runtime with base directory
    let baseDir = parentDir(absolutePath(filepath))
    var rt = newRuntime(baseDir)
    defer: rt.destroy()
    
    # Setup all modules
    rt.installPrimitives()
    rt.installFsModule()
    rt.installHttpModule()
    rt.installHttpServer()
    rt.installProcessModule()
    rt.installNetModule()
    rt.installChildProcessModule()
    rt.installRequire()
    rt.installWebSocketModule()
    
    # Read and execute file as ES Module
    try:
      let code = readFile(filepath)
      var result = rt.executeModule(code, filepath)
      JS_FreeValue(rt.ctx, result)
      # Run event loop if HTTP/TCP servers are active
      rt.runHttpServerLoop()
      rt.runNetEventLoop()
    except RuntimeError as e:
      printError(e.msg)
      quit(1)
    
  else:
    printError(&"Unknown file type: {ext}")
    stderr.writeLine "Supported: .res, .js, .mjs, .bs.js"
    quit(1)

proc runInline(code: string, debug: bool = false) =
  ## Execute inline JavaScript code
  if debug:
    echo &"[resrt] Executing inline code..."
  
  # Create runtime
  var rt = newRuntime()
  defer: rt.destroy()
  
  # Setup modules
  rt.installPrimitives()
  rt.installFsModule()
  rt.installHttpModule()
  rt.installHttpServer()
  rt.installProcessModule()
  rt.installNetModule()
  rt.installChildProcessModule()
  rt.installRequire()
  rt.installWebSocketModule()
  
  # Execute code
  try:
    var result = rt.execute(code, "<inline>")
    
    # Print result if not undefined
    if JS_IsUndefined(result) == 0:
      var cstr = JS_ToCString(rt.ctx, result)
      if cstr != nil:
        echo cstr
        JS_FreeCString(rt.ctx, cstr)
    
    JS_FreeValue(rt.ctx, result)
  except RuntimeError as e:
    printError(e.msg)
    quit(1)

proc runProject(projectDir: string, mainFile: string = "", debug: bool = false) =
  ## Run a ReScript project
  if not dirExists(projectDir):
    printError(&"Directory not found: {projectDir}")
    quit(1)
  
  # Check for rescript.json
  let configFile = if fileExists(projectDir / "rescript.json"): 
                     projectDir / "rescript.json"
                   elif fileExists(projectDir / "bsconfig.json"):
                     projectDir / "bsconfig.json"
                   else:
                     ""
  
  if configFile == "":
    printError(&"No rescript.json or bsconfig.json found in {projectDir}")
    quit(1)
  
  # Compile project
  let config = CompilerConfig(useCache: true)
  let result = compileProject(projectDir, config)
  
  if not result.success:
    printError(&"Compilation failed:\n{result.errorMessage}")
    quit(1)
  
  # Find main file to run
  var targetFile = mainFile
  if targetFile == "":
    # Try to find Main.bs.js or index.bs.js
    let possibleMains = @["Main.bs.js", "main.bs.js", "Index.bs.js", "index.bs.js"]
    for main in possibleMains:
      let mainPath = projectDir / "src" / main
      if fileExists(mainPath):
        targetFile = mainPath
        break
  
  if targetFile == "":
    printError("Could not determine main file to run")
    stderr.writeLine "Please specify a file or ensure Main.bs.js exists"
    quit(1)
  
  # Run the file
  runFile(targetFile, debug)

when isMainModule:
  let args = commandLineParams()
  let debug = getEnv("RESRT_DEBUG", "0") == "1"
  
  if args.len == 0:
    printUsage()
    quit(0)
  
  let first = args[0]
  
  case first:
  of "--version", "-v":
    printVersion()
  of "--help", "-h":
    printUsage()
  of "-e":
    if args.len < 2:
      printError("-e requires code argument")
      quit(1)
    runInline(args[1], debug)
  of "--project", "-p":
    if args.len < 2:
      printError("--project requires directory argument")
      quit(1)
    let mainFile = if args.len >= 3: args[2] else: ""
    runProject(args[1], mainFile, debug)
  of "install-rescript":
    # Hidden command to install ReScript
    if installRescript():
      echo "[resrt] ReScript installed successfully"
    else:
      quit(1)
  of "build", "b":
    # Build ReScript project
    let projectDir = if args.len >= 2: args[1] else: getCurrentDir()
    if not dirExists(projectDir):
      printError(&"Directory not found: {projectDir}")
      quit(1)
    
    let result = compileProject(projectDir)
    if result.success:
      echo "[resrt] Build successful"
      quit(0)
    else:
      printError(&"Build failed:\n{result.errorMessage}")
      quit(1)
  else:
    # Check if it's a directory (project)
    if dirExists(first):
      runProject(first, "", debug)
    else:
      # Assume it's a file
      runFile(first, debug)
