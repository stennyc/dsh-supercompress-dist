#!/usr/bin/env bash
# build-0.2.68.sh — package the 0.2.68 dist: THE RECALL A/B/C + CROSS-PLATFORM
# LOCK + THE SLIMMING (from the common-form dev tree d8802cb, owner 2026-12-13「发」):
#   RECALL A/B/C (dev 2dd6ed1, owner 2026-12-03 pull-model robustness):
#     A = the sc_drill tool description gains the 触发信号 back-reference rule;
#     B = the miss self-heal menu (the drillIndex candidates — a miss is never
#         a dead end);
#     C = the deterministic tail-fallback nudge (the recallNudge config + pass;
#         a strong back-reference + the presence of a drillable row appends ONE
#         line via agent.inject — pure-append prefix-safe, fail-open, once per
#         turn). The prefix-cache red lines 1/2/7 hold throughout.
#   THE CROSS-PLATFORM LOCK (dev d066565): the lockFileExclusive/unlockFile
#     tri-leg (unix Flock / windows LockFileEx / the no-lock fallback) —
#     compact_ledger.go drops the Unix-only syscall.Flock; crashcheck moves to
#     os.FindProcess().Kill() (unix SIGKILL / windows TerminateProcess). The
#     Windows go build is now green; the fail-open contract is unchanged
#     (no lock available -> the no-lock RMW).
#   THE SLIMMING (dev 23b4622/80db16e/2fcd7c0 + 3131605/ae6a778): the
#     zero-reference orphan probes / stale copies / the standalone CLI + the
#     0-caller dead Go symbols + the egress/compaction dead face and its
#     references (the shell closure is now 19 modules — compaction.js gone);
#     the recall.go->window.go naming + reference calibration.
#   The BM25->sc_drill terminology calibration (dev 92aabf1/62e3d1b/96f1c1c)
#     rides along (locale en/zh + the comments).
#   The scd WRITE face STAYS DISABLED (the 0.2.67 choke point, dev 41babf9):
#     report-only, no host-file rewrite. Each platform ships its freshly
#     cross-compiled scd (the 0.2.68 build = the write-disabled binary + the
#     cross-platform lock + the dead-symbol deletion — the 'rescue write face
#     disabled' marker + the sweep_auto face are the discriminators).
#
# BUILD: the 0.2.59 base (dist-only files: pick-daemon.js / LICENSE / README /
# EULA / the empty config) with the MERGED dev-tree shell overlaid (d8802cb =
# the common-form tree: shared engine + Go daemon core; the variant deltas
# live on the dshgo / pcweb branches of the 2026-12-12 strict split).
# THE PC/CLASSIC-PHONE RELEASE STREAM (full x4 + rc1host x4). The dshgo
# APP-native phone piece is ITS OWN stream (built from the dshgo branch).
set -euo pipefail
DIST=/root/workspace/dsh-supercompress-dist
DEV=/root/workspace/dsh-supercompress/shell
GO=/root/workspace/dsh-supercompress/go
STG=$DIST/.staging
V=dsh-supercompress-0.2.68
BASE="$STG/dsh-supercompress-0.2.59-full-linux-x64.tar.gz"
[ -f "$BASE" ] || { echo "MISSING the 0.2.59 base tarball $BASE"; exit 1; }

# ── 0. cross-compile the 4-platform scd (the 0.2.68 build) ──────────────────
SCDROOT="$STG/scd-0.2.68"
rm -rf "$SCDROOT"; mkdir -p "$SCDROOT/linux-x64" "$SCDROOT/linux-arm64" "$SCDROOT/darwin-x64" "$SCDROOT/darwin-arm64"
cd "$GO"
build_scd() { # $1 = out, $2 = GOOS, $3 = GOARCH
  CGO_ENABLED=0 GOOS="$2" GOARCH="$3" go build -trimpath -ldflags="-s -w" -o "$1" ./daemon
}
build_scd "$SCDROOT/linux-x64/scd"      linux  amd64
build_scd "$SCDROOT/linux-arm64/scd"     linux  arm64
build_scd "$SCDROOT/darwin-x64/scd"     darwin amd64
build_scd "$SCDROOT/darwin-arm64/scd"    darwin arm64
cd "$DIST"
for p in linux-x64 linux-arm64 darwin-x64 darwin-arm64; do
  grep -a "rescue write face disabled" "$SCDROOT/$p/scd" >/dev/null \
    || { echo "the $p scd LACKS the write-disabled marker (wrong build?)"; exit 1; }
  grep -a "sweep_auto" "$SCDROOT/$p/scd" >/dev/null \
    || { echo "the $p scd LACKS the sweep face (wrong build?)"; exit 1; }
  echo "scd $p: $(stat -c%s "$SCDROOT/$p/scd") bytes, write-disabled + sweep ✓"
done

# the runtime shell closure (the 0.2.68 set: 19 modules — the 0.2.67 closure
# minus compaction.js, deleted by the egress/compaction dead-face removal
# (dev 2fcd7c0); no new modules added by the recall A/B/C)
SHELL_JS="bundle.js cache-keeper.js engine-bare.js engine-core.js \
engine-region.js engine.js handoff-gen.js host-base.js host-session.js ipc.js \
llm-guard.js llm-one-shot.js page-llm.js preclean.js predigest.js \
summarize-ledger.js tagger.js tiering.js turn-persist.js"

# ── 1. the FULL staging: merged dev source + dist-only files ──────────────────
B="$STG/base-0.2.59"
rm -rf "$B"; mkdir -p "$B"
tar -xzf "$BASE" -C "$B"
B="$B/dsh-supercompress-0.2.59"
[ -f "$B/pick-daemon.js" ] || { echo "missing the 0.2.59 base dist-only files"; exit 1; }

S="$STG/$V-full"
rm -rf "$S"
mkdir -p "$S/client" "$S/docs" "$S/locale" "$S/bin"
for f in $SHELL_JS; do cp "$DEV/$f" "$S/$f"; done
cp "$DEV/client/client.js" "$S/client/"
cp "$DEV/docs/DETAIL.md" "$DEV/docs/DETAIL.zh.md" "$S/docs/" 2>/dev/null || true
cp "$DEV/locale/en.json" "$DEV/locale/zh.json" "$S/locale/"
cp "$DEV/icon.svg" "$S/" 2>/dev/null || true
cp "$B/pick-daemon.js" "$B/LICENSE" "$S/"
cp "$B/README.md" "$S/README.md" 2>/dev/null || true
cp "$B/EULA.md" "$S/EULA.md" 2>/dev/null || true
# the NEW linux-x64 scd (the 0.2.68 build)
NEWSCD="$SCDROOT/linux-x64/scd"
[ -x "$NEWSCD" ] || { echo "MISSING the cross-compiled linux-x64 scd $NEWSCD"; exit 1; }
cp "$NEWSCD" "$S/bin/scd" && chmod 755 "$S/bin/scd"
grep -a "rescue write face disabled" "$S/bin/scd" >/dev/null || { echo "the NEW scd lacks the write-disabled marker"; exit 1; }
echo "scd binary: the freshly-built linux-x64 0.2.68 build ($(stat -c%s "$S/bin/scd") bytes)"

# ── 2. the dist-only schemastery probe (dev hardcodes the nvm path; dist probes)
python3 - "$S/bundle.js" <<'PY'
import sys
p = sys.argv[1]; s = open(p, encoding="utf-8").read()
old = '''  try {
    // host install path (dsh 0.2.2-rc.5 global node install)
    z = (await import("/root/.nvm/versions/node/v24.20.0/lib/node_modules/@deepseek-ai/dsh/node_modules/@deepseek-ai/schemastery/lib/index.mjs")).default;
  } catch {
    z = undefined;
  }'''
new = '''  // host global-install probe: <node prefix>/lib/node_modules — either a
  // hoisted top-level schemastery or the nested copy under the global
  // @deepseek-ai/dsh install. (dist-only: the dev tree hardcodes the build
  // machine's nvm path here; the dist artifact probes process.execPath's
  // prefix instead.)
  try {
    const exe = typeof process !== "undefined" ? (process.execPath || "") : "";
    const bi = exe.lastIndexOf("/bin/");
    if (bi >= 0) {
      const prefix = exe.slice(0, bi);
      for (const c of [
        prefix + "/lib/node_modules/@deepseek-ai/schemastery/lib/index.mjs",
        prefix + "/lib/node_modules/@deepseek-ai/dsh/node_modules/@deepseek-ai/schemastery/lib/index.mjs",
      ]) {
        try { z = (await import(c)).default; break; } catch { /* next candidate */ }
      }
    }
  } catch {
    z = undefined;
  }'''
if old in s:
    s = s.replace(old, new, 1)
assert "/root/.nvm" not in s, "an nvm hardcode survived the probe patch"
open(p, "w", encoding="utf-8").write(s)
print("FULL bundle.js: applied the dist-only schemastery probe")
PY

# ── 3. the dist-only empty config (the FULL variant)
cp "$B/cordis.patch.yml" "$S/cordis.patch.yml"

# ── 4. package.json: 0.2.68 + the engines.dsh gate + the panel injects
python3 - "$S/package.json" "$B/package.json" <<'PY'
import json, sys
sp, bp = sys.argv[1], sys.argv[2]
d = json.load(open(bp))
d["version"] = "0.2.68"
d["files"] = d.get("files") or []
d["engines"] = { "dsh": ">=0.2.2-rc.5" }
cl = d.setdefault("dsh", {}).setdefault("client", {})
inj = cl.setdefault("inject", [])
for pkg in ("@deepseek-ai/dsh-client-ui-conversation", "@deepseek-ai/dsh-api-session-controller"):
    if pkg not in inj:
        inj.append(pkg)
json.dump(d, open(sp, "w"), indent=2); open(sp, "a").write("\n")
print("FULL package.json: 0.2.68, engines.dsh >=0.2.2-rc.5, the 2 owner injects present")
PY

# ── 5. release.json: the 0.2.68 provenance (the recall A/B/C + lock + slimming)
python3 - "$S/release.json" "$B/release.json" <<'PY'
import json, sys
sp, bp = sys.argv[1], sys.argv[2]
d = json.load(open(bp))
d["version"] = "0.2.68"; d["variant"] = "full"; d["engines_dsh"] = ">=0.2.2-rc.5"
d["source"]["commit"] = ("the 0.2.68 dev-tree HEAD (d8802cb, the common-form tree): THE RECALL A/B/C "
  "(dev 2dd6ed1, owner 2026-12-03 pull-model robustness: A = the sc_drill tool description gains the "
  "触发信号 back-reference rule; B = the miss self-heal menu over the drillIndex candidates — a miss is "
  "never a dead end; C = the deterministic tail-fallback nudge (the recallNudge config + pass — a strong "
  "back-reference + the presence of a drillable row appends ONE line via agent.inject, pure-append "
  "prefix-safe, fail-open, once per turn); the prefix-cache red lines 1/2/7 hold throughout) + THE "
  "CROSS-PLATFORM LOCK (dev d066565: the lockFileExclusive/unlockFile tri-leg — unix Flock / windows "
  "LockFileEx / the no-lock fallback; compact_ledger.go drops the Unix-only syscall.Flock; crashcheck "
  "moves to os.FindProcess().Kill(); the fail-open contract is unchanged; the Windows go build is now "
  "green) + THE SLIMMING (dev 23b4622/80db16e/2fcd7c0: the zero-reference orphan probes / stale copies / "
  "the standalone CLI + the 0-caller dead Go symbols + the egress/compaction dead face and its "
  "references; dev 3131605/ae6a778: the recall.go->window.go naming + reference calibration) + the "
  "BM25->sc_drill terminology calibration (dev 92aabf1/62e3d1b/96f1c1c: the locale en/zh + the "
  "comments + the docs). The shell is the common-form cumulative set (aee49ec: the variant deltas "
  "stripped to the dshgo / pcweb branches). Each platform carries its freshly cross-compiled scd "
  "(CGO_ENABLED=0, the 0.2.68 build — the write-disabled marker 'rescue write face disabled' + the "
  "sweep_auto face).")
d["source"]["dirty"] = False
d["source"]["note"] = ("0.2.68 = THE RECALL A/B/C + THE CROSS-PLATFORM LOCK + THE SLIMMING (owner "
  "2026-12-13「发」): the pull-model recall is made robust (the sc_drill trigger-signal back-reference; "
  "the miss self-heal menu; the deterministic tail-fallback nudge — once per turn, fail-open, "
  "prefix-safe); the Go data plane now builds on EVERY platform (the tri-leg exclusive lock + the "
  "FindProcess crashcheck kill; the no-lock fail-open RMW is unchanged); the retired egress/compaction "
  "face + the dead Go symbols + the zero-reference orphan files are gone (the shell closure is 19 "
  "modules — compaction.js deleted). The channel release is the PC/classic-phone stream (full x4 + "
  "rc1host x4, the common-form tree); the dshgo APP-native phone piece is its OWN stream (the dshgo "
  "branch of the 2026-12-12 strict split — its next phone release ships that piece). The scd WRITE "
  "face stays disabled (the 0.2.67 owner ruling): report-only, no host-file rewrite.")
json.dump(d, open(sp, "w"), indent=2); open(sp, "a").write("\n")
print("FULL release.json: 0.2.68 provenance (the recall A/B/C + the lock + the slimming)")
PY

# ── 5.5. the CLOSED BUILD (0.2.40+): bundle + engine minified IN PLACE ───────
mkdir -p "$S/node_modules"
ZODSRC=""
for c in "$DEV/node_modules/zod" "$DEV/../node_modules/zod"; do
  [ -d "$c" ] && { ZODSRC="$c"; break; }
done
[ -n "$ZODSRC" ] || { echo "MISSING the zod dev-dep (neither $DEV/node_modules/zod nor the repo-root node_modules/zod) — run npm install first"; exit 1; }
cp -r "$ZODSRC" "$S/node_modules/zod"
node "$DEV/../scripts/obfuscate.mjs" "$S"
rm -rf "$S/node_modules"
grep -q "closed build" "$S/bundle.js" || { echo "MISSING the closed-build banner in the minified bundle.js"; exit 1; }
[ ! -f "$S/preclean.js" ] || { echo "the inlined source modules must be deleted (the closed build)"; exit 1; }

# ── 6. verify the carried faces ──────────────────────────────────────────────
grep -q "supercompress.sc" "$S/bundle.js" || { echo "LEAK-MISS: the sc projection key is not in the minified bundle.js"; exit 1; }
grep -q "supercompress.ledger" "$S/bundle.js" || { echo "LEAK-MISS: the ledger projection key is not in the minified bundle.js"; exit 1; }
grep -q "sc-ledger" "$S/client/client.js" || { echo "LEAK-MISS: the ledger entry id is not in the client.js"; exit 1; }
grep -q "useHostFace" "$S/client/client.js" || { echo "LEAK-MISS: the shared useHostFace hook is not in the client.js"; exit 1; }
grep -q 'from"zod"' "$S/bundle.js" && { echo "ZOD-LEAK: the external zod import survived the inline build"; exit 1; }
echo "OK: no external zod import in the shipped bundle (inlined)"
grep -q "dsh-client-ui-conversation" "$S/package.json" || { echo "LEAK-MISS: the owner inject is not in package.json"; exit 1; }
# the 0.2.68 recall A/B/C carrier (the recallNudge config key + the miss self-heal):
grep -q "recallNudge" "$S/bundle.js" || { echo "LEAK-MISS: the recallNudge face is not in the minified bundle.js (wrong shell?)"; exit 1; }
echo "OK: the recall A/B/C face is in the shipped JS (0.2.68)"
grep -q "c-band-image-gate" "$S/engine.js" "$S/bundle.js" 2>/dev/null \
  || { echo "LEAK-MISS: the image-slot gate is not in the shipped JS of the 0.2.68 set"; exit 1; }
echo "OK: the carried faces are in the shipped JS (0.2.68 recall+slim set)"

# ── 7. package the FULL tarball (the top-level dir is the unified $V)
ARCH="$STG/$V-full-linux-x64.tar.gz"
rm -rf "$STG/$V"
cp -r "$S" "$STG/$V"
tar czf "$ARCH" -C "$STG" "$V"
echo "built $ARCH ($(du -h "$ARCH" | cut -f1))"

# ── 8. SHA256SUMS row
cd "$STG"
if command -v sha256sum >/dev/null; then sha256sum "$V-full-linux-x64.tar.gz" > SHA256SUMS.sc
else echo "$(shasum -a 256 "$V-full-linux-x64.tar.gz" | cut -d' ' -f1)  $V-full-linux-x64.tar.gz" > SHA256SUMS.sc; fi
echo "=== SHA256SUMS row ==="; cat SHA256SUMS.sc
echo "done: $ARCH"
