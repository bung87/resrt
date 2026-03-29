# Package
version       = "0.3.0"
author        = "resrt Authors"
description   = "ReScript Runtime via JavaScriptCore - Nim Rewrite"
license       = "MIT"
srcDir        = "src"
bin           = @["resrt"]

# Dependencies
requires "nim >= 2.0.0"

# Build configuration
when defined(macosx) or defined(ios):
  switch("passL", "-framework JavaScriptCore")
elif defined(linux):
  switch("passL", "-ljavascriptcoregtk-4.0")

# Tasks
task test, "Run tests":
  exec "nim c -r tests/test_basic"

task build, "Build resrt":
  exec "nim c -d:release -o:resrt src/resrt"

task build_debug, "Build resrt (debug)":
  exec "nim c -o:resrt_debug src/resrt"

task clean, "Clean build artifacts":
  rmFile("resrt")
  rmFile("resrt_debug")
  rmDir("nimcache")
