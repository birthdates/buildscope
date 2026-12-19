import std/[unittest, json]
import ../src/[types, licenses, graph, analyzer]

suite "BuildScope License Classifier":
  test "classifies permissive licenses as low risk":
    check classifyLicense("MIT").risk == lrLow
    check classifyLicense("Apache-2.0").risk == lrLow
    check classifyLicense("BSD-3-Clause").risk == lrLow
    check classifyLicense("MIT OR Apache-2.0").risk == lrLow

  test "classifies weak copyleft as medium risk":
    check classifyLicense("MPL-2.0").risk == lrMedium
    check classifyLicense("LGPL-3.0").risk == lrMedium

  test "classifies strong copyleft as high risk":
    check classifyLicense("GPL-3.0").risk == lrHigh
    check classifyLicense("AGPL-3.0").risk == lrHigh

  test "classifies empty/unknown as unknown risk":
    check classifyLicense("").risk == lrUnknown
    check classifyLicense("Custom-EULA").risk == lrUnknown

suite "BuildScope Graph Algorithms":
  test "detects circular dependency with Tarjan SCC":
    let nodes = @[
      PackageNode(id: "npm:a@1.0", name: "a", version: "1.0", ecosystem: ecoNpm),
      PackageNode(id: "npm:b@1.0", name: "b", version: "1.0", ecosystem: ecoNpm),
      PackageNode(id: "npm:c@1.0", name: "c", version: "1.0", ecosystem: ecoNpm)
    ]
    let edges = @[
      DepEdge(source: "npm:a@1.0", target: "npm:b@1.0", kind: dkRuntime),
      DepEdge(source: "npm:b@1.0", target: "npm:a@1.0", kind: dkRuntime),
      DepEdge(source: "npm:b@1.0", target: "npm:c@1.0", kind: dkRuntime)
    ]
    let cycles = findCycles(nodes, edges)
    check cycles.len == 1
    check cycles[0].nodes.len == 2

  test "detects duplicate package versions":
    let nodes = @[
      PackageNode(id: "npm:lodash@4.17.15", name: "lodash", version: "4.17.15", ecosystem: ecoNpm, isRoot: false),
      PackageNode(id: "npm:lodash@4.17.21", name: "lodash", version: "4.17.21", ecosystem: ecoNpm, isRoot: false),
      PackageNode(id: "npm:react@18.3.1", name: "react", version: "18.3.1", ecosystem: ecoNpm, isRoot: false)
    ]
    let dupes = findDuplicates(nodes)
    check dupes.len == 1
    check dupes[0].name == "lodash"
    check dupes[0].versions == @["4.17.15", "4.17.21"]

  test "computes depths and blast radius":
    var nodes = @[
      PackageNode(id: "npm:root@1.0", name: "root", version: "1.0", ecosystem: ecoNpm, isRoot: true),
      PackageNode(id: "npm:mid@1.0", name: "mid", version: "1.0", ecosystem: ecoNpm, isRoot: false),
      PackageNode(id: "npm:leaf@1.0", name: "leaf", version: "1.0", ecosystem: ecoNpm, isRoot: false)
    ]
    let edges = @[
      DepEdge(source: "npm:root@1.0", target: "npm:mid@1.0", kind: dkRuntime),
      DepEdge(source: "npm:mid@1.0", target: "npm:leaf@1.0", kind: dkRuntime)
    ]
    let maxD = computeDepths(nodes, edges)
    computeBlastRadius(nodes, edges)
    check maxD == 2
    check nodes[0].depth == 0
    check nodes[1].depth == 1
    check nodes[2].depth == 2
    check nodes[2].blastRadius == 2

suite "BuildScope Demo Workspace Integration":
  test "analyzes multi-ecosystem demo workspace and serializes JSON":
    let report = analyzeWorkspace("demo")
    check report.manifestFiles.len == 4
    check report.totalPackages > 15
    check report.cycles.len >= 1
    check report.duplicates.len >= 1
    check report.licenseFindings.len >= 1
    let j = report.toJson()
    check j.hasKey("summary")
    check j["summary"]["totalPackages"].getInt() == report.totalPackages
