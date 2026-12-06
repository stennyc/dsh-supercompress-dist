#!/usr/bin/env bash
# publish-0.2.62-channel.sh — publish 0.2.62 to the dist channel (the releases
# branch of stennyc/dsh-supercompress-dist + the releases-pub mirror):
# 8 tarballs (full x4 + rc1host x4, all platforms). THE MOTIVE (owner
# 2026-12-06 "2"): the channel's newest row is 0.2.55 — the post-rollback
# reinstall pulled 0.2.55 (the BROKEN sc-panel-first version: schemastery-z
# projection + no dsh.client.inject owner packages) over the locally installed
# 0.2.62, killing both header entries. Publishing 0.2.62 makes the channel
# carry the fixed build so future re-installs land 0.2.62, not 0.2.55.
#
# Build method (0.2.62 is SHELL-ONLY — the Go daemon + the 4 scd binaries are
# UNCHANGED since 0.2.49): each platform tarball = the 0.2.55 base for that
# platform (dist-only files + that platform's bin/scd) with the 0.2.62 shell
# overlaid (the built .staging/dsh-supercompress-0.2.62-full: the closed-build
# minified bundle.js with the dist-only schemastery probe + the 0.2.62
# client/locale/docs). rc1host pieces additionally carry the aligned
# (non-empty) cordis.patch.yml + the rc.1 engines gate (copied from the
# 0.2.55-rc1host base — the aligned config is variant-specific, not
# version-specific).
set -euo pipefail
DIST=/root/workspace/dsh-supercompress-dist
STG=$DIST/.staging
SRC=$STG/dsh-supercompress-0.2.62-full      # the built 0.2.62 full staging (linux-x64 shell)
B55=/tmp/sc55-0.2.62                                  # the extracted 0.2.55 bases (git: releases branch, fetched below)
# the 0.2.55 bases (re-fetch: /tmp is wiped between turns)
rm -rf "$B55"; mkdir -p "$B55"
for V in full rc1host; do
  for P in linux-x64 linux-arm64 darwin-x64 darwin-arm64; do
    git show origin/releases:"dsh-supercompress-0.2.55-$V-$P.tar.gz" > "$B55/base-$V-$P.tar.gz"
  done
done
echo "fetched the 8 0.2.55 bases into $B55"
OUT=$STG/channel-0.2.62
[ -d "$SRC" ] || { echo "MISSING the built 0.2.62 staging $SRC (run build-0.2.62.sh first)"; exit 1; }
rm -rf "$OUT"; mkdir -p "$OUT"
cd "$OUT"
: > SHA256SUMS.new

sha() { command -v sha256sum >/dev/null && sha256sum "$1" | cut -d' ' -f1 || shasum -a 256 "$1" | cut -d' ' -f1; }

for VARIANT in full rc1host; do
  for PLAT in linux-x64 linux-arm64 darwin-x64 darwin-arm64; do
    T=dsh-supercompress-0.2.62-$VARIANT-$PLAT
    echo "=== $T ==="
    W=$T.build
    rm -rf "$W"; mkdir -p "$W"
    # 1. the 0.2.55 base for this variant+platform (dist-only files + that
    #    platform's scd binary + the variant's cordis.patch.yml)
    tar xzf "$B55/base-$VARIANT-$PLAT.tar.gz" -C "$W"
    B="$W/dsh-supercompress-0.2.55"
    SCDB="$B/bin/scd"; cp "$SCDB" "$W/scd-kept"
    # 2. the 0.2.62 shell overlay (everything except the platform scd binary)
    rm -rf "$B"; [ -d "$W/dsh-supercompress-0.2.62" ] && rm -rf "$W/dsh-supercompress-0.2.62"
    cp -r "$SRC" "$W/dsh-supercompress-0.2.62"
    S="$W/dsh-supercompress-0.2.62"
    cp "$W/scd-kept" "$S/bin/scd"; chmod 755 "$S/bin/scd"; rm -f "$W/scd-kept"
    # 3. variant-specific dist-only files (the 0.2.55 base owns them)
    if [ "$VARIANT" = "rc1host" ]; then
      # the aligned (non-empty) config — re-extract just that one variant file
      # from the 0.2.55-rc1host base and carry it into the 0.2.62 piece
      tar xzf "$B55/base-$VARIANT-$PLAT.tar.gz" -C "$W" \
        "dsh-supercompress-0.2.55/cordis.patch.yml"
      cp "$W/dsh-supercompress-0.2.55/cordis.patch.yml" "$S/cordis.patch.yml"
      grep -q "enableCompactLedger\|config" "$S/cordis.patch.yml" \
        || { echo "the rc1host aligned cordis.patch.yml looks empty for $T"; exit 1; }
    fi
    # 4. package.json: the version is already 0.2.62 on the staging copy; the
    #    rc1host piece gets the rc.1 engines gate (the FULL gate is rc.5+)
    if [ "$VARIANT" = "rc1host" ]; then
      python3 - "$S/package.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p))
d["engines"] = {"dsh": ">=0.2.2-rc.1"}
json.dump(d, open(p, "w"), indent=2); open(p, "a").write("\n")
print("rc1host package.json: engines.dsh >=0.2.2-rc.1")
PY
      python3 - "$S/release.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p))
d["variant"] = "rc1host"; d["engines_dsh"] = ">=0.2.2-rc.1"
json.dump(d, open(p, "w"), indent=2); open(p, "a").write("\n")
print("rc1host release.json: variant=rc1host, engines_dsh >=0.2.2-rc.1")
PY
    fi
    rm -rf "$W/dsh-supercompress-0.2.55"
    # 5. verify the piece (the closed build + the 0.2.62 faces + the platform
    #    binary is really this platform's — a cross-copy would break the host)
    grep -q "closed build" "$S/bundle.js" || { echo "LEAK-MISS: closed-build banner missing in $T"; exit 1; }
    grep -q "supercompress.sc" "$S/bundle.js" || { echo "LEAK-MISS: sc projection missing in $T"; exit 1; }
    grep -q "supercompress.ledger" "$S/bundle.js" || { echo "LEAK-MISS: ledger projection missing in $T"; exit 1; }
    grep -q "sc-ledger" "$S/client/client.js" || { echo "LEAK-MISS: ledger entry missing in $T"; exit 1; }
    grep -q "dsh-client-ui-conversation" "$S/package.json" || { echo "LEAK-MISS: owner inject missing in $T"; exit 1; }
    node -e "const s=require('fs').readFileSync(process.argv[1],'utf8');process.exit(s.includes('\\\\u5DF2\\\\u64A4\\\\u56FE')?0:1)" "$S/engine.js" \
      || { echo "LEAK-MISS: the 0.2.62 image manifest (escaped form) is not in the engine face of $T"; exit 1; }
    [ "$(stat -c%s "$S/bin/scd" 2>/dev/null || stat -f%z "$S/bin/scd")" -gt 500000 ] \
      || { echo "the $T scd binary looks truncated"; exit 1; }
    # 6. package: the tarball's top-level dir is the VERSION name (the channel
    #    convention — the variant lives only in the tarball FILE name)
    tar czf "$T.tar.gz" -C "$W" "dsh-supercompress-0.2.62"
    echo "$(sha "$T.tar.gz")  $T.tar.gz" >> SHA256SUMS.new
    echo "built $T.tar.gz ($(du -h "$T.tar.gz" | cut -f1))"
  done
done

# ── the 9th piece: the dshgo phone variant (the channel's 8 are full/rc1host;
#    the phone install needs the dshgo variant) ─────────────────────────────────
cd "$DIST"
SC_VERSION=0.2.62 SC_BASE_TARBALL="$OUT/dsh-supercompress-0.2.62-rc1host-linux-arm64.tar.gz" \
  node /root/workspace/dsh-supercompress/scripts/build-dshgo.mjs
D="/root/workspace/dsh-supercompress/dshgo-out/dsh-supercompress-0.2.62-dshgo-linux-arm64.tar.gz"
[ -f "$D" ] || { echo "MISSING the dshgo tarball $D"; exit 1; }
cp "$D" "$OUT/"
echo "$(sha "$OUT/dsh-supercompress-0.2.62-dshgo-linux-arm64.tar.gz")  dsh-supercompress-0.2.62-dshgo-linux-arm64.tar.gz" >> SHA256SUMS.new

echo "=== the 9 new SHA256SUMS rows ==="; cat SHA256SUMS.new

# 6. commit to the releases branch (+ the releases-pub mirror) and push
cd "$DIST"
for f in "$OUT"/dsh-supercompress-0.2.62-*.tar.gz; do cp "$f" .; done
git checkout releases
cp "$OUT/SHA256SUMS.new" /tmp/sc60-sha-rows
# append (the channel's SHA256SUMS is append-only: the older rows stay)
cat /tmp/sc60-sha-rows >> SHA256SUMS
git add SHA256SUMS dsh-supercompress-0.2.62-*.tar.gz
git commit -m "publish 0.2.62: the ZOD INLINE (the 0.2.61 phone activation fix: the closed build bundles zod — the dshgo seat ESM chain never reaches the host node_modules; + the 9th dshgo phone piece; shell otherwise the 0.2.61 set: the evict-span image manifest + the panel line; pure shell, the scd binaries are the 0.2.49 set reused via the 0.2.55 bases)"
NEWC=$(git rev-parse HEAD)
git push origin releases
# the releases-pub mirror (cherry-pick the SAME publish commit — the branches
# were in sync at the 0.2.55 row, so the pick applies cleanly)
git checkout releases-pub
git cherry-pick "$NEWC"
git push origin releases-pub
git checkout main
echo "done: 0.2.62 is on the channel (releases + releases-pub)"
