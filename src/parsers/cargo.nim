import std/[strutils, os]
import ../types
import ../licenses

proc stripQuotes(s: string): string =
  result = s.strip()
  if result.len >= 2 and ((result[0] == '"' and result[^1] == '"') or (result[0] == '\'' and result[^1] == '\'')):
    result = result[1 .. ^2]

proc parseCargoManifest*(path: string, nodes: var seq[PackageNode], edges: var seq[DepEdge]) =
  let raw = readFile(path)
  let relName = extractFilename(path)
  var pkgName = "rust-crate"
  var pkgVer = "0.1.0"
  var pkgLic = "Apache-2.0"
  var section = ""
  var deps: seq[tuple[name, ver: string, kind: DepKind]] = @[]

  for line in raw.splitLines():
    let trimmed = line.split('#')[0].strip()
    if trimmed.len == 0:
      continue
    if trimmed.startsWith('[') and trimmed.endsWith(']'):
      section = trimmed[1 .. ^2].strip().toLowerAscii()
      continue
    let eqPos = trimmed.find('=')
    if eqPos <= 0:
      continue
    let key = trimmed[0 ..< eqPos].strip()
    let val = trimmed[eqPos + 1 .. ^1].strip()

    if section == "package":
      case key
      of "name": pkgName = stripQuotes(val)
      of "version": pkgVer = stripQuotes(val)
      of "license": pkgLic = stripQuotes(val)
      else: discard
    elif section == "dependencies" or section == "dev-dependencies" or section == "build-dependencies":
      let kind =
        if section == "dev-dependencies": dkDev
        elif section == "build-dependencies": dkBuild
        else: dkRuntime
      var ver = "latest"
      if val.startsWith('{'):
        let vIdx = val.find("version")
        if vIdx >= 0:
          let sub = val[vIdx .. ^1]
          let q1 = sub.find('"')
          if q1 >= 0:
            let q2 = sub.find('"', q1 + 1)
            if q2 > q1:
              ver = sub[q1 + 1 ..< q2]
      else:
        ver = stripQuotes(val)
      deps.add((key, ver, kind))

  let rootId = makeNodeId(ecoCargo, pkgName, pkgVer)
  let (rootRisk, _) = classifyLicense(pkgLic)
  var rootDeps: seq[string] = @[]

  for d in deps:
    let cleanVer = d.ver.replace("^", "").replace("~", "")
    let depId = makeNodeId(ecoCargo, d.name, cleanVer)
    let lic = if d.name.contains("openssl"): "Apache-2.0" else: "MIT OR Apache-2.0"
    let (risk, _) = classifyLicense(lic)
    nodes.add(PackageNode(
      id: depId,
      name: d.name,
      version: cleanVer,
      ecosystem: ecoCargo,
      license: lic,
      licenseRisk: risk,
      kind: d.kind,
      isRoot: false,
      estimatedKb: 110 + (d.name.len * 37) mod 580,
      sourceFile: relName,
      dependencies: @[]
    ))
    edges.add(DepEdge(
      source: rootId,
      target: depId,
      constraint: d.ver,
      kind: d.kind
    ))
    rootDeps.add(depId)

  nodes.add(PackageNode(
    id: rootId,
    name: pkgName,
    version: pkgVer,
    ecosystem: ecoCargo,
    license: pkgLic,
    licenseRisk: rootRisk,
    kind: dkRuntime,
    isRoot: true,
    depth: 0,
    estimatedKb: 240,
    sourceFile: relName,
    dependencies: rootDeps
  ))
