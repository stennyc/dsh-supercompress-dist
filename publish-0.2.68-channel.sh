#!/usr/bin/env bash
# publish-0.2.68-channel.sh — publish 0.2.68 to the dist channel (the releases
# branch of stennyc/dsh-supercompress-dist): 8 tarballs (full x4 + rc1host
# x4) — THE PC/CLASSIC-PHONE STREAM.
#
# THE POINT (owner 2026-12-13「发」): the channel release that ships THE
# RECALL A/B/C + THE CROSS-PLATFORM LOCK + THE SLIMMING (dev tree d8802cb,
# the common-form tree after the 2026-12-12 strict split):
#   - the pull-model recall is made robust: A = the sc_drill tool description
#     gains the 触发信号 back-reference rule; B = the miss self-heal menu over
#     the drillIndex candidates; C = the deterministic tail-fallback nudge
#     (the recallNudge config + pass — a strong back-reference + a drillable
#     row appends ONE line via agent.inject, pure-append prefix-safe,
#     fail-open, once per turn). The prefix-cache red lines 1/2/7 hold.
#   - the Go data plane now builds on every platform (the tri-leg exclusive
#     lock: unix Flock / windows LockFileEx / the no-lock fallback; the
#     FindProcess crashcheck kill; the fail-open no-lock RMW is unchanged).
#   - the egress/compaction dead face + the dead Go symbols + the
#     zero-reference orphan files are gone (the shell closure is 19 modules
#     — compaction.js deleted).
#   - the scd WRITE face STAYS DISABLED (the 0.2.67 owner ruling): report-
#     only; the discriminator is the 'rescue write face disabled' marker.
# NO 9TH DSHGO PHONE PIECE: the dshgo APP-native phone stream is built from
# the dshgo branch of the 2026-12-12 strict split (its own release numbers).
#
# Build method: each platform tarball = the 0.2.55 base for that platform
# (dist-only files + the variant's cordis.patch.yml) with the 0.2.68 full
# shell overlaid (the built .staging/dsh-supercompress-0.2.68-full) and the
# NEW per-platform 0.2.68 scd binary in bin/. rc1host pieces additionally
# carry the aligned (non-empty) cordis.patch.yml + the rc.1 engines gate.
set -euo pipefail
DIST=/root/workspace/dsh-supercompress-dist
STG=$DIST/.staging
SRC=$STG/dsh-supercompress-0.2.68-full      # the built 0.2.68 full staging (linux-x64 shell)
B55=/tmp/sc55                                # the extracted 0.2.55 bases
NEWSCDROOT=$STG/scd-0.2.68                   # the cross-compiled 0.2.68 scd (per platform)
OUT=$STG/channel-0.2.68
[ -d "$SRC" ] || { echo "MISSING the built 0.2.68 full staging $SRC (run build-0.2.68.sh first)"; exit 1; }
[ -d "$NEWSCDROOT" ] || { echo "MISSING the cross-compiled scd root $NEWSCDROOT"; exit 1; }
[ -d "$B55" ] || { echo "MISSING the 0.2.55 bases $B55 (re-extract from the 0.2.55 tarballs)"; exit 1; }
rm -rf "$OUT"; mkdir -p "$OUT"
cd "$OUT"
: > SHA256SUMS.new

sha() { command -v sha256sum >/dev/null && sha256sum "$1" | cut -d' ' -f1 || shasum -a 256 "$1" | cut -d' ' -f1; }

for VARIANT in full rc1host; do
  for PLAT in linux-x64 linux-arm64 darwin-x64 darwin-arm64; do
    T=dsh-supercompress-0.2.68-$VARIANT-$PLAT
    echo "=== $T ==="
    W=$T.build
    rm -rf "$W"; mkdir -p "$W"
    # 1. the 0.2.55 base for this variant+platform (dist-only files + the
    #    variant's cordis.patch.yml). We do NOT keep the base's scd — 0.2.68
    #    carries the freshly cross-compiled one.
    tar xzf "$B55/base-$VARIANT-$PLAT.tar.gz" -C "$W"
    B="$W/dsh-supercompress-0.2.55"
    # 2. the 0.2.68 shell overlay (everything except the platform scd binary)
    rm -rf "$B"
    cp -r "$SRC" "$W/dsh-supercompress-0.2.68"
    S="$W/dsh-supercompress-0.2.68"
    # 3. the NEW per-platform 0.2.68 scd binary
    cp "$NEWSCDROOT/$PLAT/scd" "$S/bin/scd"; chmod 755 "$S/bin/scd"
    # 4. variant-specific dist-only files (the 0.2.55 base owns them)
    if [ "$VARIANT" = "rc1host" ]; then
      tar xzf "$B55/base-$VARIANT-$PLAT.tar.gz" -C "$W" \
        "dsh-supercompress-0.2.55/cordis.patch.yml"
      cp "$W/dsh-supercompress-0.2.55/cordis.patch.yml" "$S/cordis.patch.yml"
      grep -q "enableCompactLedger\|config" "$S/cordis.patch.yml" \
        || { echo "the rc1host aligned cordis.patch.yml looks empty for $T"; exit 1; }
    fi
    # 5. package.json: version 0.2.68; the rc1host piece gets the rc.1 gate
    if [ "$VARIANT" = "rc1host" ]; then
      python3 - "$S/package.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p))
d["version"] = "0.2.68"
d["engines"] = {"dsh": ">=0.2.2-rc.1"}
json.dump(d, open(p, "w"), indent=2); open(p, "a").write("\n")
print("rc1host package.json: 0.2.68, engines.dsh >=0.2.2-rc.1")
PY
      python3 - "$S/release.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p))
d["version"] = "0.2.68"; d["variant"] = "rc1host"; d["engines_dsh"] = ">=0.2.2-rc.1"
json.dump(d, open(p, "w"), indent=2); open(p, "a").write("\n")
print("rc1host release.json: 0.2.68, variant=rc1host, engines_dsh >=0.2.2-rc.1")
PY
    else
      python3 - "$S/package.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p))
d["version"] = "0.2.68"
json.dump(d, open(p, "w"), indent=2); open(p, "a").write("\n")
print("full package.json: 0.2.68")
PY
    fi
    # 6. verify the piece (closed build + carried faces + the NEW 0.2.68 scd)
    grep -q "closed build" "$S/bundle.js" || { echo "LEAK-MISS: closed-build banner missing in $T"; exit 1; }
    grep -q "supercompress.sc" "$S/bundle.js" || { echo "LEAK-MISS: sc projection missing in $T"; exit 1; }
    grep -q "supercompress.ledger" "$S/bundle.js" || { echo "LEAK-MISS: ledger projection missing in $T"; exit 1; }
    grep -q "sc-ledger" "$S/client/client.js" || { echo "LEAK-MISS: ledger entry missing in $T"; exit 1; }
    grep -q "dsh-client-ui-conversation" "$S/package.json" || { echo "LEAK-MISS: owner inject missing in $T"; exit 1; }
    grep -q "c-band-image-gate" "$S/engine.js" "$S/bundle.js" 2>/dev/null \
      || { echo "LEAK-MISS: the image-slot gate is not in the shipped JS of $T"; exit 1; }
    grep -q "recallNudge" "$S/bundle.js" \
      || { echo "LEAK-MISS: the 0.2.68 recallNudge face is not in the minified bundle of $T (wrong shell?)"; exit 1; }
    # the NEW scd binary: it must carry the write-DISABLED marker (the plain
    # `grep -a` WITHOUT -q and WITHOUT a pipe — a -q / a piped -q under
    # pipefail SIGPIPEs on the first match: the 0.2.64/0.2.66 foot-gun).
    if ! grep -a "rescue write face disabled" "$S/bin/scd" > /dev/null; then
      echo "the $T scd binary LACKS the write-disabled marker (old-era binary?)"
      exit 1
    fi
    if ! grep -a "sweep_auto" "$S/bin/scd" > /dev/null; then
      echo "the $T scd binary lacks the SWEEP face (wrong build?)"
      exit 1
    fi
    # the stripped 0.2.68 build is ~2.9–3.0MB (same class as 0.2.67) — the
    # size floor guards a grossly truncated/corrupt binary only; the
    # AUTHORITATIVE discriminator is the marker above.
    [ "$(stat -c%s "$S/bin/scd" 2>/dev/null || stat -f%z "$S/bin/scd")" -gt 2500000 ] \
      || { echo "the $T scd binary looks truncated (< 2.5MB)"; exit 1; }
    echo "    $T scd: write-disabled + sweep ✓ ($(stat -c%s "$S/bin/scd") bytes)"
    rm -rf "$W/dsh-supercompress-0.2.55"
    # 7. package: the tarball's top-level dir is the VERSION name
    tar czf "$T.tar.gz" -C "$W" "dsh-supercompress-0.2.68"
    echo "$(sha "$T.tar.gz")  $T.tar.gz" >> SHA256SUMS.new
    echo "built $T.tar.gz ($(du -h "$T.tar.gz" | cut -f1))"
  done
done

echo "=== the 8 new SHA256SUMS rows ==="; cat "$OUT/SHA256SUMS.new"

# 8. publish to the releases branch (the worktree leg: build from
#    origin/releases; the local releases branch is stale-by-construction).
#    ALSO drop any STALE row whose on-branch file no longer matches its SHA
#    (the 0.2.66 same-name re-publish foot-gun generalization).
cd "$DIST"
git fetch origin releases 2>/dev/null
W=$(mktemp -d /tmp/sc68p-XXXXXX)
git worktree add "$W" origin/releases >/dev/null
cp "$OUT"/dsh-supercompress-0.2.68-*.tar.gz "$W/"
cp "$OUT/SHA256SUMS.new" "$W/SHA256SUMS.0.2.68-rows"
cd "$W"
python3 - <<'PY'
import hashlib, os
lines = open("SHA256SUMS").read().splitlines()
out = []
for l in lines:
    if l.count("  ") >= 1 and "  dsh-supercompress-" in l:
        h, name = l.split("  ", 1)
        if os.path.exists(name) and hashlib.sha256(open(name, "rb").read()).hexdigest() != h:
            print("dropping stale row:", name)
            continue
    out.append(l)
open("SHA256SUMS.clean", "w").write("\n".join(out) + "\n")
PY
cat SHA256SUMS.clean SHA256SUMS.0.2.68-rows > SHA256SUMS.final
mv SHA256SUMS.final SHA256SUMS
rm -f SHA256SUMS.clean SHA256SUMS.0.2.68-rows
git add -A SHA256SUMS dsh-supercompress-0.2.68-*.tar.gz
git commit -m "publish 0.2.68: THE RECALL A/B/C + THE CROSS-PLATFORM LOCK + THE SLIMMING (owner 2026-12-13「发」, dev tree d8802cb — the common-form tree): the pull-model recall is made robust (A = the sc_drill tool description gains the 触发信号 back-reference rule; B = the miss self-heal menu over the drillIndex candidates; C = the deterministic tail-fallback nudge — the recallNudge config + pass, a strong back-reference + a drillable row appends ONE line via agent.inject, pure-append prefix-safe, fail-open, once per turn; the prefix-cache red lines 1/2/7 hold). The Go data plane now builds on every platform (the tri-leg exclusive lock: unix Flock / windows LockFileEx / the no-lock fallback; the FindProcess crashcheck kill; the fail-open no-lock RMW unchanged). The egress/compaction dead face + the 0-caller dead Go symbols + the zero-reference orphan files are gone (the shell closure is 19 modules — compaction.js deleted; the recall.go->window.go naming). The scd WRITE face stays disabled (the 0.2.67 owner ruling: report-only, the 'rescue write face disabled' marker). THE PC/CLASSIC-PHONE STREAM ONLY: full x4 + rc1host x4 — the dshgo APP-native phone piece is its own stream (the dshgo branch of the 2026-12-12 strict split)"
git push origin HEAD:releases
echo "done: 0.2.68 is on the channel (releases)"
cd "$DIST"; git worktree remove "$W" --force 2>/dev/null; rm -rf "$W"
