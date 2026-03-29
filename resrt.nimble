# Package
version       = "0.4.0"
author        = "resrt Authors"
description   = "ReScript Runtime via QuickJS - Cross-platform Nim Runtime"
license       = "MIT"
srcDir        = "src"
bin           = @["resrt"]

# Dependencies
requires "nim >= 2.0.0"
requires "quickjs4nim >= 0.0.1"

# Build configuration
# QuickJS compiles directly into the binary, no external linking needed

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
