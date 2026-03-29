## resrt - ReScript Runtime via QuickJS
## 
## A lightweight backend runtime for ReScript that uses
## QuickJS instead of JavaScriptCore/Node.js.

import std/[os, strutils, strformat]
import resrt/[runtime, primitives, compiler]

const 
  Version = "0.4.0-quickjs"
  ProgramName = "resrt"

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
  stderr.writeLine &"[resrt] Error: {msg}"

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
      
  of ".js", ".mjs", ".bs.js":
    if debug:
      echo &"[resrt] Running {filepath}..."
    
    # Create runtime with base directory
    let baseDir = parentDir(absolutePath(filepath))
    var rt = newRuntime(baseDir)
    defer: rt.destroy()
    
    # Setup primitives
    rt.installPrimitives()
    
    # Read and execute file
    try:
      let code = readFile(filepath)
      discard rt.execute(code, filepath)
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
  
  # Setup primitives
  rt.installPrimitives()
  
  try:
    discard rt.execute(code, "<inline>")
  except RuntimeError as e:
    printError(e.msg)
    quit(1)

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
  of "install-rescript":
    # Hidden command to install ReScript
    if installRescript():
      echo "[resrt] ReScript installed successfully"
    else:
      quit(1)
  else:
    # Assume it's a file
    runFile(first, debug)
