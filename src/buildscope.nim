import std/[os, strutils, json]
import types, analyzer, server

proc printBanner() =
  echo "BuildScope v0.1.0 — Multi-Ecosystem Dependency Graph & License Auditor"

proc printSummary(r: WorkspaceReport) =
  printBanner()
  echo "Workspace : " & r.rootPath
  echo "Manifests : " & (if r.manifestFiles.len > 0: r.manifestFiles.join(", ") else: "(none)")
  echo "Packages  : " & $r.totalPackages
  echo "Edges     : " & $r.totalEdges
  echo "Max Depth : " & $r.maxDepth
  echo "Est. Size : " & $r.totalEstimatedKb & " KB"
  echo "Cycles    : " & $r.cycles.len
  echo "Duplicates: " & $r.duplicates.len
  echo "Findings  : " & $r.licenseFindings.len & " license warnings"
  echo "Health    : " & $r.healthScore & " / 100"

proc printHelp() =
  printBanner()
  echo ""
  echo "Usage:"
  echo "  buildscope scan  [--dir <path>] [--json]"
  echo "  buildscope serve [--dir <path>] [--port <num>]"
  echo "  buildscope help"

when isMainModule:
  var cmd = "help"
  var targetDir = "."
  var port = 8420
  var asJson = false

  let args = commandLineParams()
  var i = 0
  if args.len > 0 and not args[0].startsWith("-"):
    cmd = args[0].toLowerAscii()
    i = 1
  while i < args.len:
    let a = args[i]
    if a == "--dir" or a == "-d":
      if i + 1 < args.len:
        targetDir = args[i + 1]
        inc i
    elif a.startsWith("--dir="):
      targetDir = a[6 .. ^1]
    elif a == "--port" or a == "-p":
      if i + 1 < args.len:
        port = parseInt(args[i + 1])
        inc i
    elif a.startsWith("--port="):
      port = parseInt(a[7 .. ^1])
    elif a == "--json" or a == "-j":
      asJson = true
    elif a == "--help" or a == "-h":
      cmd = "help"
    inc i

  case cmd
  of "scan":
    let report = analyzeWorkspace(targetDir)
    if asJson:
      echo report.toJson().pretty()
    else:
      printSummary(report)
  of "serve":
    serveWorkspace(targetDir, port)
  else:
    printHelp()
