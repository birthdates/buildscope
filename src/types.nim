import std/[json, tables, strutils]

type
  Ecosystem* = enum
    ecoNpm = "npm"
    ecoCargo = "cargo"
    ecoGo = "go"
    ecoNim = "nim"

  DepKind* = enum
    dkRuntime = "runtime"
    dkDev = "dev"
    dkPeer = "peer"
    dkBuild = "build"

  LicenseRisk* = enum
    lrLow = "low"
    lrMedium = "medium"
    lrHigh = "high"
    lrUnknown = "unknown"

  PackageNode* = object
    id*: string
    name*: string
    version*: string
    ecosystem*: Ecosystem
    license*: string
    licenseRisk*: LicenseRisk
    kind*: DepKind
    isRoot*: bool
    depth*: int
    blastRadius*: int
    estimatedKb*: int
    sourceFile*: string
    dependencies*: seq[string]

  DepEdge* = object
    source*: string
    target*: string
    constraint*: string
    kind*: DepKind

  CycleGroup* = object
    nodes*: seq[string]
    ecosystem*: Ecosystem

  DuplicateGroup* = object
    name*: string
    ecosystem*: Ecosystem
    versions*: seq[string]

  LicenseFinding* = object
    packageId*: string
    packageName*: string
    license*: string
    risk*: LicenseRisk
    reason*: string

  WorkspaceReport* = object
    rootPath*: string
    manifestFiles*: seq[string]
    nodes*: seq[PackageNode]
    edges*: seq[DepEdge]
    cycles*: seq[CycleGroup]
    duplicates*: seq[DuplicateGroup]
    licenseFindings*: seq[LicenseFinding]
    topoOrder*: seq[string]
    totalPackages*: int
    totalEdges*: int
    maxDepth*: int
    totalEstimatedKb*: int
    healthScore*: int
    ecosystemCounts*: Table[string, int]

proc makeNodeId*(eco: Ecosystem, name: string, version: string): string =
  let ver = if version.len > 0: version else: "latest"
  return $eco & ":" & name.strip().toLowerAscii() & "@" & ver.strip()

proc toJson*(n: PackageNode): JsonNode =
  result = %*{
    "id": n.id,
    "name": n.name,
    "version": n.version,
    "ecosystem": $n.ecosystem,
    "license": n.license,
    "licenseRisk": $n.licenseRisk,
    "kind": $n.kind,
    "isRoot": n.isRoot,
    "depth": n.depth,
    "blastRadius": n.blastRadius,
    "estimatedKb": n.estimatedKb,
    "sourceFile": n.sourceFile,
    "dependencies": n.dependencies
  }

proc toJson*(e: DepEdge): JsonNode =
  %*{
    "source": e.source,
    "target": e.target,
    "constraint": e.constraint,
    "kind": $e.kind
  }

proc toJson*(c: CycleGroup): JsonNode =
  %*{
    "nodes": c.nodes,
    "ecosystem": $c.ecosystem
  }

proc toJson*(d: DuplicateGroup): JsonNode =
  %*{
    "name": d.name,
    "ecosystem": $d.ecosystem,
    "versions": d.versions
  }

proc toJson*(f: LicenseFinding): JsonNode =
  %*{
    "packageId": f.packageId,
    "packageName": f.packageName,
    "license": f.license,
    "risk": $f.risk,
    "reason": f.reason
  }

proc toJson*(r: WorkspaceReport): JsonNode =
  var nodesArr = newJArray()
  for n in r.nodes:
    nodesArr.add(n.toJson())

  var edgesArr = newJArray()
  for e in r.edges:
    edgesArr.add(e.toJson())

  var cyclesArr = newJArray()
  for c in r.cycles:
    cyclesArr.add(c.toJson())

  var dupesArr = newJArray()
  for d in r.duplicates:
    dupesArr.add(d.toJson())

  var findingsArr = newJArray()
  for f in r.licenseFindings:
    findingsArr.add(f.toJson())

  var ecoObj = newJObject()
  for k, v in r.ecosystemCounts.pairs:
    ecoObj[k] = %v

  result = %*{
    "rootPath": r.rootPath,
    "manifestFiles": r.manifestFiles,
    "summary": {
      "totalPackages": r.totalPackages,
      "totalEdges": r.totalEdges,
      "cycleCount": r.cycles.len,
      "duplicateCount": r.duplicates.len,
      "highRiskLicenses": (block:
        var c = 0
        for f in r.licenseFindings:
          if f.risk == lrHigh: inc c
        c
      ),
      "maxDepth": r.maxDepth,
      "totalEstimatedKb": r.totalEstimatedKb,
      "healthScore": r.healthScore,
      "ecosystems": ecoObj
    },
    "nodes": nodesArr,
    "edges": edgesArr,
    "cycles": cyclesArr,
    "duplicates": dupesArr,
    "licenseFindings": findingsArr,
    "topoOrder": r.topoOrder
  }
