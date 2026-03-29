# Bundling ReScript Compiler

## Option 1: Bundle Current Platform (32MB increase)

Embed the native binaries directly in the Nim binary:

```nim
# Embed platform-specific binaries using staticRead
const bundledBsc = staticRead("vendor/rescript/darwinarm64/bsc.exe")
const bundledNinja = staticRead("vendor/rescript/darwinarm64/ninja.exe")
const bundledRescript = staticRead("vendor/rescript/darwinarm64/rescript.exe")
const bundledBsbHelper = staticRead("vendor/rescript/darwinarm64/bsb_helper.exe")

proc extractBundledCompiler(): string =
  ## Extract bundled compiler to temp directory
  let tmpDir = getTempDir() / "resrt-rescript"
  createDir(tmpDir)
  
  # Write binaries
  writeFile(tmpDir / "bsc.exe", bundledBsc)
  writeFile(tmpDir / "ninja.exe", bundledNinja)
  writeFile(tmpDir / "rescript.exe", bundledRescript)
  writeFile(tmpDir / "bsb_helper.exe", bundledBsbHelper)
  
  # Make executable
  setFilePermissions(tmpDir / "bsc.exe", {fpUserExec, fpUserRead})
  setFilePermissions(tmpDir / "ninja.exe", {fpUserExec, fpUserRead})
  setFilePermissions(tmpDir / "rescript.exe", {fpUserExec, fpUserRead})
  setFilePermissions(tmpDir / "bsb_helper.exe", {fpUserExec, fpUserRead})
  
  return tmpDir
```

**Pros:**
- Single binary distribution
- Works offline
- Fast (no download)

**Cons:**
- Binary size increases by 32MB
- Platform-specific builds needed

---

## Option 2: Download on First Run (current size)

Download compiler on first use, cache it:

```nim
proc ensureCompiler*(): string =
  ## Ensure compiler is available, download if needed
  let cacheDir = getCacheDir() / "resrt" / "rescript"
  let versionFile = cacheDir / "version"
  
  # Check if already cached
  if fileExists(versionFile):
    let cachedVersion = readFile(versionFile).strip()
    if cachedVersion == RescriptVersion:
      return cacheDir / "rescript"
  
  # Download for current platform
  let platform = getCurrentPlatform()  # darwinarm64, linux, etc.
  let url = &"https://registry.npmjs.org/rescript/-/rescript-{RescriptVersion}.tgz"
  
  echo "[resrt] Downloading ReScript compiler..."
  downloadAndExtract(url, cacheDir)
  
  writeFile(versionFile, RescriptVersion)
  return cacheDir / "rescript"
```

**Pros:**
- Small binary size (~200KB)
- Cross-platform (downloads correct platform)
- Easy updates

**Cons:**
- Requires internet on first run
- Slower first startup

---

## Option 3: Use System Node.js (current approach)

Keep using system-installed rescript:

```nim
proc findRescriptCompiler*(): string =
  # Check npx (uses system node_modules)
  if npxAvailable():
    return "npx rescript"
  
  # Check global install
  if globalRescriptAvailable():
    return "rescript"
  
  # Check local node_modules
  if localRescriptAvailable():
    return "./node_modules/.bin/rescript"
  
  # Prompt to install
  error "ReScript not found. Run: npm install -g rescript"
```

**Pros:**
- Smallest binary (~200KB)
- Uses user's preferred version
- Updates with npm

**Cons:**
- Requires Node.js + npm
- External dependency

---

## Recommendation

| Use Case | Recommended Option |
|----------|-------------------|
| CLI tool for developers | **Option 3** (current) - assume Node.js |
| Standalone distribution | **Option 2** - download on first run |
| Enterprise/air-gapped | **Option 1** - bundle everything |

## Implementation Priority

1. **Keep Option 3** for now (works well)
2. **Add Option 2** later (transparent download)
3. **Consider Option 1** for special builds only
