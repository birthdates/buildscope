# Package
version       = "0.1.0"
author        = "Liam"
description   = "Fast multi-ecosystem dependency graph, cycle detector, and license auditor with an interactive web UI"
license       = "GPL-3.0"
srcDir        = "src"
bin           = @["buildscope"]

# Dependencies
requires "nim >= 2.0.0"

# Tasks
task demo, "Build and launch buildscope against the bundled demo workspace":
  exec "nim c -d:release -o:bin/buildscope src/buildscope.nim"
  exec "./bin/buildscope serve --dir demo --port 8420"
