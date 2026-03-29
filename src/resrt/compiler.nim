## Bundled ReScript Compiler
##
## Handles compilation of .res files to JavaScript

import std/[os, osproc, strutils, strformat, times, json]

type
  CompilerConfig* = object
    rescriptPath*: string
    nodePath*: string
    cacheDir*: string
    useCache*: bool

proc findRescriptCompiler*(): string =
  ## Find ReScript compiler in PATH or bundled location
  
  # Check environment variable
  result = getEnv("RESCRIPT_CMD", "")
  if result != "" and fileExists(result):
    return result
  
  # Check for npx
  let (npxOutput, npxExit) = execCmdEx("which npx")
  if npxExit == 0:
    let npx = npxOutput.strip()
    if fileExists(npx):
      # Check if rescript is available via npx
      let (rescriptCheck, checkExit) = execCmdEx(&"{npx} rescript --version")
      if checkExit == 0:
        return &"{npx} rescript"
  
  # Check for global rescript
  let (rescriptOutput, rescriptExit) = execCmdEx("which rescript")
  if rescriptExit == 0:
    let rescript = rescriptOutput.strip()
    if fileExists(rescript):
      return rescript
  
  # Check for node_modules/.bin/rescript
  let localRescript = getCurrentDir() / "node_modules" / ".bin" / "rescript"
  if fileExists(localRescript):
    return localRescript
  
  # Not found
  return ""

proc checkRescriptInstalled*(): bool =
  ## Check if ReScript is available
  findRescriptCompiler() != ""

proc installRescript*(): bool =
  ## Attempt to install ReScript globally
  echo "[resrt] ReScript compiler not found. Attempting to install..."
  
  let (npmOutput, npmExit) = execCmdEx("which npm")
  if npmExit != 0:
    stderr.writeLine "[resrt] Error: npm not found. Please install Node.js and npm first."
    return false
  
  echo "[resrt] Installing ReScript globally..."
  let installResult = execCmd("npm install -g rescript")
  
  if installResult != 0:
    stderr.writeLine "[resrt] Error: Failed to install ReScript"
    return false
  
  echo "[resrt] ReScript installed successfully"
  return true

type
  CompileResult* = object
    success*: bool
    outputPath*: string
    errorMessage*: string
    compiled*: bool  # true if compilation happened, false if used cache

proc getCompiledPath*(resPath: string): string =
  ## Get the expected compiled JS path from .res path
  let (dir, name, _) = splitFile(resPath)
  return dir / (name & ".bs.js")

proc needsCompilation*(resPath: string): bool =
  ## Check if .res file needs to be recompiled
  let compiledPath = getCompiledPath(resPath)
  
  if not fileExists(compiledPath):
    return true
  
  let resTime = getFileInfo(resPath).lastWriteTime
  let compiledTime = getFileInfo(compiledPath).lastWriteTime
  
  return compiledTime < resTime

proc findProjectRoot*(startDir: string): string =
  ## Find ReScript project root (directory with rescript.json or bsconfig.json)
  var current = startDir
  
  for i in 0..<10:  # Search up to 10 levels
    if fileExists(current / "rescript.json") or fileExists(current / "bsconfig.json"):
      return current
    
    let parent = parentDir(current)
    if parent == current or parent == "":
      break
    current = parent
  
  return startDir

proc compileRescriptFile*(resPath: string, config: CompilerConfig = CompilerConfig()): CompileResult =
  ## Compile a single ReScript file
  
  result.outputPath = getCompiledPath(resPath)
  
  # Check if compiler is available
  let compiler = if config.rescriptPath != "": config.rescriptPath else: findRescriptCompiler()
  
  if compiler == "":
    # Try to install
    if not installRescript():
      result.success = false
      result.errorMessage = "ReScript compiler not found and installation failed"
      return result
  
  let finalCompiler = if compiler != "": compiler else: findRescriptCompiler()
  
  if finalCompiler == "":
    result.success = false
    result.errorMessage = "ReScript compiler not found"
    return result
  
  # Check if we can use cache
  if config.useCache and not needsCompilation(resPath):
    result.success = true
    result.outputPath = getCompiledPath(resPath)
    result.compiled = false
    return result
  
  # Find project root
  let projectRoot = findProjectRoot(parentDir(resPath))
  
  # Compile
  echo &"[resrt] Compiling {extractFilename(resPath)}..."
  
  let cmd = &"cd {quoteShell(projectRoot)} && {finalCompiler} build"
  let (output, exitCode) = execCmdEx(cmd)
  
  if exitCode != 0:
    result.success = false
    result.errorMessage = &"Compilation failed:\n{output}"
    return result
  
  # Check if output file was created
  if not fileExists(result.outputPath):
    result.success = false
    result.errorMessage = &"Compilation succeeded but output file not found: {result.outputPath}"
    return result
  
  result.success = true
  result.compiled = true

type
  ProjectInfo* = object
    name*: string
    sources*: seq[string]
    dependencies*: seq[string]
    compiledFiles*: seq[string]

proc readProjectInfo*(projectDir: string): ProjectInfo =
  ## Read ReScript project information
  let configFile = if fileExists(projectDir / "rescript.json"): 
                     projectDir / "rescript.json"
                   elif fileExists(projectDir / "bsconfig.json"):
                     projectDir / "bsconfig.json"
                   else:
                     ""
  
  if configFile == "":
    return ProjectInfo(name: "unknown")
  
  try:
    let jsonContent = readFile(configFile)
    let json = parseJson(jsonContent)
    
    result.name = json{"name"}.getStr("unknown")
    
    # Read sources
    if json.hasKey("sources"):
      for source in json["sources"]:
        if source.kind == JString:
          result.sources.add(source.getStr())
        elif source.kind == JObject and source.hasKey("dir"):
          result.sources.add(source["dir"].getStr())
    
    # Read dependencies
    if json.hasKey("bs-dependencies"):
      for dep in json["bs-dependencies"]:
        result.dependencies.add(dep.getStr())
  except:
    result.name = "unknown"

proc compileProject*(projectDir: string, config: CompilerConfig = CompilerConfig()): CompileResult =
  ## Compile entire ReScript project
  
  let compiler = if config.rescriptPath != "": config.rescriptPath else: findRescriptCompiler()
  
  if compiler == "":
    if not installRescript():
      result.success = false
      result.errorMessage = "ReScript compiler not found"
      return result
  
  let finalCompiler = if compiler != "": compiler else: findRescriptCompiler()
  
  echo &"[resrt] Building ReScript project in {projectDir}..."
  
  let cmd = &"cd {quoteShell(projectDir)} && {finalCompiler} build"
  let (output, exitCode) = execCmdEx(cmd)
  
  if exitCode != 0:
    result.success = false
    result.errorMessage = output
    return result
  
  result.success = true
  result.compiled = true

# CLI helper
proc handleResFile*(filepath: string): tuple[success: bool, jsPath: string, message: string] =
  ## Handle .res file - compile if needed and return path to compiled JS
  
  if not fileExists(filepath):
    return (false, "", &"File not found: {filepath}")
  
  let config = CompilerConfig(useCache: true)
  
  # Check if compilation needed
  if needsCompilation(filepath):
    let result = compileRescriptFile(filepath, config)
    
    if not result.success:
      return (false, "", result.errorMessage)
    
    if result.compiled:
      return (true, result.outputPath, &"Compiled {extractFilename(filepath)}")
    else:
      return (true, result.outputPath, &"Using cached {extractFilename(result.outputPath)}")
  else:
    let jsPath = getCompiledPath(filepath)
    return (true, jsPath, &"Using cached {extractFilename(jsPath)}")
