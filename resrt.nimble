# Package
version       = "0.1.0"
author        = "resrt Authors"
description   = "ReScript Runtime via JavaScriptCore"
license       = "MIT"
srcDir        = "src"
bin           = @["resrt"]

# Dependencies
requires "nim >= 2.0.0"

# Tasks
task test, "Run tests":
  exec "nimble build"
  exec "./resrt --version"
