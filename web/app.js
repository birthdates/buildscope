let reportData = null;
let activeEco = "all";
let searchQuery = "";

const ECO_COLORS = {
  npm: "#cb3837",
  cargo: "#f97316",
  go: "#06b6d4",
  nim: "#eab308"
};

function fmtSize(kb) {
  if (kb >= 1024) return `${(kb / 1024).toFixed(2)} MB`;
  return `${kb} KB`;
}

function getFilteredNodes() {
  if (!reportData) return [];
  const q = searchQuery.toLowerCase();
  return reportData.nodes.filter(n => {
    if (activeEco !== "all" && n.ecosystem !== activeEco) return false;
    if (!q) return true;
    return (
      n.name.toLowerCase().includes(q) ||
      n.license.toLowerCase().includes(q) ||
      n.sourceFile.toLowerCase().includes(q) ||
      n.ecosystem.toLowerCase().includes(q)
    );
  });
}

function renderKpis(r) {
  document.getElementById("workspace-path").textContent = r.rootPath;
  document.getElementById("kpi-packages").textContent = r.summary.totalPackages;
  document.getElementById("kpi-manifests").textContent = r.manifestFiles.join(", ") || "No manifests";
  document.getElementById("kpi-edges").textContent = r.summary.totalEdges;
  document.getElementById("kpi-depth").textContent = `Max depth ${r.summary.maxDepth}`;
  document.getElementById("kpi-cycles").textContent = r.summary.cycleCount;
  document.getElementById("kpi-dupes").textContent = r.summary.duplicateCount;
  document.getElementById("kpi-licenses").textContent = r.summary.highRiskLicenses;
  document.getElementById("kpi-size").textContent = fmtSize(r.summary.totalEstimatedKb);

  const score = r.summary.healthScore;
  document.getElementById("health-score").textContent = `${score}/100`;
  const dot = document.getElementById("health-dot");
  dot.style.background = score >= 80 ? "#22c55e" : score >= 55 ? "#f59e0b" : "#ef4444";
}

function renderFindings(r) {
  const el = document.getElementById("findings-list");
  el.innerHTML = "";

  r.cycles.forEach(c => {
    const names = c.nodes.map(id => id.split(":")[1] || id).join(" ⇄ ");
    el.innerHTML += `
      <div class="finding high">
        <strong>Circular Dependency (${c.ecosystem})</strong>
        <div>${names}</div>
      </div>`;
  });

  r.duplicates.forEach(d => {
    el.innerHTML += `
      <div class="finding">
        <strong>Duplicate Package: ${d.name} (${d.ecosystem})</strong>
        <div>Resolved versions: ${d.versions.join(", ")}</div>
      </div>`;
  });

  r.licenseFindings.forEach(f => {
    const cls = f.risk === "high" ? "high" : "";
    el.innerHTML += `
      <div class="finding ${cls}">
        <strong>License [${f.risk.toUpperCase()}]: ${f.packageName}</strong>
        <div>${f.license} — ${f.reason}</div>
      </div>`;
  });

  if (el.innerHTML === "") {
    el.innerHTML = `
      <div class="finding info">
        <strong>All clear!</strong>
        <div>No cycles, duplicate versions, or license policy warnings detected.</div>
      </div>`;
  }
}

function renderTable(nodes) {
  const tbody = document.getElementById("pkg-tbody");
  document.getElementById("table-count").textContent = `${nodes.length} packages`;
  tbody.innerHTML = nodes
    .sort((a, b) => (b.isRoot - a.isRoot) || (b.blastRadius - a.blastRadius) || a.name.localeCompare(b.name))
    .map(n => `
      <tr>
        <td><strong>${n.name}</strong> ${n.isRoot ? '<span class="muted">(root)</span>' : ''}</td>
        <td><span class="pill pill-${n.ecosystem}">${n.ecosystem}</span></td>
        <td><code>${n.version}</code></td>
        <td>${n.kind}</td>
        <td>${n.depth}</td>
        <td>${n.blastRadius}</td>
        <td>${fmtSize(n.estimatedKb)}</td>
        <td class="risk-${n.licenseRisk}">${n.license}</td>
      </tr>
    `).join("");
}

function renderGraph(nodes, edges) {
  const svg = document.getElementById("dep-graph");
  const W = 880, H = 460;
  svg.innerHTML = "";

  const nodeIds = new Set(nodes.map(n => n.id));
  const visibleEdges = edges.filter(e => nodeIds.has(e.source) && nodeIds.has(e.target));

  const cycleSet = new Set();
  (reportData.cycles || []).forEach(c => c.nodes.forEach(id => cycleSet.add(id)));

  // Layered radial/column layout by depth
  const layers = new Map();
  nodes.forEach(n => {
    const d = n.depth;
    if (!layers.has(d)) layers.set(d, []);
    layers.get(d).push(n);
  });

  const depths = Array.from(layers.keys()).sort((a, b) => a - b);
  const pos = new Map();
  depths.forEach((d, colIdx) => {
    const colNodes = layers.get(d);
    const x = depths.length === 1 ? W / 2 : 95 + (colIdx / (depths.length - 1)) * (W - 190);
    colNodes.forEach((n, rowIdx) => {
      const y = 55 + ((rowIdx + 0.5) / colNodes.length) * (H - 110);
      pos.set(n.id, { x, y });
    });
  });

  const ns = "http://www.w3.org/2000/svg";

  visibleEdges.forEach(e => {
    const p1 = pos.get(e.source);
    const p2 = pos.get(e.target);
    if (!p1 || !p2) return;
    const isCycleEdge = cycleSet.has(e.source) && cycleSet.has(e.target);
    const line = document.createElementNS(ns, "line");
    line.setAttribute("x1", p1.x);
    line.setAttribute("y1", p1.y);
    line.setAttribute("x2", p2.x);
    line.setAttribute("y2", p2.y);
    line.setAttribute("stroke", isCycleEdge ? "#ef4444" : "#334155");
    line.setAttribute("stroke-width", isCycleEdge ? "2.4" : "1.4");
    line.setAttribute("stroke-opacity", isCycleEdge ? "0.95" : "0.75");
    svg.appendChild(line);
  });

  nodes.forEach(n => {
    const p = pos.get(n.id);
    if (!p) return;
    const g = document.createElementNS(ns, "g");
    const isCycle = cycleSet.has(n.id);
    const r = n.isRoot ? 15 : 10 + Math.min(8, n.blastRadius * 1.6);
    const fill = isCycle ? "#ef4444" : (n.isRoot ? "#38bdf8" : (ECO_COLORS[n.ecosystem] || "#64748b"));

    const circle = document.createElementNS(ns, "circle");
    circle.setAttribute("cx", p.x);
    circle.setAttribute("cy", p.y);
    circle.setAttribute("r", r);
    circle.setAttribute("fill", fill);
    circle.setAttribute("stroke", "#0b0f17");
    circle.setAttribute("stroke-width", "2");
    g.appendChild(circle);

    const text = document.createElementNS(ns, "text");
    text.setAttribute("x", p.x);
    text.setAttribute("y", p.y + r + 13);
    text.setAttribute("text-anchor", "middle");
    text.setAttribute("fill", "#cbd5e1");
    text.setAttribute("font-size", "10.5");
    text.textContent = n.name.length > 18 ? n.name.slice(0, 17) + "…" : n.name;
    g.appendChild(text);

    const title = document.createElementNS(ns, "title");
    title.textContent = `${n.name}@${n.version}\nEcosystem: ${n.ecosystem}\nLicense: ${n.license}\nDepth: ${n.depth} | Blast Radius: ${n.blastRadius}`;
    g.appendChild(title);

    svg.appendChild(g);
  });
}

function refreshView() {
  if (!reportData) return;
  const filtered = getFilteredNodes();
  renderTable(filtered);
  renderGraph(filtered, reportData.edges);
}

async function init() {
  const res = await fetch("/api/report");
  reportData = await res.json();
  renderKpis(reportData);
  renderFindings(reportData);
  refreshView();

  document.querySelectorAll(".tab").forEach(btn => {
    btn.addEventListener("click", () => {
      document.querySelectorAll(".tab").forEach(b => b.classList.remove("active"));
      btn.classList.add("active");
      activeEco = btn.dataset.eco;
      refreshView();
    });
  });

  document.getElementById("search-input").addEventListener("input", e => {
    searchQuery = e.target.value;
    refreshView();
  });
}

init().catch(err => {
  document.getElementById("workspace-path").textContent = "Failed to load report: " + err.message;
});
