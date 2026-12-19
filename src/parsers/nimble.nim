import std/[strutils, os]
import ../types
import ../licenses

proc stripQuotes(s: string): string =
  result = s.strip()
  if result.len >= 2 and result[0] == '"' and result[^1] == '"':
    result = result[1 .. ^2]

proc parseNimbleManifest*(path: string, nodes: var seq[PackageNode], edges: var seq[DepEdge]) =
  let raw = readFile(path)
  let relName = extractFilename(path)
  var pkgName = relName.changeFileExt("")
  var pkgVer = "0.1.0"
  var pkgLic = "GPL-3.0"
  var deps: seq[tuple[name, constraint: string]] = @[]

  for line in raw.splitLines():
    let trimmed = line.split('#')[0].strip()
    if trimmed.len == 0:
      continue
    if trimmed.startsWith("version"):
      let eq = trimmed.find('=')
      if eq > 0: pkgVer = stripQuotes(trimmed[eq + 1 .. ^1])
    elif trimmed.startsWith("license"):
      let eq = trimmed.find('=')
      if eq > 0: pkgLic = stripQuotes(trimmed[eq + 1 .. ^1])
    elif trimmed.startsWith("requires "):
      let spec = stripQuotes(trimmed[9 .. ^1])
      for entry in spec.split(','):
        let e = entry.strip()
        if e.len == 0: continue
        let parts = e.splitWhitespace()
        let name = parts[0]
        let constraint = if parts.len > 1: parts[1 .. ^1].join(" ") else: "any"
        deps.add((name, constraint))

  let rootId = makeNodeId(ecoNim, pkgName, pkgVer)
  let (rootRisk, _) = classifyLicense(pkgLic)
  var rootDeps: seq[string] = @[]

  for d in deps:
    let cleanVer = d.constraint.replace(">=", "").replace("<=", "").replace("~=", "").strip()
    let depVer = if cleanVer.len > 0 and cleanVer != "any": cleanVer else: "latest"
    let depId = makeNodeId(ecoNim, d.name, depVer)
    let lic = "MIT"
    let (risk, _) = classifyLicense(lic)
    nodes.add(PackageNode(
      id: depId,
      name: d.name,
      version: depVer,
      ecosystem: ecoNim,
      license: lic,
      licenseRisk: risk,
      kind: dkRuntime,
      isRoot: false,
      estimatedKb: 65 + (d.name.len * 23) mod 260,
      sourceFile: relName,
      dependencies: @[]
    ))
    edges.add(DepEdge(
      source: rootId,
      target: depId,
      constraint: d.constraint,
      kind: dkRuntime
    ))
    rootDeps.add(depId)

  nodes.add(PackageNode(
    id: rootId,
    name: pkgName,
    version: pkgVer,
    ecosystem: ecoNim,
    license: pkgLic,
    licenseRisk: rootRisk,
    kind: dkRuntime,
    isRoot: true,
    depth: 0,
    estimatedKb: 150,
    sourceFile: relName,
    dependencies: rootDeps
  ))
