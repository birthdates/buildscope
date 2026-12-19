import std/[os, tables, sets, strutils]
import types, graph, licenses
import parsers/[npm, cargo, gomod, nimble]

proc deduplicateNodes(nodes: seq[PackageNode]): seq[PackageNode] =
  var seen = initTable[string, int]()
  result = @[]
  for n in nodes:
    if seen.hasKey(n.id):
      let idx = seen[n.id]
      if n.isRoot:
        result[idx].isRoot = true
        result[idx].depth = 0
      if n.estimatedKb > result[idx].estimatedKb:
        result[idx].estimatedKb = n.estimatedKb
      for d in n.dependencies:
        if d notin result[idx].dependencies:
          result[idx].dependencies.add(d)
    else:
      seen[n.id] = result.len
      result.add(n)

proc deduplicateEdges(edges: seq[DepEdge]): seq[DepEdge] =
  var seen = initHashSet[string]()
  result = @[]
  for e in edges:
    let k = e.source & "->" & e.target
    if k notin seen:
      seen.incl(k)
      result.add(e)

proc analyzeWorkspace*(rootDir: string): WorkspaceReport =
  let absRoot = expandFilename(rootDir)
  var rawNodes: seq[PackageNode] = @[]
  var rawEdges: seq[DepEdge] = @[]
  var manifests: seq[string] = @[]

  for kind, path in walkDir(absRoot):
    if kind != pcFile:
      continue
    let name = extractFilename(path)
    if name == "package.json":
      manifests.add(name)
      parseNpmManifest(path, rawNodes, rawEdges)
    elif name == "Cargo.toml":
      manifests.add(name)
      parseCargoManifest(path, rawNodes, rawEdges)
    elif name == "go.mod":
      manifests.add(name)
      parseGoMod(path, rawNodes, rawEdges)
    elif name.endsWith(".nimble"):
      manifests.add(name)
      parseNimbleManifest(path, rawNodes, rawEdges)

  var nodes = deduplicateNodes(rawNodes)
  let edges = deduplicateEdges(rawEdges)

  let maxDepth = computeDepths(nodes, edges)
  computeBlastRadius(nodes, edges)
  let cycles = findCycles(nodes, edges)
  let dupes = findDuplicates(nodes)
  let findings = auditLicenses(nodes)
  let topo = topologicalSort(nodes, edges)

  var ecoCounts = initTable[string, int]()
  var totalKb = 0
  for n in nodes:
    let key = $n.ecosystem
    ecoCounts[key] = ecoCounts.getOrDefault(key, 0) + 1
    totalKb += n.estimatedKb

  var highRisk = 0
  for f in findings:
    if f.risk == lrHigh:
      inc highRisk

  let health = computeHealthScore(nodes.len, cycles.len, dupes.len, highRisk, maxDepth)

  result = WorkspaceReport(
    rootPath: absRoot,
    manifestFiles: manifests,
    nodes: nodes,
    edges: edges,
    cycles: cycles,
    duplicates: dupes,
    licenseFindings: findings,
    topoOrder: topo,
    totalPackages: nodes.len,
    totalEdges: edges.len,
    maxDepth: maxDepth,
    totalEstimatedKb: totalKb,
    healthScore: health,
    ecosystemCounts: ecoCounts
  )
