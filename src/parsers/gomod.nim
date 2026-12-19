import std/[strutils, os]
import ../types
import ../licenses

proc parseGoMod*(path: string, nodes: var seq[PackageNode], edges: var seq[DepEdge]) =
  let raw = readFile(path)
  let relName = extractFilename(path)
  var modName = "go-module"
  var inRequireBlock = false
  var deps: seq[tuple[name, ver: string, indirect: bool]] = @[]

  for line in raw.splitLines():
    let indirect = line.contains("// indirect")
    let trimmed = line.split("//")[0].strip()
    if trimmed.len == 0:
      continue
    if trimmed.startsWith("module "):
      modName = trimmed[7 .. ^1].strip()
    elif trimmed == "require (":
      inRequireBlock = true
    elif inRequireBlock and trimmed == ")":
      inRequireBlock = false
    elif inRequireBlock:
      let parts = trimmed.splitWhitespace()
      if parts.len >= 2:
        deps.add((parts[0], parts[1], indirect))
    elif trimmed.startsWith("require "):
      let parts = trimmed[8 .. ^1].splitWhitespace()
      if parts.len >= 2:
        deps.add((parts[0], parts[1], indirect))

  let rootId = makeNodeId(ecoGo, modName, "1.0.0")
  let (rootRisk, _) = classifyLicense("Apache-2.0")
  var rootDeps: seq[string] = @[]

  for d in deps:
    let cleanVer = if d.ver.startsWith("v"): d.ver[1 .. ^1] else: d.ver
    let depId = makeNodeId(ecoGo, d.name, cleanVer)
    let lic = if d.name.contains("hashicorp"): "MPL-2.0" else: "BSD-3-Clause"
    let (risk, _) = classifyLicense(lic)
    nodes.add(PackageNode(
      id: depId,
      name: d.name,
      version: cleanVer,
      ecosystem: ecoGo,
      license: lic,
      licenseRisk: risk,
      kind: if d.indirect: dkBuild else: dkRuntime,
      isRoot: false,
      estimatedKb: 95 + (d.name.len * 29) mod 460,
      sourceFile: relName,
      dependencies: @[]
    ))
    edges.add(DepEdge(
      source: rootId,
      target: depId,
      constraint: d.ver,
      kind: if d.indirect: dkBuild else: dkRuntime
    ))
    rootDeps.add(depId)

  nodes.add(PackageNode(
    id: rootId,
    name: modName,
    version: "1.0.0",
    ecosystem: ecoGo,
    license: "Apache-2.0",
    licenseRisk: rootRisk,
    kind: dkRuntime,
    isRoot: true,
    depth: 0,
    estimatedKb: 180,
    sourceFile: relName,
    dependencies: rootDeps
  ))
