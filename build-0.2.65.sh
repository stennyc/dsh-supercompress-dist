#!/usr/bin/env bash
#!/usr/bin/env bash
# build-0.2.65.sh — package the 0.2.65 dist: THE IMAGE-SLOT GATE
# (the 0.2.61 phone activation failure: external zod unresolvable from the
# dshgo seat — owner 2026-12-06 "要呀" the 0.2.65 fix: bundle zod)
#
# THE CHANGE (b7612d0, pure shell — the scd binaries are REUSED from 0.2.59):
#   The P1/P2 evict seam cleared the span's TEXT segments but the evicted
#   turns' image ATTACHMENT SLOTS lingered in the rolling context (the
#   session-068d4e2e double 400: the provider's 5-image window). The
#   backfill now replaces the shadowed span's slots with a one-line deduped
#   MANIFEST (attachmentIds, first-seen order, 8-id cap + 共 N — the
#   attachment store keeps them re-fetchable). 0-LLM, deterministic;
#   fail-soft: no image slots in the span -> no line (byte-identical to the
#   0.2.59 stub shape).
#
# BUILD: the 0.2.59 base (dist-only files + the scd binary) with the MERGED
# dev-tree shell overlaid (fb2753b + b12215f: the 0.2.56..0.2.59 cumulative
# panel diff + b7612d0's image manifest + the zod dev-dep for the test env).
set -euo pipefail
DIST=/root/workspace/dsh-supercompress-dist
DEV=/root/workspace/dsh-supercompress/shell
STG=$DIST/.staging
V=dsh-supercompress-0.2.65
BASE="$STG/dsh-supercompress-0.2.59-full-linux-x64.tar.gz"
[ -f "$BASE" ] || { echo "MISSING the 0.2.59 base tarball $BASE"; exit 1; }

# the runtime shell closure (the 0.2.59 closure — the image manifest is in
# engine-core.js + bundle.js, both in the closure; no new modules)
SHELL_JS="bundle.js cache-keeper.js compaction.js engine-bare.js engine-core.js \
engine-region.js engine.js handoff-gen.js host-base.js host-session.js ipc.js \
llm-guard.js llm-one-shot.js page-llm.js preclean.js predigest.js \
summarize-ledger.js tagger.js tiering.js turn-persist.js"

# ── 0. extract the 0.2.59 base (the dist-only files + the scd binary) ─────────
B="$STG/base-0.2.59"
rm -rf "$B"; mkdir -p "$B"
tar -xzf "$BASE" -C "$B"
B="$B/dsh-supercompress-0.2.59"
[ -f "$B/pick-daemon.js" ] || { echo "missing the 0.2.59 base dist-only files"; exit 1; }
echo "base: the 0.2.59 dist-only files + the scd binary ($B)"

# ── 1. the FULL staging: merged dev source + dist-only files ──────────────────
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
# THE NEW scd binary (0.2.65: the rescue face — go/rescue.go's
# scdata.RescueHostSession + the scd 'rescue' command, cross-compiled CGO_ENABLED=0
# at $STG/scd-0.2.65/<plat>/scd; the channel swaps the per-platform binary
# into each piece — the shell carries the cumulative 0.2.65 set: the image-
# slot retirement pass + the 0.2.63 gate + the evict-span image manifest +
# the panel outside-close + the zod inline)
NEWSCD="$STG/scd-0.2.65/linux-x64/scd"
[ -x "$NEWSCD" ] || { echo "MISSING the cross-compiled linux-x64 scd $NEWSCD (build it first: GOOS=linux GOARCH=amd64 CGO_ENABLED=0 go build -o ... ./daemon from the dev tree's go/)"; exit 1; }
cp "$NEWSCD" "$S/bin/scd" && chmod 755 "$S/bin/scd"
grep -a "rescue" "$S/bin/scd" >/dev/null || { echo "the NEW scd lacks the rescue face (wrong binary?)"; exit 1; }
echo "scd binary: the freshly-built linux-x64 rescue face ($(stat -c%s "$S/bin/scd") bytes)"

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

# ── 4. package.json: 0.2.65 + the engines.dsh gate + the panel injects
python3 - "$S/package.json" "$B/package.json" <<'PY'
import json, sys
sp, bp = sys.argv[1], sys.argv[2]
d = json.load(open(bp))
d["version"] = "0.2.65"
d["files"] = d.get("files") or []
d["engines"] = { "dsh": ">=0.2.2-rc.5" }
cl = d.setdefault("dsh", {}).setdefault("client", {})
inj = cl.setdefault("inject", [])
for pkg in ("@deepseek-ai/dsh-client-ui-conversation", "@deepseek-ai/dsh-api-session-controller"):
    if pkg not in inj:
        inj.append(pkg)
json.dump(d, open(sp, "w"), indent=2); open(sp, "a").write("\n")
print("FULL package.json: 0.2.65, engines.dsh >=0.2.2-rc.5, the 2 owner injects present")
PY

# ── 5. release.json: the 0.2.65 provenance (the image manifest)
python3 - "$S/release.json" "$B/release.json" <<'PY'
import json, sys
sp, bp = sys.argv[1], sys.argv[2]
d = json.load(open(bp))
d["version"] = "0.2.65"; d["variant"] = "full"; d["engines_dsh"] = ">=0.2.2-rc.5"
d["source"]["commit"] = "the 0.2.65 dev-tree HEAD (6c5d1de, the auto-rescue sweep on the image-slot retirement f6d9e56 + the rescue face 94427bf): THE CUMULATIVE MERGE — 0.2.65 is the merge of the parallel 0.2.64 lines (owner 2026-12-06): (a) 「还有 pre40clean 打扫呢，也应该进行清图吧」: the 40% cleanup retires the oldest EVICTABLE-RANGE image slots IN PLACE (the [图·已撤·<id16>] placeholder, down to the per-model cap maxLiveImageSlots default 4; the retain-tail slots never touched — the tail-only overflow is the host leg-1 territory); the 0.2.63 image-slot gate now retires fine-grained FIRST (no span fold), the coarse 50% evict is the tail-overflow fallback. (b) 「该会话无法继续」(94427bf): the scd BINARY is REBUILT for the first time since 0.2.49 — go/rescue.go (scdata.RescueHostSession + the scd rescue command) unlocks a host session dead-locked by a poisoned empty tool-call id row (data-level truncate to the last completed step/end|turn/end before the first poison row; backup + atomic + verify + roll-back + dry-run; ZERO host-code changes). (c) THE AUTO-RESCUE SWEEP (6c5d1de, owner option B): the 0.2.64 manual rescue face made PERIODIC — a background ticker in the scd daemon re-scans the active session dir and auto-rescues any session that is IDLE (mtime older than autoRescueIdleS) AND poisoned, so a stuck session self-heals without a manual trigger (the shell arms it per session/created via the autoRescue knobs; audited to rescue-sweep.jsonl). Each platform tarball carries its freshly cross-compiled scd (CGO_ENABLED=0, now carrying BOTH the rescue + the sweep commands). 0-LLM, deterministic; fail-open. The shell is the cumulative 0.2.65 set (the retirement pass + the image-slot gate + the evict-span image manifest + the panel outside-close + the auto-rescue sweep + the zod inline)"
d["source"]["dirty"] = False
d["source"]["note"] = ("0.2.65 = THE CUMULATIVE MERGE (owner 2026-12-06): the image-slot retirement pass (「还有 pre40clean 打扫呢，也应该进行清图吧」: the 40% cleanup retires the oldest evictable-range image slots IN PLACE, the gate retires fine-grained first) + the rescue face (94427bf: the scd binary rebuilt with go/rescue.go — the data-level unlock for a host session dead-locked by a poisoned empty tool-call id row) + THE AUTO-RESCUE SWEEP (6c5d1de: the 0.2.64 manual rescue made PERIODIC — a background scd-daemon ticker auto-rescues any IDLE+poisoned session so a stuck session self-heals without a manual trigger; the shell arms it per session/created via the autoRescue knobs). Each platform carries its freshly cross-compiled scd binary (CGO_ENABLED=0, the first rebuild since 0.2.49, now carrying the rescue + the sweep commands).")
dom = d.setdefault("dist_only_modifications", [])
dom.append("0.2.65: THE CUMULATIVE MERGE of the parallel 0.2.64 lines — (a) THE IMAGE-SLOT RETIREMENT PASS (owner 「还有 pre40clean 打扫呢，也应该进行清图吧」): the 40% cleanup NEW image retirement step, the oldest image slots in the evictable P1/P2 range retire IN PLACE to the [图·已撤·<id16>] placeholder (the attachment store keeps the data), oldest-first down to the per-model cap (default 4; the retain-tail slots are NEVER touched — the tail-only overflow is the host leg-1 territory, the tailBlocked churn guard); the 0.2.63 image-slot gate now retires fine-grained FIRST (no span fold), the coarse 50% evict is the tail-overflow fallback. 0-LLM, deterministic, idempotent. (b) THE RESCUE FACE (94427bf): the scd BINARY is REBUILT for the first time since 0.2.49 (go/rescue.go: scdata.RescueHostSession + the scd rescue command — the data-level unlock for a host session dead-locked by a poisoned empty tool-call id row; backup + atomic + verify + roll-back + dry-run; ZERO host-code changes); each platform tarball carries its freshly cross-compiled scd (CGO_ENABLED=0). (c) THE AUTO-RESCUE SWEEP (6c5d1de, owner option B): the 0.2.64 manual rescue face made PERIODIC — a background ticker in the scd daemon re-scans the active session dir (<dshRoot>/sessions/<cwdHash>/) and DATA-LEVEL rewrites any session that is IDLE (mtime older than autoRescueIdleS, default 120s) AND poisoned (a dangling empty tool-call row the host's native v4 admission rejects on reopen), so a '该会话无法继续' stuck session self-heals without a manual trigger (the shell arms it once per session/created via the autoRescue config knobs; each auto-rescue is backup+atomic+verify+roll-back and audited to ~/.dsh-supercompress/rescue-sweep.jsonl + stderr; ZERO host-code changes).")
json.dump(d, open(sp, "w"), indent=2); open(sp, "a").write("\n")
print("FULL release.json: 0.2.65 provenance (the cumulative merge: the retirement pass + the rescue face + the auto-rescue sweep)")
PY

# ── 5.5. the CLOSED BUILD (0.2.40+): bundle + engine minified IN PLACE ───────
# 0.2.65: make zod resolvable at build time (the obfuscate now BUNDLES zod,
# it is no longer external — esbuild resolves it from the staging root). The
# dev-dep landed at the REPO ROOT (the 0.2.62 e391923 leg) — try the shell dir
# then the repo root, fail loudly if neither (the 0c05cf6 plant-path fix).
mkdir -p "$S/node_modules"
ZODSRC=""
for c in "$DEV/node_modules/zod" "$DEV/../node_modules/zod"; do
  [ -d "$c" ] && { ZODSRC="$c"; break; }
done
[ -n "$ZODSRC" ] || { echo "MISSING the zod dev-dep (neither $DEV/node_modules/zod nor the repo-root node_modules/zod) — run npm install first"; exit 1; }
cp -r "$ZODSRC" "$S/node_modules/zod"
node "$DEV/../scripts/obfuscate.mjs" "$S"
rm -rf "$S/node_modules"   # the build is done: zod is now INLINED, do not ship it
grep -q "closed build" "$S/bundle.js" || { echo "MISSING the closed-build banner in the minified bundle.js"; exit 1; }
[ ! -f "$S/preclean.js" ] || { echo "the inlined source modules must be deleted (the closed build)"; exit 1; }

# ── 6. verify the carried faces + the new image manifest ──────────────────────
grep -q "supercompress.sc" "$S/bundle.js" || { echo "LEAK-MISS: the sc projection key is not in the minified bundle.js"; exit 1; }
grep -q "supercompress.ledger" "$S/bundle.js" || { echo "LEAK-MISS: the ledger projection key is not in the minified bundle.js"; exit 1; }
grep -q "sc-ledger" "$S/client/client.js" || { echo "LEAK-MISS: the ledger entry id is not in the client.js"; exit 1; }
grep -q "useHostFace" "$S/client/client.js" || { echo "LEAK-MISS: the shared useHostFace hook is not in the client.js"; exit 1; }
# 0.2.65: no external zod import survives (zod is inlined)
grep -q 'from"zod"' "$S/bundle.js" && { echo "ZOD-LEAK: the external zod import survived the inline build"; exit 1; }
echo "OK: no external zod import in the shipped bundle (inlined)"
grep -q "dsh-client-ui-conversation" "$S/package.json" || { echo "LEAK-MISS: the owner inject is not in package.json"; exit 1; }
# the 0.2.65 image manifest: esbuild's minify escapes non-ASCII to UPPER-case
# \uXXXX (charset: ascii default) — grep the escaped form, not the literal
# (已撤图 = \u5DF2\u64A4\u56FE; the manifest line lives in the inlined engine face)
node -e "const s=require('fs').readFileSync(process.argv[1],'utf8');process.exit(s.includes('\\\\u5DF2\\\\u64A4\\\\u56FE')?0:1)" "$S/engine.js" \
  || { echo "LEAK-MISS: the 已撤图 manifest string (escaped form) is not in the shipped engine face"; exit 1; }
node -e "const s=require('fs').readFileSync(process.argv[1],'utf8');process.exit(s.includes('\\\\u5DF2\\\\u64A4\\\\u56FE')?0:1)" "$S/bundle.js" \
  || { echo "LEAK-MISS: the sc_drill 已撤图 guidance line (escaped form) is not in the minified bundle.js"; exit 1; }
echo "OK: the carried faces + the 0.2.65 image manifest are in the shipped JS"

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
