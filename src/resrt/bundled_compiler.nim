## Bundled ReScript Compiler Support
##
## This module can download and cache the ReScript compiler
## for use when no system compiler is available.

import std/[os, httpclient, strutils, strformat, zipfiles, json]

const
  RescriptVersion* = "11.1.0"  # Version to download
  RescriptPackageUrl = &"https://registry.npmjs.org/rescript/-/rescript-{RescriptVersion}.tgz"

proc getCacheDir(): string =
  ## Get platform-specific cache directory
  when defined(macosx):
    result = getHomeDir() / "Library" / "Caches" / "resrt"
  elif defined(linux):
    result = getEnv("XDG_CACHE_HOME", getHomeDir() / ".cache") / "resrt"
  else:
    result = getHomeDir() / ".cache" / "resrt"

proc getCurrentPlatform(): string =
  ## Get platform identifier for rescript binaries
  when defined(macosx):
    when defined(arm64):
      result = "darwinarm64"
    else:
      result = "darwin"
  elif defined(linux):
    when defined(arm64):
      result = "linuxarm64"
    else:
      result = "linux"
  else:
    result = "unknown"

proc downloadFile*(url, dest: string): bool =
  ## Download file from URL to destination
  try:
    var client = newHttpClient()
    client.downloadFile(url, dest)
    return true
  except:
    return false

proc extractTgz*(tgzPath, destDir: string): bool =
  ## Extract .tgz file to directory
  try:
    createDir(destDir)
    # Use tar command (available on macOS/Linux)
    let (output, exitCode) = execCmdEx(&"tar -xzf {quoteShell(tgzPath)} -C {quoteShell(destDir)}")
    return exitCode == 0
  except:
    return false

proc ensureBundledCompiler*(): string =
  ## Ensure ReScript compiler is available, download if needed
  ## Returns path to compiler directory or "" on failure
  
  let cacheDir = getCacheDir() / "rescript" / RescriptVersion
  let platform = getCurrentPlatform()
  let platformDir = cacheDir / "package" / platform
  let versionFile = cacheDir / ".version"
  
  # Check if already cached
  if fileExists(versionFile) and dirExists(platformDir):
    let cachedVersion = try: readFile(versionFile).strip() except: ""
    if cachedVersion == RescriptVersion:
      return platformDir
  
  # Need to download
  echo &"[resrt] ReScript compiler not found. Downloading v{RescriptVersion}..."
  
  let tmpDir = getTempDir() / "resrt-download"
  createDir(tmpDir)
  let tgzPath = tmpDir / "rescript.tgz"
  
  # Download
  if not downloadFile(RescriptPackageUrl, tgzPath):
    stderr.writeLine "[resrt] Error: Failed to download ReScript compiler"
    return ""
  
  # Extract
  if not extractTgz(tgzPath, cacheDir):
    stderr.writeLine "[resrt] Error: Failed to extract ReScript compiler"
    return ""
  
  # Write version file
  writeFile(versionFile, RescriptVersion)
  
  # Make binaries executable
  let binDir = cacheDir / "package" / platform
  for bin in ["bsc.exe", "ninja.exe", "rescript.exe", "bsb_helper.exe"]:
    let binPath = binDir / bin
    if fileExists(binPath):
      setFilePermissions(binPath, {fpUserRead, fpUserWrite, fpUserExec})
  
  # Clean up
  removeFile(tgzPath)
  
  echo "[resrt] ReScript compiler downloaded successfully"
  return platformDir

proc findBundledCompiler*(): string =
  ## Find bundled/downloaded compiler path
  let cacheDir = getCacheDir() / "rescript" / RescriptVersion
  let platform = getCurrentPlatform()
  let platformDir = cacheDir / "package" / platform
  
  if dirExists(platformDir):
    return platformDir
  return ""
