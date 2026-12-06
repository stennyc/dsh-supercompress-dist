#!/usr/bin/env bash
# publish-0.2.66-channel.sh — publish 0.2.66 to the dist channel (the releases
# branch of stennyc/dsh-supercompress-dist + the releases-pub mirror):
# 8 tarballs (full x4 + rc1host x4, all platforms).
#
# THE POINT (owner 2026-12-06 「该会话无法继续，修插件侧，不动宿主」→
# 「提交+推+重建，我自己重启」): the FIRST channel release that ships a
# REBUILT scd binary. 0.2.55..0.2.63 reused the 0.2.49-era Go daemon
# (shell-only releases); 0.2.66 carries go/rescue.go (scdata.RescueHostSession
# + the scd 'rescue' command) — the data-level unlock for a host session
# dead-locked by a poisoned empty tool-call id row. Each platform tarball
# carries its freshly cross-compiled scd binary (CGO_ENABLED=0, pure Go),
# NOT the reused 0.2.49-era one. The shell carries the cumulative 0.2.66 set:
# the 0.2.63 image-slot gate (54b4dc2) + the image-slot retirement pass
# (f6d9e56) + THE AUTO-RESCUE SWEEP (6c5d1de, owner option B: the 0.2.64
# manual rescue made PERIODIC — a background scd-daemon ticker auto-rescues
# any IDLE+poisoned session so a stuck session self-heals without a manual
# trigger; the shell arms it per session/created via the autoRescue knobs).
# The scd binary now carries BOTH the 'rescue' + the 'sweep_config'/
# 'rescue_sweep' commands.
#
# Build method: each platform tarball = the 0.2.55 base for that
# platform (dist-only files + the variant's cordis.patch.yml) with the 0.2.66
# full shell overlaid (the built .staging/dsh-supercompress-0.2.66-full: the
# closed-build minified bundle.js + engine.js + client/locale/docs) and the
# NEW per-platform scd binary in bin/. rc1host pieces additionally carry the
# aligned (non-empty) cordis.patch.yml + the rc.1 engines gate.
set -euo pipefail
DIST=/root/workspace/dsh-supercompress-dist
STG=$DIST/.staging
SRC=$STG/dsh-supercompress-0.2.66-full      # the built 0.2.66 full staging (linux-x64 shell)
B55=/tmp/sc55                                # the extracted 0.2.55 bases (git: releases branch)
NEWSCDROOT=$STG/scd-0.2.66                  # the cross-compiled scd binaries (per platform)
OUT=$STG/channel-0.2.66
[ -d "$SRC" ] || { echo "MISSING the built 0.2.66 full staging $SRC (run build-0.2.66.sh first)"; exit 1; }
[ -d "$NEWSCDROOT" ] || { echo "MISSING the cross-compiled scd root $NEWSCDROOT"; exit 1; }
rm -rf "$OUT"; mkdir -p "$OUT"
cd "$OUT"
: > SHA256SUMS.new

sha() { command -v sha256sum >/dev/null && sha256sum "$1" | cut -d' ' -f1 || shasum -a 256 "$1" | cut -d' ' -f1; }

for VARIANT in full rc1host; do
  for PLAT in linux-x64 linux-arm64 darwin-x64 darwin-arm64; do
    T=dsh-supercompress-0.2.66-$VARIANT-$PLAT
    echo "=== $T ==="
    W=$T.build
    rm -rf "$W"; mkdir -p "$W"
    # 1. the 0.2.55 base for this variant+platform (dist-only files + the
    #    variant's cordis.patch.yml). We do NOT keep the base's scd — 0.2.66
    #    carries the freshly cross-compiled one (the rescue face).
    tar xzf "$B55/base-$VARIANT-$PLAT.tar.gz" -C "$W"
    B="$W/dsh-supercompress-0.2.55"
    # 2. the 0.2.66 shell overlay (everything except the platform scd binary)
    rm -rf "$B"
    cp -r "$SRC" "$W/dsh-supercompress-0.2.66"
    S="$W/dsh-supercompress-0.2.66"
    # 3. the NEW per-platform scd binary (the rescue face — the 0.2.66 point)
    cp "$NEWSCDROOT/$PLAT/scd" "$S/bin/scd"; chmod 755 "$S/bin/scd"
    # 4. variant-specific dist-only files (the 0.2.55 base owns them)
    if [ "$VARIANT" = "rc1host" ]; then
      tar xzf "$B55/base-$VARIANT-$PLAT.tar.gz" -C "$W" \
        "dsh-supercompress-0.2.55/cordis.patch.yml"
      cp "$W/dsh-supercompress-0.2.55/cordis.patch.yml" "$S/cordis.patch.yml"
      grep -q "enableCompactLedger\|config" "$S/cordis.patch.yml" \
        || { echo "the rc1host aligned cordis.patch.yml looks empty for $T"; exit 1; }
    fi
    # 5. package.json: version 0.2.66 (already on the staging copy); the
    #    rc1host piece gets the rc.1 engines gate (the FULL gate is rc.5+)
    if [ "$VARIANT" = "rc1host" ]; then
      python3 - "$S/package.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p))
d["version"] = "0.2.66"
d["engines"] = {"dsh": ">=0.2.2-rc.1"}
json.dump(d, open(p, "w"), indent=2); open(p, "a").write("\n")
print("rc1host package.json: 0.2.66, engines.dsh >=0.2.2-rc.1")
PY
      python3 - "$S/release.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p))
d["version"] = "0.2.66"; d["variant"] = "rc1host"; d["engines_dsh"] = ">=0.2.2-rc.1"
json.dump(d, open(p, "w"), indent=2); open(p, "a").write("\n")
print("rc1host release.json: 0.2.66, variant=rc1host, engines_dsh >=0.2.2-rc.1")
PY
    else
      # the FULL piece: confirm the version is stamped 0.2.66 (the staging
      # copy already is; belt-and-suspenders).
      python3 - "$S/package.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p))
d["version"] = "0.2.66"
json.dump(d, open(p, "w"), indent=2); open(p, "a").write("\n")
print("full package.json: 0.2.66")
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
    # NB: a plain `grep -a` WITHOUT -q and WITHOUT a pipe (a -q / a piped
    # -q under `set -o pipefail` SIGPIPEs on the first match and the whole
    # pipeline "fails" — the 0.2.64 publish foot-gun, re-shipped as 0.2.66).
    if ! grep -a "rescue" "$S/bin/scd" > /dev/null; then
      echo "the $T scd binary lacks the rescue face (old/reused binary?)"
      exit 1
    fi
    # the SWEEP face (0.2.66 point): the sweep_auto data-field name is in
    # the sweep build ONLY (the 0.2.65-era rescue-only binary lacks it —
    # the 0.2.66 first-publish foot-gun: it shipped the rescue-only binary
    # under the "sweep set" claim).
    if ! grep -a "sweep_auto" "$S/bin/scd" > /dev/null; then
      echo "the $T scd binary lacks the SWEEP face (the rescue-only 0.2.65-era binary?)"
      exit 1
    fi
    # the 0.2.66 scd (the stripped -trimpath -ldflags "-s -w" build) is
    # ~3.2MB (per platform); the OLD reused 0.2.49-era one was 2.9MB —
    # 3MB separates the two cleanly.
    [ "$(stat -c%s "$S/bin/scd" 2>/dev/null || stat -f%z "$S/bin/scd")" -gt 3000000 ] \
      || { echo "the $T scd binary looks truncated or is the OLD (2.9MB) one"; exit 1; }
    rm -rf "$W/dsh-supercompress-0.2.55"
    # 7. package: the tarball's top-level dir is the VERSION name (the channel
    #    convention — the variant lives only in the tarball FILE name)
    tar czf "$T.tar.gz" -C "$W" "dsh-supercompress-0.2.66"
    echo "$(sha "$T.tar.gz")  $T.tar.gz" >> SHA256SUMS.new
    echo "built $T.tar.gz ($(du -h "$T.tar.gz" | cut -f1))"
  done
done

# ── the 9th piece: the dshgo phone variant (the channel's 8 are full/rc1host;
#    the phone install needs the dshgo variant) ─────────────────────────────────
cd "$DIST"
SC_VERSION=0.2.66 SC_BASE_TARBALL="$OUT/dsh-supercompress-0.2.66-rc1host-linux-arm64.tar.gz" \
  node /root/workspace/dsh-supercompress/scripts/build-dshgo.mjs
D="/root/workspace/dsh-supercompress/dshgo-out/dsh-supercompress-0.2.66-dshgo-linux-arm64.tar.gz"
[ -f "$D" ] || { echo "MISSING the dshgo tarball $D"; exit 1; }
cp "$D" "$OUT/"
echo "$(sha "$OUT/dsh-supercompress-0.2.66-dshgo-linux-arm64.tar.gz")  dsh-supercompress-0.2.66-dshgo-linux-arm64.tar.gz" >> "$OUT/SHA256SUMS.new"

echo "=== the 9 new SHA256SUMS rows ==="; cat "$OUT/SHA256SUMS.new"

# 8. publish to the releases branch (the worktree leg: the local releases
#    branch is stale-by-construction on this phone — always build from
#    origin/releases; the releases-pub mirror branch was removed upstream,
#    no mirror leg). ALSO drop the two parallel 0.2.64 publish's STALE
#    8 rows (their 0.2.64 tarballs were same-named; the branch files were
#    superseded by the image-retirement 0.2.64 set — their 8 rows point at
#    SHAs that no longer match the on-branch files; their content lives on
#    in 0.2.66 as the cumulative merge).
cd "$DIST"
for f in "$OUT"/dsh-supercompress-0.2.66-*.tar.gz; do cp "$f" .; done
git fetch origin releases 2>/dev/null
W=$(mktemp -d /tmp/sc65p-XXXXXX)
git worktree add "$W" origin/releases >/dev/null
cp dsh-supercompress-0.2.66-*.tar.gz "$W/"
cp "$OUT/SHA256SUMS.new" "$W/SHA256SUMS.0.2.66-rows"
cd "$W"
python3 - <<'PY'
import hashlib, os
lines = open("SHA256SUMS").read().splitlines()
out = []
for l in lines:
    if l.count("  ") >= 1 and "  dsh-supercompress-" in l:
        h, name = l.split("  ", 1)
        # drop ANY stale row (its file was superseded by a re-publish under
        # the same name — the 0.2.64/0.2.66 same-name re-publish foot-gun):
        # a row whose on-branch file no longer matches its SHA is removed;
        # the fresh rows are appended after.
        if os.path.exists(name) and hashlib.sha256(open(name, "rb").read()).hexdigest() != h:
            print("dropping stale row:", name)
            continue
    out.append(l)
open("SHA256SUMS.clean", "w").write("\n".join(out) + "\n")
PY
cat SHA256SUMS.clean SHA256SUMS.0.2.66-rows > SHA256SUMS.final
mv SHA256SUMS.final SHA256SUMS
rm -f SHA256SUMS.clean SHA256SUMS.0.2.66-rows
git add -A SHA256SUMS dsh-supercompress-0.2.66-*.tar.gz
git commit -m "publish 0.2.66: the CUMULATIVE MERGE of the two parallel 0.2.64 lines (owner 2026-12-06): the image-slot retirement pass (「还有 pre40clean 打扫呢，也应该进行清图吧」: the 40% cleanup retires the oldest evictable-range image slots IN PLACE, the gate retires fine-grained first) + the rescue face (94427bf: the scd binary rebuilt with go/rescue.go — the data-level unlock for a poisoned-session deadlock) + THE AUTO-RESCUE SWEEP (6c5d1de, owner option B: the 0.2.64 manual rescue made PERIODIC — a background scd-daemon ticker auto-rescues any IDLE+poisoned session so a stuck session self-heals without a manual trigger; the shell arms it per session/created via the autoRescue knobs; the scd now carries BOTH the 'rescue' + the 'sweep_config'/'rescue_sweep' commands). Each platform carries its freshly cross-compiled scd (CGO_ENABLED=0, the first rebuild since 0.2.49); the stale 0.2.64 rows are dropped (their files were superseded by the same-named image-retirement 0.2.64 set); the 9th dshgo phone piece; shell otherwise the cumulative 0.2.66 set"
git push origin HEAD:releases
echo "done: 0.2.66 is on the channel (releases; the releases-pub mirror branch was removed upstream — no mirror leg)"
cd "$DIST"; git worktree remove "$W" --force 2>/dev/null; rm -rf "$W"
