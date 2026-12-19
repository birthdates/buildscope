import std/[json, strutils, os]
import ../types
import ../licenses

proc cleanVersion(v: string): string =
  result = v.strip()
  for prefix in ["^", "~", ">=", "<=", ">", "<", "="]:
    if result.startsWith(prefix):
      result = result[prefix.len .. ^1].strip()
  if result.len == 0:
    result = "latest"

proc estimateSizeKb(name: string, kind: DepKind): int =
  let base = 40 + (name.len * 18) mod 420
  if kind == dkDev: base + 120 else: base

proc addDepSection(doc: JsonNode, sectionName: string, kind: DepKind,
                   rootId, relName: string,
                   nodes: var seq[PackageNode], edges: var seq[DepEdge],
                   rootDeps: var seq[string]) =
  if doc.hasKey(sectionName) and doc[sectionName].kind == JObject:
    for depName, verNode in doc[sectionName].pairs:
      let rawVer = verNode.getStr("latest")
      let cleanVer = cleanVersion(rawVer)
      let depId = makeNodeId(ecoNpm, depName, cleanVer)
      let lic =
        if depName.contains("gpl") or depName.contains("agpl"): "GPL-3.0"
        elif depName.contains("mpl"): "MPL-2.0"
        else: "MIT"
      let (risk, _) = classifyLicense(lic)
      nodes.add(PackageNode(
        id: depId,
        name: depName,
        version: cleanVer,
        ecosystem: ecoNpm,
        license: lic,
        licenseRisk: risk,
        kind: kind,
        isRoot: false,
        estimatedKb: estimateSizeKb(depName, kind),
        sourceFile: relName,
        dependencies: @[]
      ))
      edges.add(DepEdge(
        source: rootId,
        target: depId,
        constraint: rawVer,
        kind: kind
      ))
      rootDeps.add(depId)

proc parseNpmManifest*(path: string, nodes: var seq[PackageNode], edges: var seq[DepEdge]) =
  let raw = readFile(path)
  let doc = parseJson(raw)
  let relName = extractFilename(path)
  let pkgName = doc.getOrDefault("name").getStr(relName)
  let pkgVer = doc.getOrDefault("version").getStr("0.1.0")
  let pkgLic = doc.getOrDefault("license").getStr("MIT")
  let (rootRisk, _) = classifyLicense(pkgLic)
  let rootId = makeNodeId(ecoNpm, pkgName, pkgVer)

  var rootDeps: seq[string] = @[]

  addDepSection(doc, "dependencies", dkRuntime, rootId, relName, nodes, edges, rootDeps)
  addDepSection(doc, "devDependencies", dkDev, rootId, relName, nodes, edges, rootDeps)
  addDepSection(doc, "peerDependencies", dkPeer, rootId, relName, nodes, edges, rootDeps)

  # Optional buildscope metadata for transitive/demo edges & overrides
  if doc.hasKey("buildscope") and doc["buildscope"].kind == JObject:
    let meta = doc["buildscope"]
    if meta.hasKey("packages") and meta["packages"].kind == JObject:
      for pkgKey, info in meta["packages"].pairs:
        let parts = pkgKey.split('@')
        let name = parts[0]
        let ver = if parts.len > 1: parts[1] else: "latest"
        let id = makeNodeId(ecoNpm, name, ver)
        let lic = info.getOrDefault("license").getStr("MIT")
        let sizeKb = info.getOrDefault("sizeKb").getInt(estimateSizeKb(name, dkRuntime))
        let (risk, _) = classifyLicense(lic)
        var tDeps: seq[string] = @[]
        if info.hasKey("deps") and info["deps"].kind == JArray:
          for d in info["deps"].items:
            let dp = d.getStr().split('@')
            let dn = dp[0]
            let dv = if dp.len > 1: dp[1] else: "latest"
            let dId = makeNodeId(ecoNpm, dn, dv)
            tDeps.add(dId)
            edges.add(DepEdge(
              source: id,
              target: dId,
              constraint: dv,
              kind: dkRuntime
            ))
        var found = false
        for i in 0 ..< nodes.len:
          if nodes[i].id == id:
            nodes[i].license = lic
            nodes[i].licenseRisk = risk
            nodes[i].estimatedKb = sizeKb
            nodes[i].dependencies = tDeps
            found = true
            break
        if not found:
          nodes.add(PackageNode(
            id: id,
            name: name,
            version: ver,
            ecosystem: ecoNpm,
            license: lic,
            licenseRisk: risk,
            kind: dkRuntime,
            isRoot: false,
            estimatedKb: sizeKb,
            sourceFile: relName,
            dependencies: tDeps
          ))

  nodes.add(PackageNode(
    id: rootId,
    name: pkgName,
    version: pkgVer,
    ecosystem: ecoNpm,
    license: pkgLic,
    licenseRisk: rootRisk,
    kind: dkRuntime,
    isRoot: true,
    depth: 0,
    estimatedKb: 120,
    sourceFile: relName,
    dependencies: rootDeps
  ))
