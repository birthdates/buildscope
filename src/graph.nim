import std/[tables, sets, deques, algorithm, strutils]
import types

proc findCycles*(nodes: seq[PackageNode], edges: seq[DepEdge]): seq[CycleGroup] =
  ## Tarjan's Strongly Connected Components algorithm to detect dependency cycles.
  var adj = initTable[string, seq[string]]()
  var ecoMap = initTable[string, Ecosystem]()
  for n in nodes:
    adj[n.id] = @[]
    ecoMap[n.id] = n.ecosystem
  for e in edges:
    if adj.hasKey(e.source) and adj.hasKey(e.target):
      adj[e.source].add(e.target)

  var index = 0
  var indices = initTable[string, int]()
  var lowlink = initTable[string, int]()
  var onStack = initHashSet[string]()
  var stack: seq[string] = @[]
  var cycles: seq[CycleGroup] = @[]

  proc strongConnect(v: string) =
    indices[v] = index
    lowlink[v] = index
    inc index
    stack.add(v)
    onStack.incl(v)

    for w in adj.getOrDefault(v, @[]):
      if not indices.hasKey(w):
        strongConnect(w)
        lowlink[v] = min(lowlink[v], lowlink[w])
      elif w in onStack:
        lowlink[v] = min(lowlink[v], indices[w])

    if lowlink[v] == indices[v]:
      var scc: seq[string] = @[]
      while true:
        let w = stack.pop()
        onStack.excl(w)
        scc.add(w)
        if w == v:
          break
      if scc.len > 1 or (scc.len == 1 and v in adj.getOrDefault(v, @[])):
        scc.sort()
        cycles.add(CycleGroup(
          nodes: scc,
          ecosystem: ecoMap.getOrDefault(scc[0], ecoNpm)
        ))

  for n in nodes:
    if not indices.hasKey(n.id):
      strongConnect(n.id)

  return cycles

proc computeDepths*(nodes: var seq[PackageNode], edges: seq[DepEdge]): int =
  ## BFS from all root nodes to calculate shortest dependency depth.
  var adj = initTable[string, seq[string]]()
  var idxMap = initTable[string, int]()
  for i, n in nodes:
    adj[n.id] = @[]
    idxMap[n.id] = i
    nodes[i].depth = if n.isRoot: 0 else: -1

  for e in edges:
    if adj.hasKey(e.source) and idxMap.hasKey(e.target):
      adj[e.source].add(e.target)

  var q = initDeque[string]()
  for n in nodes:
    if n.isRoot:
      q.addLast(n.id)

  var maxD = 0
  while q.len > 0:
    let cur = q.popFirst()
    let curDepth = nodes[idxMap[cur]].depth
    for nxt in adj.getOrDefault(cur, @[]):
      let ni = idxMap[nxt]
      if nodes[ni].depth == -1:
        nodes[ni].depth = curDepth + 1
        maxD = max(maxD, nodes[ni].depth)
        q.addLast(nxt)

  for i in 0 ..< nodes.len:
    if nodes[i].depth == -1:
      nodes[i].depth = 1
      maxD = max(maxD, 1)
  return maxD

proc computeBlastRadius*(nodes: var seq[PackageNode], edges: seq[DepEdge]) =
  ## Reverse-BFS to count how many packages transitively depend on each node.
  var revAdj = initTable[string, seq[string]]()
  for n in nodes:
    revAdj[n.id] = @[]
  for e in edges:
    if revAdj.hasKey(e.target) and revAdj.hasKey(e.source):
      revAdj[e.target].add(e.source)

  for i in 0 ..< nodes.len:
    var visited = initHashSet[string]()
    var q = initDeque[string]()
    visited.incl(nodes[i].id)
    q.addLast(nodes[i].id)
    while q.len > 0:
      let cur = q.popFirst()
      for parent in revAdj.getOrDefault(cur, @[]):
        if parent notin visited:
          visited.incl(parent)
          q.addLast(parent)
    nodes[i].blastRadius = max(0, visited.len - 1)

proc topologicalSort*(nodes: seq[PackageNode], edges: seq[DepEdge]): seq[string] =
  var inDeg = initTable[string, int]()
  var adj = initTable[string, seq[string]]()
  for n in nodes:
    inDeg[n.id] = 0
    adj[n.id] = @[]
  for e in edges:
    if adj.hasKey(e.source) and inDeg.hasKey(e.target):
      adj[e.source].add(e.target)
      inDeg[e.target] = inDeg[e.target] + 1

  var q = initDeque[string]()
  for n in nodes:
    if inDeg[n.id] == 0:
      q.addLast(n.id)

  result = @[]
  while q.len > 0:
    let cur = q.popFirst()
    result.add(cur)
    for nxt in adj.getOrDefault(cur, @[]):
      inDeg[nxt] = inDeg[nxt] - 1
      if inDeg[nxt] == 0:
        q.addLast(nxt)

proc findDuplicates*(nodes: seq[PackageNode]): seq[DuplicateGroup] =
  var seen = initTable[string, tuple[eco: Ecosystem, name: string, versions: HashSet[string]]]()
  for n in nodes:
    if n.isRoot:
      continue
    let key = $n.ecosystem & ":" & n.name.toLowerAscii()
    if not seen.hasKey(key):
      seen[key] = (n.ecosystem, n.name, initHashSet[string]())
    seen[key].versions.incl(n.version)

  result = @[]
  for _, v in seen.pairs:
    if v.versions.len > 1:
      var vers: seq[string] = @[]
      for ver in v.versions:
        vers.add(ver)
      vers.sort()
      result.add(DuplicateGroup(
        name: v.name,
        ecosystem: v.eco,
        versions: vers
      ))

proc computeHealthScore*(totalPkgs, cycleCount, dupeCount, highRiskCount, maxDepth: int): int =
  if totalPkgs == 0:
    return 100
  var score = 100
  score -= min(35, cycleCount * 12)
  score -= min(25, dupeCount * 5)
  score -= min(25, highRiskCount * 8)
  if maxDepth > 5:
    score -= min(15, (maxDepth - 5) * 3)
  return max(0, score)
