#!/usr/bin/env bash
#!/usr/bin/env bash
# build-0.2.67.sh — package the 0.2.67 dist: THE WRITE-FACE DISABLE
# (owner 2026-12-09「停用写面」+ 验收 C 观测验收「全推齐」):
#   The rescue WRITE leg (RescueHostSession's physical host-zstd rewrite) is
#   RETIRED at the choke point (dev 41babf9: force dry-run regardless of the
#   caller's dryRun — no host file is ever rewritten; detection + truncation
#   plan + the sweep audit are kept, report-only). The shell's autoRescue knob
#   + the sweep doc comments now read OBSERVATION semantics (dev 78afbc1:
#   检测/报告/审计, no rewrite; unlock = manual truncation / a new session /
#   upstream). Every platform ships its freshly cross-compiled scd binary
#   (CGO_ENABLED=0, the 0.2.67 write-disabled build — the 0.2.66-era binary
#   still carried a live write leg and must NOT be reused).
#
# BUILD: the 0.2.59 base (dist-only files: pick-daemon.js / LICENSE / README /
# EULA / the empty config) with the MERGED dev-tree shell overlaid (78afbc1 =
# the cumulative 0.2.66 set + the 观测语义 文案) and the NEW 4-platform scd.
set -euo pipefail
DIST=/root/workspace/dsh-supercompress-dist
DEV=/root/workspace/dsh-supercompress/shell
GO=/root/workspace/dsh-supercompress/go
STG=$DIST/.staging
V=dsh-supercompress-0.2.67
BASE="$STG/dsh-supercompress-0.2.59-full-linux-x64.tar.gz"
[ -f "$BASE" ] || { echo "MISSING the 0.2.59 base tarball $BASE"; exit 1; }

# ── 0. cross-compile the 4-platform scd (the 0.2.67 write-disabled build) ───
SCDROOT="$STG/scd-0.2.67"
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

# the runtime shell closure (the 0.2.66 closure — no new modules in 0.2.67)
SHELL_JS="bundle.js cache-keeper.js compaction.js engine-bare.js engine-core.js \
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
# the NEW linux-x64 scd (the 0.2.67 write-disabled build)
NEWSCD="$SCDROOT/linux-x64/scd"
[ -x "$NEWSCD" ] || { echo "MISSING the cross-compiled linux-x64 scd $NEWSCD"; exit 1; }
cp "$NEWSCD" "$S/bin/scd" && chmod 755 "$S/bin/scd"
grep -a "rescue write face disabled" "$S/bin/scd" >/dev/null || { echo "the NEW scd lacks the write-disabled marker"; exit 1; }
echo "scd binary: the freshly-built linux-x64 write-disabled build ($(stat -c%s "$S/bin/scd") bytes)"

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

# ── 4. package.json: 0.2.67 + the engines.dsh gate + the panel injects
python3 - "$S/package.json" "$B/package.json" <<'PY'
import json, sys
sp, bp = sys.argv[1], sys.argv[2]
d = json.load(open(bp))
d["version"] = "0.2.67"
d["files"] = d.get("files") or []
d["engines"] = { "dsh": ">=0.2.2-rc.5" }
cl = d.setdefault("dsh", {}).setdefault("client", {})
inj = cl.setdefault("inject", [])
for pkg in ("@deepseek-ai/dsh-client-ui-conversation", "@deepseek-ai/dsh-api-session-controller"):
    if pkg not in inj:
        inj.append(pkg)
json.dump(d, open(sp, "w"), indent=2); open(sp, "a").write("\n")
print("FULL package.json: 0.2.67, engines.dsh >=0.2.2-rc.5, the 2 owner injects present")
PY

# ── 5. release.json: the 0.2.67 provenance (the write-face disable)
python3 - "$S/release.json" "$B/release.json" <<'PY'
import json, sys
sp, bp = sys.argv[1], sys.argv[2]
d = json.load(open(bp))
d["version"] = "0.2.67"; d["variant"] = "full"; d["engines_dsh"] = ">=0.2.2-rc.5"
d["source"]["commit"] = ("the 0.2.67 dev-tree HEAD (78afbc1): the WRITE-FACE DISABLE "
  "(owner 2026-12-09「停用写面」+ 验收 C 观测验收「全推齐」). Go 41babf9: "
  "RescueHostSession's physical host-zstd rewrite leg is RETIRED at the choke point "
  "(force dry-run regardless of the caller's dryRun — no host file is ever rewritten; "
  "detection + truncation plan + the sweep audit are kept, report-only). Shell 78afbc1: "
  "the autoRescue knob + the sweepConfig/rescueSweep doc comments now read OBSERVATION "
  "semantics (检测/报告/审计, no rewrite; unlock = manual truncation / a new session / "
  "upstream). Each platform carries its freshly cross-compiled scd (CGO_ENABLED=0, "
  "the 0.2.67 write-disabled build — the 0.2.66-era binary still carried a live "
  "write leg and must NOT be reused). The shell is otherwise the cumulative 0.2.66 set.")
d["source"]["dirty"] = False
d["source"]["note"] = ("0.2.67 = THE WRITE-FACE DISABLE (owner 2026-12-09): the rescue "
  "WRITE leg (the host-zstd physical rewrite) is retired at the RescueHostSession "
  "choke point — report-only now; the auto-rescue sweep degrades to a pure OBSERVATION "
  "sweep (detect + report + audit, no rewrite). 验收口径 = C 观测验收: the empty "
  "tool-call id is observed, not auto-healed; unlock = manual truncation (zstd -d + "
  "head + zstd -q) / a new session / the upstream provider/adapter fix. The root cause "
  "stays upstream (provider/riway30 + the host pi-ai adapter); the plugin only reduces "
  "probability. The shell + the 4-platform scd are the 0.2.67 write-disabled set.")
json.dump(d, open(sp, "w"), indent=2); open(sp, "a").write("\n")
print("FULL release.json: 0.2.67 provenance (the write-face disable, 验收 C 观测验收)")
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
echo "OK: the carried faces are in the shipped JS (0.2.67 write-disabled set)"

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
