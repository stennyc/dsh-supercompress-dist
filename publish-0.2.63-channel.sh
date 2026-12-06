#!/usr/bin/env bash
# publish-0.2.63-channel.sh — publish 0.2.63 to the dist channel (the releases
# branch of stennyc/dsh-supercompress-dist + the releases-pub mirror):
# 8 tarballs (full x4 + rc1host x4, all platforms). THE MOTIVE (owner
# 2026-12-06 "2"): the channel's newest row is 0.2.55 — the post-rollback
# reinstall pulled 0.2.55 (the BROKEN sc-panel-first version: schemastery-z
# projection + no dsh.client.inject owner packages) over the locally installed
# 0.2.63, killing both header entries. Publishing 0.2.63 makes the channel
# carry the fixed build so future re-installs land 0.2.63, not 0.2.55.
#
# Build method (0.2.63 is SHELL-ONLY — the Go daemon + the 4 scd binaries are
# UNCHANGED since 0.2.49): each platform tarball = the 0.2.55 base for that
# platform (dist-only files + that platform's bin/scd) with the 0.2.63 shell
# overlaid (the built .staging/dsh-supercompress-0.2.63-full: the closed-build
# minified bundle.js with the dist-only schemastery probe + the 0.2.63
# client/locale/docs). rc1host pieces additionally carry the aligned
# (non-empty) cordis.patch.yml + the rc.1 engines gate (copied from the
# 0.2.55-rc1host base — the aligned config is variant-specific, not
# version-specific).
set -euo pipefail
DIST=/root/workspace/dsh-supercompress-dist
STG=$DIST/.staging
SRC=$STG/dsh-supercompress-0.2.63-full      # the built 0.2.63 full staging (linux-x64 shell)
B55=/tmp/sc55-0.2.63                                  # the extracted 0.2.55 bases (git: releases branch, fetched below)
# the 0.2.55 bases (re-fetch: /tmp is wiped between turns)
rm -rf "$B55"; mkdir -p "$B55"
for V in full rc1host; do
  for P in linux-x64 linux-arm64 darwin-x64 darwin-arm64; do
    git show origin/releases:"dsh-supercompress-0.2.55-$V-$P.tar.gz" > "$B55/base-$V-$P.tar.gz"
  done
done
echo "fetched the 8 0.2.55 bases into $B55"
OUT=$STG/channel-0.2.63
[ -d "$SRC" ] || { echo "MISSING the built 0.2.63 staging $SRC (run build-0.2.63.sh first)"; exit 1; }
rm -rf "$OUT"; mkdir -p "$OUT"
cd "$OUT"
: > SHA256SUMS.new

sha() { command -v sha256sum >/dev/null && sha256sum "$1" | cut -d' ' -f1 || shasum -a 256 "$1" | cut -d' ' -f1; }

for VARIANT in full rc1host; do
  for PLAT in linux-x64 linux-arm64 darwin-x64 darwin-arm64; do
    T=dsh-supercompress-0.2.63-$VARIANT-$PLAT
    echo "=== $T ==="
    W=$T.build
    rm -rf "$W"; mkdir -p "$W"
    # 1. the 0.2.55 base for this variant+platform (dist-only files + that
    #    platform's scd binary + the variant's cordis.patch.yml)
    tar xzf "$B55/base-$VARIANT-$PLAT.tar.gz" -C "$W"
    B="$W/dsh-supercompress-0.2.55"
    SCDB="$B/bin/scd"; cp "$SCDB" "$W/scd-kept"
    # 2. the 0.2.63 shell overlay (everything except the platform scd binary)
    rm -rf "$B"; [ -d "$W/dsh-supercompress-0.2.63" ] && rm -rf "$W/dsh-supercompress-0.2.63"
    cp -r "$SRC" "$W/dsh-supercompress-0.2.63"
    S="$W/dsh-supercompress-0.2.63"
    cp "$W/scd-kept" "$S/bin/scd"; chmod 755 "$S/bin/scd"; rm -f "$W/scd-kept"
    # 3. variant-specific dist-only files (the 0.2.55 base owns them)
    if [ "$VARIANT" = "rc1host" ]; then
      # the aligned (non-empty) config — re-extract just that one variant file
      # from the 0.2.55-rc1host base and carry it into the 0.2.63 piece
      tar xzf "$B55/base-$VARIANT-$PLAT.tar.gz" -C "$W" \
        "dsh-supercompress-0.2.55/cordis.patch.yml"
      cp "$W/dsh-supercompress-0.2.55/cordis.patch.yml" "$S/cordis.patch.yml"
      grep -q "enableCompactLedger\|config" "$S/cordis.patch.yml" \
        || { echo "the rc1host aligned cordis.patch.yml looks empty for $T"; exit 1; }
    fi
    # 4. package.json: the version is already 0.2.63 on the staging copy; the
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
    # 5. verify the piece (the closed build + the 0.2.63 faces + the platform
    #    binary is really this platform's — a cross-copy would break the host)
    grep -q "closed build" "$S/bundle.js" || { echo "LEAK-MISS: closed-build banner missing in $T"; exit 1; }
    grep -q "supercompress.sc" "$S/bundle.js" || { echo "LEAK-MISS: sc projection missing in $T"; exit 1; }
    grep -q "supercompress.ledger" "$S/bundle.js" || { echo "LEAK-MISS: ledger projection missing in $T"; exit 1; }
    grep -q "sc-ledger" "$S/client/client.js" || { echo "LEAK-MISS: ledger entry missing in $T"; exit 1; }
    grep -q "dsh-client-ui-conversation" "$S/package.json" || { echo "LEAK-MISS: owner inject missing in $T"; exit 1; }
    node -e "const s=require('fs').readFileSync(process.argv[1],'utf8');process.exit(s.includes('\\\\u5DF2\\\\u64A4\\\\u56FE')?0:1)" "$S/engine.js" \
      || { echo "LEAK-MISS: the 0.2.63 image manifest (escaped form) is not in the engine face of $T"; exit 1; }
    [ "$(stat -c%s "$S/bin/scd" 2>/dev/null || stat -f%z "$S/bin/scd")" -gt 500000 ] \
      || { echo "the $T scd binary looks truncated"; exit 1; }
    # 6. package: the tarball's top-level dir is the VERSION name (the channel
    #    convention — the variant lives only in the tarball FILE name)
    tar czf "$T.tar.gz" -C "$W" "dsh-supercompress-0.2.63"
    echo "$(sha "$T.tar.gz")  $T.tar.gz" >> SHA256SUMS.new
    echo "built $T.tar.gz ($(du -h "$T.tar.gz" | cut -f1))"
  done
done

# ── the 9th piece: the dshgo phone variant (the channel's 8 are full/rc1host;
#    the phone install needs the dshgo variant) ─────────────────────────────────
cd "$DIST"
SC_VERSION=0.2.63 SC_BASE_TARBALL="$OUT/dsh-supercompress-0.2.63-rc1host-linux-arm64.tar.gz" \
  node /root/workspace/dsh-supercompress/scripts/build-dshgo.mjs
D="/root/workspace/dsh-supercompress/dshgo-out/dsh-supercompress-0.2.63-dshgo-linux-arm64.tar.gz"
[ -f "$D" ] || { echo "MISSING the dshgo tarball $D"; exit 1; }
cp "$D" "$OUT/"
echo "$(sha "$OUT/dsh-supercompress-0.2.63-dshgo-linux-arm64.tar.gz")  dsh-supercompress-0.2.63-dshgo-linux-arm64.tar.gz" >> "$OUT/SHA256SUMS.new"

echo "=== the 9 new SHA256SUMS rows ==="; cat "$OUT/SHA256SUMS.new"

# 6. publish to the releases branch (the worktree leg: the local releases
#    branch is stale-by-construction on this phone — always build from
#    origin/releases; the releases-pub mirror branch was removed upstream,
#    no mirror leg)
cd "$DIST"
for f in "$OUT"/dsh-supercompress-0.2.63-*.tar.gz; do cp "$f" .; done
git fetch origin releases 2>/dev/null
W=$(mktemp -d /tmp/sc63p-XXXXXX)
git worktree add "$W" origin/releases >/dev/null
cp dsh-supercompress-0.2.63-*.tar.gz "$W/"
cp "$OUT/SHA256SUMS.new" "$W/SHA256SUMS.0.2.63-rows"
cd "$W"
cat SHA256SUMS.0.2.63-rows >> SHA256SUMS
rm -f SHA256SUMS.0.2.63-rows
git add SHA256SUMS dsh-supercompress-0.2.63-*.tar.gz
git commit -m "publish 0.2.63: the IMAGE-SLOT GATE (owner 2026-12-06 「清理上下文中的图片」: the proactive image-slot withdrawal — the 50% band fires on the live image count; + the panel outside-close; shell otherwise the cumulative 0.2.63 set; pure shell, the scd binaries are the 0.2.49 set reused via the 0.2.55 bases; the 9th dshgo phone piece)"
git push origin HEAD:releases
echo "done: 0.2.63 is on the channel (releases; the releases-pub mirror branch was removed upstream — no mirror leg)"
cd "$DIST"; git worktree remove "$W" --force 2>/dev/null; rm -rf "$W"
