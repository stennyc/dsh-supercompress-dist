#!/usr/bin/env bash
# build-0.2.6-dshgo.sh — package the DSHGO variant (the dsh-go app-native
# phone format, 0.2.6-dshgo; see CHANGELOG.md's `0.2.6-dshgo` entry).
#
# The DSHGO variant = the RC1HOST variant (the rc.1 phone host generation,
# same shared 0.2.6 shell + the curated phone config) + the dsh-go native
# plugin format:
#   - package.json gains the `dshGo` manifest (panel "sc" 压缩状态, the
#     composer strip "status", the two static /compact capsules) + the
#     `./dshgo-native` subpath export;
#   - the standalone native-half module (dshgo-native.js + the pure
#     dshgo-view.js / dshgo-card.js) ships as its OWN cordis row;
#   - bundle.js gains the 3-line tool-card insertion (the sc_drill /
#     sc_digest `presentationMeta["dsh-go/view"]` cards; byte-diffed,
#     recorded in the package's release-dshgo.json);
#   - docs/P5_PHONE_AGENT_BRIEF.md (the per-phone P5 engine-takeover step).
#
# Platform: linux-arm64 ONLY (the phone PRoot proot — the dsh-go bridge is
# the phone's LOCAL engine, and the arm64 daemon binary is the PRoot
# build). darwin / SSH hosts have no bridge + no arm64 daemon: use the
# rc1host variant there instead (install.sh enforces the guard).
#
# The build itself lives in the DEV TREE (scripts/build-dshgo.mjs): it
# assembles the rc1host dist tarball + the dev tree's shell/dshgo-overlay
# + the anchor-asserted card patch, reproducibly. This script runs it,
# stages the tarball, and verifies.
set -euo pipefail
DIST=/root/workspace/dsh-supercompress-dist
DEV=/root/workspace/dsh-supercompress
BASE_TAR="$DIST/.staging/dsh-supercompress-0.2.6-rc1host-linux-arm64.tar.gz"
[ -f "$BASE_TAR" ] || { echo "missing the base rc1host tarball $BASE_TAR (run build-0.2.6.sh first)" >&2; exit 1; }

echo "=== 1. build the dshgo package (dev tree, reproducible) ==="
node "$DEV/scripts/build-dshgo.mjs"

OUT="$DEV/dshgo-out"
TAR="$OUT/dsh-supercompress-0.2.6-dshgo-linux-arm64.tar.gz"
STG="$DIST/.staging"

echo "=== 2. stage into the dist repo ==="
cp "$TAR" "$STG/"
SHA=$(sha256sum "$TAR" | cut -d' ' -f1)
grep -q "  dsh-supercompress-0.2.6-dshgo-linux-arm64.tar.gz$" "$STG/SHA256SUMS" 2>/dev/null \
  || echo "$SHA  dsh-supercompress-0.2.6-dshgo-linux-arm64.tar.gz" >> "$STG/SHA256SUMS.dshgo-new"
echo "staged $TAR (sha256 $SHA)"
echo "append the SHA256SUMS line when publishing the releases branch:"
cat "$STG/SHA256SUMS.dshgo-new" 2>/dev/null || true

echo "=== 3. verify the staged tarball ==="
PKG="$OUT/dsh-supercompress-0.2.6-dshgo"
# the unified top-level dir (the dist convention: install.sh extracts
# dsh-supercompress-$VER/ for every variant)
tar -tzf "$TAR" | awk '{sub(/^[^\/]*\//,""); print}' | grep -m1 '^dsh-supercompress-0.2.6/$' >/dev/null \
  && echo "tarball top-level dir: dsh-supercompress-0.2.6/ (unified)"
# the card patch is recorded + the manifest parses
[ -f "$PKG/release-dshgo.json" ] && node -e "JSON.parse(require('fs').readFileSync('$PKG/release-dshgo.json','utf8')); console.log('release-dshgo.json parses')"
node -e "JSON.parse(require('fs').readFileSync('$PKG/package.json','utf8')); console.log('package.json parses (the dshGo manifest)')"
# the patched bundle.js parses as ESM
cp "$PKG/bundle.js" "$PKG/.bundle-check.mjs" && node --check "$PKG/.bundle-check.mjs" && rm "$PKG/.bundle-check.mjs" && echo "patched bundle.js: ESM parse ok"
# the plugin-kit checker, when the dsh-go repo is available
if [ -f /root/workspace/dsh-go/sdk/plugin-kit/bin/check.mjs ]; then
  ln -s "$DEV/shell/node_modules" "$PKG/node_modules" 2>/dev/null || true
  ( cd "$PKG" && node /root/workspace/dsh-go/sdk/plugin-kit/bin/check.mjs . --load ) || echo "note: check.mjs reported issues (non-fatal; see above)"
  rm -f "$PKG/node_modules"
fi
echo "=== dshgo variant built + staged: $(du -h "$TAR" | cut -f1) ==="
