import std/[asynchttpserver, asyncdispatch, json, os, strutils]
import types, analyzer

proc guessMime(path: string): string =
  if path.endsWith(".html"): "text/html; charset=utf-8"
  elif path.endsWith(".css"): "text/css; charset=utf-8"
  elif path.endsWith(".js"): "application/javascript; charset=utf-8"
  elif path.endsWith(".svg"): "image/svg+xml"
  elif path.endsWith(".png"): "image/png"
  else: "application/octet-stream"

proc resolveWebDir(): string =
  let exeDir = getAppDir()
  let candidates = @[
    joinPath(exeDir, "..", "web"),
    joinPath(getCurrentDir(), "web"),
    joinPath(exeDir, "web")
  ]
  for c in candidates:
    if dirExists(c):
      return expandFilename(c)
  return "web"

proc serveWorkspace*(dir: string, port: int) =
  let report = analyzeWorkspace(dir)
  let reportJson = $report.toJson()
  let webDir = resolveWebDir()
  var server = newAsyncHttpServer()

  proc cb(req: Request) {.async.} =
    let path = req.url.path
    if path == "/api/report":
      let headers = newHttpHeaders([
        ("Content-Type", "application/json; charset=utf-8"),
        ("Access-Control-Allow-Origin", "*")
      ])
      await req.respond(Http200, reportJson, headers)
      return

    if path == "/api/health":
      let headers = newHttpHeaders([("Content-Type", "application/json")])
      await req.respond(Http200, """{"status":"ok","service":"buildscope"}""", headers)
      return

    let relPath = if path == "/" or path == "": "index.html" else: path.strip(chars = {'/'})
    if relPath.contains(".."):
      await req.respond(Http403, "Forbidden")
      return

    let filePath = joinPath(webDir, relPath)
    if fileExists(filePath):
      let body = readFile(filePath)
      let headers = newHttpHeaders([("Content-Type", guessMime(filePath))])
      await req.respond(Http200, body, headers)
    else:
      await req.respond(Http404, "Not found: " & path)

  echo "BuildScope serving workspace: " & report.rootPath
  echo "Manifests detected: " & report.manifestFiles.join(", ")
  echo "Packages: " & $report.totalPackages & " | Edges: " & $report.totalEdges &
       " | Cycles: " & $report.cycles.len & " | Health: " & $report.healthScore & "/100"
  echo "Dashboard URL: http://127.0.0.1:" & $port
  waitFor server.serve(Port(port), cb, address = "127.0.0.1")
