#!/usr/bin/env bash
# publish-0.2.64-channel.sh — publish 0.2.64 to the dist channel (the releases
# branch of stennyc/dsh-supercompress-dist + the releases-pub mirror):
# 8 tarballs (full x4 + rc1host x4, all platforms).
#
# THE POINT (owner 2026-12-06 「该会话无法继续，修插件侧，不动宿主」→
# 「提交+推+重建，我自己重启」): the FIRST channel release that ships a
# REBUILT scd binary. 0.2.55..0.2.63 reused the 0.2.49-era Go daemon
# (shell-only releases); 0.2.64 carries go/rescue.go (scdata.RescueHostSession
# + the scd 'rescue' command) — the data-level unlock for a host session
# dead-locked by a poisoned empty tool-call id row. Each platform tarball
# carries its freshly cross-compiled scd binary (CGO_ENABLED=0, pure Go),
# NOT the reused 0.2.49-era one. The shell also carries the 0.2.63
# image-slot gate (54b4dc2).
#
# Build method: each platform tarball = the 0.2.55 base for that
# platform (dist-only files + the variant's cordis.patch.yml) with the 0.2.64
# full shell overlaid (the built .staging/dsh-supercompress-0.2.64-full: the
# closed-build minified bundle.js + engine.js + client/locale/docs) and the
# NEW per-platform scd binary in bin/. rc1host pieces additionally carry the
# aligned (non-empty) cordis.patch.yml + the rc.1 engines gate.
set -euo pipefail
DIST=/root/workspace/dsh-supercompress-dist
STG=$DIST/.staging
SRC=$STG/dsh-supercompress-0.2.64-full      # the built 0.2.64 full staging (linux-x64 shell)
B55=/tmp/sc55                                # the extracted 0.2.55 bases (git: releases branch)
NEWSCDROOT=$STG/scd-0.2.64                  # the cross-compiled scd binaries (per platform)
OUT=$STG/channel-0.2.64
[ -d "$SRC" ] || { echo "MISSING the built 0.2.64 full staging $SRC (run build-0.2.64.sh first)"; exit 1; }
[ -d "$NEWSCDROOT" ] || { echo "MISSING the cross-compiled scd root $NEWSCDROOT"; exit 1; }
rm -rf "$OUT"; mkdir -p "$OUT"
cd "$OUT"
: > SHA256SUMS.new

sha() { command -v sha256sum >/dev/null && sha256sum "$1" | cut -d' ' -f1 || shasum -a 256 "$1" | cut -d' ' -f1; }

for VARIANT in full rc1host; do
  for PLAT in linux-x64 linux-arm64 darwin-x64 darwin-arm64; do
    T=dsh-supercompress-0.2.64-$VARIANT-$PLAT
    echo "=== $T ==="
    W=$T.build
    rm -rf "$W"; mkdir -p "$W"
    # 1. the 0.2.55 base for this variant+platform (dist-only files + the
    #    variant's cordis.patch.yml). We do NOT keep the base's scd — 0.2.64
    #    carries the freshly cross-compiled one (the rescue face).
    tar xzf "$B55/base-$VARIANT-$PLAT.tar.gz" -C "$W"
    B="$W/dsh-supercompress-0.2.55"
    # 2. the 0.2.64 shell overlay (everything except the platform scd binary)
    rm -rf "$B"
    cp -r "$SRC" "$W/dsh-supercompress-0.2.64"
    S="$W/dsh-supercompress-0.2.64"
    # 3. the NEW per-platform scd binary (the rescue face — the 0.2.64 point)
    cp "$NEWSCDROOT/$PLAT/scd" "$S/bin/scd"; chmod 755 "$S/bin/scd"
    # 4. variant-specific dist-only files (the 0.2.55 base owns them)
    if [ "$VARIANT" = "rc1host" ]; then
      tar xzf "$B55/base-$VARIANT-$PLAT.tar.gz" -C "$W" \
        "dsh-supercompress-0.2.55/cordis.patch.yml"
      cp "$W/dsh-supercompress-0.2.55/cordis.patch.yml" "$S/cordis.patch.yml"
      grep -q "enableCompactLedger\|config" "$S/cordis.patch.yml" \
        || { echo "the rc1host aligned cordis.patch.yml looks empty for $T"; exit 1; }
    fi
    # 5. package.json: version 0.2.64 (already on the staging copy); the
    #    rc1host piece gets the rc.1 engines gate (the FULL gate is rc.5+)
    if [ "$VARIANT" = "rc1host" ]; then
      python3 - "$S/package.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p))
d["version"] = "0.2.64"
d["engines"] = {"dsh": ">=0.2.2-rc.1"}
json.dump(d, open(p, "w"), indent=2); open(p, "a").write("\n")
print("rc1host package.json: 0.2.64, engines.dsh >=0.2.2-rc.1")
PY
      python3 - "$S/release.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p))
d["version"] = "0.2.64"; d["variant"] = "rc1host"; d["engines_dsh"] = ">=0.2.2-rc.1"
json.dump(d, open(p, "w"), indent=2); open(p, "a").write("\n")
print("rc1host release.json: 0.2.64, variant=rc1host, engines_dsh >=0.2.2-rc.1")
PY
    else
      # the FULL piece: confirm the version is stamped 0.2.64 (the staging
      # copy already is; belt-and-suspenders).
      python3 - "$S/package.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p))
d["version"] = "0.2.64"
json.dump(d, open(p, "w"), indent=2); open(p, "a").write("\n")
print("full package.json: 0.2.64")
PY
    fi
    # 6. verify the piece (the closed build + the carried faces + the NEW
    #    rescue-bearing scd binary is really this platform's)
    grep -q "closed build" "$S/bundle.js" || { echo "LEAK-MISS: closed-build banner missing in $T"; exit 1; }
    grep -q "supercompress.sc" "$S/bundle.js" || { echo "LEAK-MISS: sc projection missing in $T"; exit 1; }
    grep -q "supercompress.ledger" "$S/bundle.js" || { echo "LEAK-MISS: ledger projection missing in $T"; exit 1; }
    grep -q "sc-ledger" "$S/client/client.js" || { echo "LEAK-MISS: ledger entry missing in $T"; exit 1; }
    grep -q "dsh-client-ui-conversation" "$S/package.json" || { echo "LEAK-MISS: owner inject missing in $T"; exit 1; }
    grep -q "c-band-image-gate" "$S/engine.js" "$S/bundle.js" 2>/dev/null \
      || { echo "LEAK-MISS: the 0.2.63 image-slot gate is not in the shipped JS of $T"; exit 1; }
    # the NEW scd binary: it must carry the rescue face (the 0.2.49-era one
    # would NOT have it — a cross-copy of the old binary is the real risk).
    # NB: grep WITHOUT -q (a -q under set -o pipefail SIGPIPEs `strings` on
    # the first match and the pipeline "fails" — the 0.2.64 publish foot-gun).
    if ! strings "$S/bin/scd" 2>/dev/null | grep "rescue" >/dev/null; then
      echo "the $T scd binary lacks the rescue face (old/reused binary?)"
      exit 1
    fi
    # the NEW rescue-bearing scd is ~4.5-4.7MB (per platform); the OLD reused
    # 0.2.49-era one was 2.9MB — 4MB separates the two cleanly.
    [ "$(stat -c%s "$S/bin/scd" 2>/dev/null || stat -f%z "$S/bin/scd")" -gt 4000000 ] \
      || { echo "the $T scd binary looks truncated or is the OLD (2.9MB) one"; exit 1; }
    rm -rf "$W/dsh-supercompress-0.2.55"
    # 7. package: the tarball's top-level dir is the VERSION name (the channel
    #    convention — the variant lives only in the tarball FILE name)
    tar czf "$T.tar.gz" -C "$W" "dsh-supercompress-0.2.64"
    echo "$(sha "$T.tar.gz")  $T.tar.gz" >> SHA256SUMS.new
    echo "built $T.tar.gz ($(du -h "$T.tar.gz" | cut -f1))"
  done
done

echo "=== the 8 new SHA256SUMS rows ==="; cat SHA256SUMS.new

# 8. commit to the releases branch (+ the releases-pub mirror) and push
cd "$DIST"
for f in "$OUT"/dsh-supercompress-0.2.64-*.tar.gz; do cp "$f" .; done
git checkout releases
cp "$OUT/SHA256SUMS.new" /tmp/sc64-sha-rows
# append (the channel's SHA256SUMS is append-only: the older rows stay)
cat /tmp/sc64-sha-rows >> SHA256SUMS
git add SHA256SUMS dsh-supercompress-0.2.64-*.tar.gz
git commit -m "publish 0.2.64: the poisoned-session rescue face (owner 2026-12-06 该会话无法继续 修插件侧不动宿主) — the FIRST release shipping a REBUILT scd binary (go/rescue.go + the scd 'rescue' command: truncate a host session dead-locked by a poisoned empty tool-call id row to its last completed step/end|turn/end, so the host's native reopen synthesizes only legal closers; backup + atomic + verify + roll-back + dry-run; ZERO host-code changes). The shell also carries the 0.2.63 image-slot gate (54b4dc2). Each platform carries its freshly cross-compiled scd binary (CGO_ENABLED=0), NOT the reused 0.2.49-era one."
NEWC=$(git rev-parse HEAD)
git push origin releases
# the releases-pub mirror (cherry-pick the SAME publish commit)
git checkout releases-pub
git cherry-pick "$NEWC"
git push origin releases-pub
git checkout main
echo "done: 0.2.64 is on the channel (releases + releases-pub)"
