#!/usr/bin/env bash
# publish-0.1.1-desktop-channel.sh — publish the split/desktop lane's
# windows-x64 artifact to the dist channel (the releases branch of
# stennyc/dsh-supercompress-dist).
#
# THE DESKTOP LANE (owner 2026-12-14「拉 dsh-supercompress 进行同样的
# 分支和改造」, the filemem-dsh desktop-lane model ported to this repo):
# the DSH Desktop application host (0.2.2-rc.3 generation) is a THIRD
# host generation beside the rc.1 phone and the rc.5+ pc streams. Its
# build is windows-x64 only, versioned 0.1.1-desktop (the SEMVER
# PRERELEASE marker: 0.1.1-desktop < 0.1.1 — a "pick highest release"
# install script keeps the bare releases for the other generations;
# this artifact is chosen BY NAME), gated by engines.dsh
# >=0.2.2-rc.3 in the package manifest.
#
# Build method (reproducible, all in the SOURCE repo's split/desktop
# branch — this script is the publish leg only):
#   cd <dsh-supercompress source @ split/desktop>
#   npm install                # esbuild + zod (the root devDeps)
#   node scripts/stage-desktop.mjs   # closed-build obfuscation + the
#                                    # cross-built bin/scd.exe (GOOS=windows
#                                    # GOARCH=amd64 CGO_ENABLED=0, the
#                                    # LockFileEx leg — the lock layer IS
#                                    # ported for windows; the 0.1.0-era
#                                    # "Windows not supported" note is stale)
#                                    # + the public manifest rewrite +
#                                    # the tarball + the SHA256SUMS fragment
#   (the out/ dir: dsh-supercompress-0.1.1-desktop-windows-x64.tar.gz +
#    SHA256SUMS-desktop-windows-x64)
#
# Publish: the artifact + the ledger line land on the RELEASES branch
# (the flat tarball naming convention:
# dsh-supercompress-<ver>-<variant>-<platform>.tar.gz; the cumulative
# SHA256SUMS ledger). The provenance: the source branch/commit of the
# build + the tarball sha256 (this file + the releases-branch commit
# message; release.json is the 0.1.0-era unix build's provenance and is
# not the desktop lane's record).
#
set -euo pipefail
DIST="${DIST:-$PWD/dsh-supercompress-dist}"   # a main-branch clone of the dist repo
TARBALL="${1:-<source>/out/dsh-supercompress-0.1.1-desktop-windows-x64.tar.gz}"
SHA_LINE="${2:-<source>/out/SHA256SUMS-desktop-windows-x64}"   # the staging fragment

[ -f "$TARBALL" ] || { echo "MISSING the desktop tarball $TARBALL (build it first: node scripts/stage-desktop.mjs)"; exit 1; }
[ -f "$SHA_LINE" ] || { echo "MISSING the SHA256SUMS fragment $SHA_LINE (stage-desktop.mjs writes it)"; exit 1; }

# THE BYTE-HYGIENE GATE (owner 2026-12-14「确保以后的分发版打包不再犯同样的
# 错误」: the BOM incident class — a BOM'd manifest in the dist channel is a
# boot-killer for every installer who extracts it). Extract the tarball and
# refuse to publish if any text file carries a BOM or a .json fails to parse.
# (node is the only dependency: the guard is a node one-liner, no jq.)
TMPX="$(mktemp -d)"
trap 'rm -rf "$TMPX"' EXIT
tar -xzf "$TARBALL" -C "$TMPX"
node -e '
  const fs = require("node:fs"), path = require("node:path");
  const bad = [];
  (function walk(d) {
    for (const f of fs.readdirSync(d)) {
      const p = path.join(d, f);
      if (fs.statSync(p).isDirectory()) { walk(p); continue; }
      if (!/\.(js|mjs|json|yml|yaml|md|svg)$/.test(f)) continue;
      const b = fs.readFileSync(p);
      if (b.length >= 3 && b[0] === 0xef && b[1] === 0xbb && b[2] === 0xbf) bad.push("BOM: " + p);
      else if (f.endsWith(".json")) { try { JSON.parse(b.toString("utf8")); } catch (e) { bad.push("JSON parse: " + p); } }
    }
  })("$TMPX");
  if (bad.length) { console.error("BYTE-HYGIENE GATE (dist) — refuse to publish:\n  " + bad.join("\n  ")); process.exit(1); }
  console.log("dist byte-hygiene gate: the tarball content is BOM-free + JSON parse-clean");
' "$TMPX" || exit 1

cd "$DIST"
git fetch origin releases --depth 1
git checkout -B desktop-pub FETCH_HEAD
cp "$TARBALL" "./dsh-supercompress-0.1.1-desktop-windows-x64.tar.gz"
grep "dsh-supercompress-0.1.1-desktop-windows-x64.tar.gz" SHA256SUMS >/dev/null 2>&1 \
  || cat "$SHA_LINE" >> SHA256SUMS
git add SHA256SUMS dsh-supercompress-0.1.1-desktop-windows-x64.tar.gz
git commit -m "releases: add the split/desktop lane artifact dsh-supercompress-0.1.1-desktop-windows-x64 (the DSH Desktop rc.3-generation host build; built from stennyc/dsh-supercompress split/desktop via scripts/stage-desktop.mjs; owner 2026-12-14)"
git push origin desktop-pub:releases
git checkout main
echo "published: dsh-supercompress-0.1.1-desktop-windows-x64 -> the dist channel (releases branch)"
