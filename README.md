# BuildScope

[![CI](https://github.com/birthdates/buildscope/actions/workflows/ci.yml/badge.svg)](https://github.com/birthdates/buildscope/actions/workflows/ci.yml)
[![License: GPL-3.0](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)
[![Language: Nim](https://img.shields.io/badge/Nim-2.0%2B-yellow.svg)](https://nim-lang.org/)

**BuildScope** is a fast, zero-dependency multi-ecosystem dependency graph analyzer, circular dependency detector, and SPDX license auditor powered by **Nim**, with a clean interactive web UI.

Point it at any repository or monorepo and it automatically parses `package.json`, `Cargo.toml`, `go.mod`, and `*.nimble` manifests, builds a unified dependency graph, detects cycles using Tarjan's Strongly Connected Components algorithm, flags duplicate package versions, computes blast radius and depth metrics, audits SPDX license risk, and serves an interactive dashboard.

![BuildScope Dashboard Preview](docs/preview.svg)

## Features

- **Multi-Ecosystem Parsing** — Native Nim parsers for **npm** (`package.json`), **Rust** (`Cargo.toml`), **Go** (`go.mod`), and **Nim** (`*.nimble`).
- **Circular Dependency Detection** — Uses Tarjan's SCC algorithm to pinpoint exact dependency cycles.
- **Duplicate Version Skew** — Flags packages resolved to multiple incompatible versions inside the same ecosystem.
- **SPDX License Risk Audit** — Classifies dependencies as low (permissive), medium (weak copyleft), high (strong copyleft / unlicensed), or unknown.
- **Blast Radius & Depth Analysis** — BFS depth layering and reverse-BFS impact scoring so you know which transitive packages affect the most dependents.
- **Zero-Dependency Native Binary** — Built purely with Nim's standard library (`std/asynchttpserver`, `std/json`, `std/tables`, `std/sets`).
- **Interactive Web Dashboard** — Layered SVG dependency graph, ecosystem filter tabs, live search, findings drawer, and sortable inventory table.

## Quick Start

```bash
# Build, scan the bundled multi-ecosystem demo workspace, and launch the UI
make demo
```

Then open **http://127.0.0.1:8420** in your browser.

### Other Commands

```bash
make build       # Compile debug binary to bin/buildscope
make release     # Compile optimized release binary
make test        # Run Nim unit & integration tests
make scan-demo   # Print CLI report for the bundled demo workspace
make run         # Serve the current directory in the web UI
make clean       # Remove build artifacts and nimcache
```

### CLI Usage

```bash
./bin/buildscope scan  --dir ./demo           # Human-readable summary
./bin/buildscope scan  --dir ./demo --json    # Machine-readable JSON report
./bin/buildscope serve --dir ./demo --port 8420
```

## Project Layout

```text
buildscope/
├── src/
│   ├── buildscope.nim       # CLI & server entry point
│   ├── types.nim            # Core graph data structures & JSON serialization
│   ├── graph.nim            # Tarjan SCC, BFS depth, blast radius, topo sort
│   ├── licenses.nim         # SPDX license classifier & policy auditor
│   ├── analyzer.nim         # Workspace discovery & report aggregation
│   ├── server.nim           # Embedded HTTP API & static dashboard server
│   └── parsers/             # npm, cargo, go.mod, and nimble parsers
├── web/                     # Single-page dashboard (HTML/CSS/JS + SVG graph)
├── demo/                    # Sample multi-ecosystem workspace
├── tests/                   # Unit & integration test suite
├── docs/preview.svg         # Rendered dashboard preview
└── .github/workflows/ci.yml # GitHub Actions CI pipeline
```

## License

This project is licensed under the **GNU General Public License v3.0 (GPL-3.0)** — see the [LICENSE](LICENSE) file for full details.
