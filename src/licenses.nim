import std/strutils
import types

proc classifyLicense*(lic: string): tuple[risk: LicenseRisk, reason: string] =
  let norm = lic.strip().toUpperAscii()
  if norm.len == 0 or norm == "UNKNOWN" or norm == "UNSPECIFIED":
    return (lrUnknown, "No SPDX license identifier declared")

  # Permissive licenses
  const permissive = [
    "MIT", "ISC", "BSD-2-CLAUSE", "BSD-3-CLAUSE", "APACHE-2.0",
    "UNLICENSE", "CC0-1.0", "0BSD", "ZLIB", "WTFPL", "BOOST-1.0",
    "BLUEOAK-1.0.0", "ARTISTIC-2.0"
  ]
  for p in permissive:
    if norm == p or norm.startsWith(p & " ") or norm.contains(" OR " & p):
      return (lrLow, "Permissive SPDX license compatible with most projects")

  # Weak copyleft
  const weakCopyleft = ["LGPL-2.1", "LGPL-3.0", "MPL-2.0", "EPL-2.0", "CDDL-1.0"]
  for w in weakCopyleft:
    if norm.contains(w):
      return (lrMedium, "Weak copyleft: requires sharing modifications to this library")

  # Strong copyleft / proprietary
  const strongCopyleft = ["AGPL-3.0", "GPL-3.0", "GPL-2.0", "SSPL-1.0", "BSL-1.1", "PROPRIETARY", "UNLICENSED"]
  for s in strongCopyleft:
    if norm.contains(s):
      if s == "PROPRIETARY" or s == "UNLICENSED":
        return (lrHigh, "Non-free or unlicensed dependency; verify commercial rights")
      return (lrHigh, "Strong copyleft (" & s & "): may require disclosing derivative source code")

  return (lrUnknown, "Unrecognized SPDX expression: " & lic)

proc auditLicenses*(nodes: seq[PackageNode]): seq[LicenseFinding] =
  result = @[]
  for n in nodes:
    if n.isRoot:
      continue
    let (risk, reason) = classifyLicense(n.license)
    if risk in {lrMedium, lrHigh, lrUnknown}:
      result.add(LicenseFinding(
        packageId: n.id,
        packageName: n.name & "@" & n.version,
        license: n.license,
        risk: risk,
        reason: reason
      ))
