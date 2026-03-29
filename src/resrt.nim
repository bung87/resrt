## resrt - ReScript Runtime via JavaScriptCore
## 
## A lightweight backend runtime for ReScript that uses
## JavaScriptCore instead of V8/Node.js.

import std/[os, strutils, strformat]
import resrt/[runtime, primitives]

const 
  Version = "0.2.0-nim"
  ProgramName = "resrt"

proc printUsage() =
  echo &"{ProgramName} v{Version}"
  echo ""
  echo "Usage:"
  echo &"  {ProgramName} <file.res>      # Compile and run ReScript"
  echo &"  {ProgramName} <file.js>       # Run JavaScript"
  echo &"  {ProgramName} -e <code>       # Execute inline code"
  echo &"  {ProgramName} --version       # Show version"
  echo &"  {ProgramName} --help          # Show this help"

proc printVersion() =
  echo &"{ProgramName} v{Version}"
  echo "ReScript Runtime via JavaScriptCore"
  echo ""
  echo "A lightweight backend runtime for ReScript"
  echo "Written in Nim"

proc runFile(filepath: string) =
  ## Run a .res or .js file
  if not fileExists(filepath):
    stderr.writeLine &"Error: File not found: {filepath}"
    quit(1)
  
  let ext = filepath.splitFile().ext.toLowerAscii()
  
  case ext:
  of ".res":
    echo &"[resrt] Compiling {filepath}..."
    echo "ReScript compilation not yet implemented in Nim version"
    echo "Please compile manually: npx rescript build"
    
    # For now, try to run the compiled version
    let compiledPath = filepath.changeFileExt(".bs.js")
    if fileExists(compiledPath):
      echo &"[resrt] Running compiled {compiledPath}..."
      runFile(compiledPath)
    else:
      stderr.writeLine &"Error: Compiled file not found: {compiledPath}"
      quit(1)
      
  of ".js", ".mjs":
    echo &"[resrt] Running {filepath}..."
    
    # Create runtime
    var rt = newRuntime()
    defer: rt.destroy()
    
    # Setup primitives and console
    rt.installPrimitives()
    rt.setupConsole()
    
    # Read and execute file
    let code = readFile(filepath)
    discard rt.execute(code, filepath)
    
  else:
    stderr.writeLine &"Error: Unknown file type: {ext}"
    stderr.writeLine "Supported: .res, .js, .mjs"
    quit(1)

proc runInline(code: string) =
  ## Execute inline JavaScript code
  echo &"[resrt] Executing inline code..."
  
  # Create runtime
  var rt = newRuntime()
  defer: rt.destroy()
  
  # Setup primitives and console
  rt.installPrimitives()
  rt.setupConsole()
  
  # Execute code
  let result = rt.execute(code, "<inline>")
  
  # Print result if not undefined
  if not rt.isUndefined(result):
    echo "Result: ", rt.toStr(result)

when isMainModule:
  let args = commandLineParams()
  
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
      stderr.writeLine "Error: -e requires code argument"
      quit(1)
    runInline(args[1])
  else:
    # Assume it's a file
    runFile(first)
