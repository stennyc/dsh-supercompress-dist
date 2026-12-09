#!/usr/bin/env bash
# publish-0.2.67-channel.sh — publish 0.2.67 to the dist channel (the releases
# branch of stennyc/dsh-supercompress-dist): 8 tarballs (full x4 + rc1host
# x4) + the 9th dshgo phone piece.
#
# THE POINT (owner 2026-12-09「停用写面」+ 验收 C 观测验收「全推齐」): the
# channel release that retires the rescue WRITE leg. 0.2.66 and earlier shipped
# a scd whose RescueHostSession could physically REWRITE the host zstd log
# (backup + atomic + verify). 0.2.67 ships the 4-platform write-DISABLED scd
# (force dry-run at the choke point — report-only, no host-rewrite) + the shell
# re-worded to OBSERVATION semantics. The binary discriminator is the new
# "rescue write face disabled" marker string (the 0.2.66-era binary lacks it).
#
# Build method: each platform tarball = the 0.2.55 base for that
# platform (dist-only files + the variant's cordis.patch.yml) with the 0.2.67
# full shell overlaid (the built .staging/dsh-supercompress-0.2.67-full) and
# the NEW per-platform write-disabled scd binary in bin/. rc1host pieces
# additionally carry the aligned (non-empty) cordis.patch.yml + the rc.1
# engines gate.
set -euo pipefail
DIST=/root/workspace/dsh-supercompress-dist
STG=$DIST/.staging
SRC=$STG/dsh-supercompress-0.2.67-full      # the built 0.2.67 full staging (linux-x64 shell)
B55=/tmp/sc55                                # the extracted 0.2.55 bases
NEWSCDROOT=$STG/scd-0.2.67                   # the cross-compiled write-disabled scd (per platform)
OUT=$STG/channel-0.2.67
[ -d "$SRC" ] || { echo "MISSING the built 0.2.67 full staging $SRC (run build-0.2.67.sh first)"; exit 1; }
[ -d "$NEWSCDROOT" ] || { echo "MISSING the cross-compiled scd root $NEWSCDROOT"; exit 1; }
rm -rf "$OUT"; mkdir -p "$OUT"
cd "$OUT"
: > SHA256SUMS.new

sha() { command -v sha256sum >/dev/null && sha256sum "$1" | cut -d' ' -f1 || shasum -a 256 "$1" | cut -d' ' -f1; }

for VARIANT in full rc1host; do
  for PLAT in linux-x64 linux-arm64 darwin-x64 darwin-arm64; do
    T=dsh-supercompress-0.2.67-$VARIANT-$PLAT
    echo "=== $T ==="
    W=$T.build
    rm -rf "$W"; mkdir -p "$W"
    # 1. the 0.2.55 base for this variant+platform (dist-only files + the
    #    variant's cordis.patch.yml). We do NOT keep the base's scd — 0.2.67
    #    carries the freshly cross-compiled WRITE-DISABLED one.
    tar xzf "$B55/base-$VARIANT-$PLAT.tar.gz" -C "$W"
    B="$W/dsh-supercompress-0.2.55"
    # 2. the 0.2.67 shell overlay (everything except the platform scd binary)
    rm -rf "$B"
    cp -r "$SRC" "$W/dsh-supercompress-0.2.67"
    S="$W/dsh-supercompress-0.2.67"
    # 3. the NEW per-platform WRITE-DISABLED scd binary (the 0.2.67 point)
    cp "$NEWSCDROOT/$PLAT/scd" "$S/bin/scd"; chmod 755 "$S/bin/scd"
    # 4. variant-specific dist-only files (the 0.2.55 base owns them)
    if [ "$VARIANT" = "rc1host" ]; then
      tar xzf "$B55/base-$VARIANT-$PLAT.tar.gz" -C "$W" \
        "dsh-supercompress-0.2.55/cordis.patch.yml"
      cp "$W/dsh-supercompress-0.2.55/cordis.patch.yml" "$S/cordis.patch.yml"
      grep -q "enableCompactLedger\|config" "$S/cordis.patch.yml" \
        || { echo "the rc1host aligned cordis.patch.yml looks empty for $T"; exit 1; }
    fi
    # 5. package.json: version 0.2.67; the rc1host piece gets the rc.1 gate
    if [ "$VARIANT" = "rc1host" ]; then
      python3 - "$S/package.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p))
d["version"] = "0.2.67"
d["engines"] = {"dsh": ">=0.2.2-rc.1"}
json.dump(d, open(p, "w"), indent=2); open(p, "a").write("\n")
print("rc1host package.json: 0.2.67, engines.dsh >=0.2.2-rc.1")
PY
      python3 - "$S/release.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p))
d["version"] = "0.2.67"; d["variant"] = "rc1host"; d["engines_dsh"] = ">=0.2.2-rc.1"
json.dump(d, open(p, "w"), indent=2); open(p, "a").write("\n")
print("rc1host release.json: 0.2.67, variant=rc1host, engines_dsh >=0.2.2-rc.1")
PY
    else
      python3 - "$S/package.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p))
d["version"] = "0.2.67"
json.dump(d, open(p, "w"), indent=2); open(p, "a").write("\n")
print("full package.json: 0.2.67")
PY
    fi
    # 6. verify the piece (closed build + carried faces + the NEW write-disabled scd)
    grep -q "closed build" "$S/bundle.js" || { echo "LEAK-MISS: closed-build banner missing in $T"; exit 1; }
    grep -q "supercompress.sc" "$S/bundle.js" || { echo "LEAK-MISS: sc projection missing in $T"; exit 1; }
    grep -q "supercompress.ledger" "$S/bundle.js" || { echo "LEAK-MISS: ledger projection missing in $T"; exit 1; }
    grep -q "sc-ledger" "$S/client/client.js" || { echo "LEAK-MISS: ledger entry missing in $T"; exit 1; }
    grep -q "dsh-client-ui-conversation" "$S/package.json" || { echo "LEAK-MISS: owner inject missing in $T"; exit 1; }
    grep -q "c-band-image-gate" "$S/engine.js" "$S/bundle.js" 2>/dev/null \
      || { echo "LEAK-MISS: the image-slot gate is not in the shipped JS of $T"; exit 1; }
    # the NEW scd binary: it must carry the write-DISABLED marker (the
    # 0.2.66-era binary has a LIVE write leg and LACKS this string — a
    # cross-copy of the old binary is the real risk). NB: plain `grep -a`
    # WITHOUT -q and WITHOUT a pipe (a -q / a piped -q under pipefail
    # SIGPIPEs on the first match — the 0.2.64/0.2.66 publish foot-gun).
    if ! grep -a "rescue write face disabled" "$S/bin/scd" > /dev/null; then
      echo "the $T scd binary LACKS the write-disabled marker (old 0.2.66-era binary?)"
      exit 1
    fi
    if ! grep -a "sweep_auto" "$S/bin/scd" > /dev/null; then
      echo "the $T scd binary lacks the SWEEP face (wrong build?)"
      exit 1
    fi
    # the 0.2.67 write-disabled build is STRIPPED (~2.9–3.0MB) — same size
    # class as the 0.2.66-era binary, so the size floor is no longer a
    # discriminator. The AUTHORITATIVE discriminator is the "rescue write
    # face disabled" marker (checked above). This floor only guards against
    # a grossly truncated/corrupt binary.
    [ "$(stat -c%s "$S/bin/scd" 2>/dev/null || stat -f%z "$S/bin/scd")" -gt 2500000 ] \
      || { echo "the $T scd binary looks truncated (< 2.5MB)"; exit 1; }
    echo "    $T scd: write-disabled + sweep ✓ ($(stat -c%s "$S/bin/scd") bytes)"
    rm -rf "$W/dsh-supercompress-0.2.55"
    # 7. package: the tarball's top-level dir is the VERSION name
    tar czf "$T.tar.gz" -C "$W" "dsh-supercompress-0.2.67"
    echo "$(sha "$T.tar.gz")  $T.tar.gz" >> SHA256SUMS.new
    echo "built $T.tar.gz ($(du -h "$T.tar.gz" | cut -f1))"
  done
done

# ── the 9th piece: the dshgo phone variant ────────────────────────────────────
cd "$DIST"
SC_VERSION=0.2.67 SC_BASE_TARBALL="$OUT/dsh-supercompress-0.2.67-rc1host-linux-arm64.tar.gz" \
  node /root/workspace/dsh-supercompress/scripts/build-dshgo.mjs
D="/root/workspace/dsh-supercompress/dshgo-out/dsh-supercompress-0.2.67-dshgo-linux-arm64.tar.gz"
[ -f "$D" ] || { echo "MISSING the dshgo tarball $D"; exit 1; }
cp "$D" "$OUT/"
echo "$(sha "$OUT/dsh-supercompress-0.2.67-dshgo-linux-arm64.tar.gz")  dsh-supercompress-0.2.67-dshgo-linux-arm64.tar.gz" >> "$OUT/SHA256SUMS.new"

echo "=== the 9 new SHA256SUMS rows ==="; cat "$OUT/SHA256SUMS.new"

# 8. publish to the releases branch (the worktree leg: build from
#    origin/releases; the local releases branch is stale-by-construction).
#    ALSO drop any STALE row whose on-branch file no longer matches its SHA.
cd "$DIST"
for f in "$OUT"/dsh-supercompress-0.2.67-*.tar.gz; do cp "$f" .; done
git fetch origin releases 2>/dev/null
W=$(mktemp -d /tmp/sc67p-XXXXXX)
git worktree add "$W" origin/releases >/dev/null
cp dsh-supercompress-0.2.67-*.tar.gz "$W/"
cp "$OUT/SHA256SUMS.new" "$W/SHA256SUMS.0.2.67-rows"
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
cat SHA256SUMS.clean SHA256SUMS.0.2.67-rows > SHA256SUMS.final
mv SHA256SUMS.final SHA256SUMS
rm -f SHA256SUMS.clean SHA256SUMS.0.2.67-rows
git add -A SHA256SUMS dsh-supercompress-0.2.67-*.tar.gz
git commit -m "publish 0.2.67: THE WRITE-FACE DISABLE (owner 2026-12-09「停用写面」+ 验收 C 观测验收「全推齐」): the rescue WRITE leg (RescueHostSession's physical host-zstd rewrite) is RETIRED at the choke point — force dry-run regardless of the caller, report-only, no host-file rewrite; detection + truncation plan + the sweep audit are kept. The auto-rescue sweep degrades to a pure OBSERVATION sweep (detect + report + audit, no rewrite); the shell's autoRescue knob + the sweep doc comments now read 观测语义 (unlock = manual truncation / a new session / upstream; the root cause stays upstream at the provider/riway30 + the host pi-ai adapter). Each platform carries its freshly cross-compiled WRITE-DISABLED scd (CGO_ENABLED=0, the 'rescue write face disabled' marker; the 0.2.66-era live-write binary must NOT be reused); the 9th dshgo phone piece; the shell is otherwise the cumulative 0.2.66 set"
git push origin HEAD:releases
echo "done: 0.2.67 is on the channel (releases)"
cd "$DIST"; git worktree remove "$W" --force 2>/dev/null; rm -rf "$W"
