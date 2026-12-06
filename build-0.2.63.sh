#!/usr/bin/env bash
#!/usr/bin/env bash
# build-0.2.63.sh — package the 0.2.63 dist: THE EVICT-SPAN IMAGE MANIFEST
# (the 逐出腿 image blind spot fix, the remote b7612d0 merged into the
# 0.2.56..0.2.59 panel line, owner 2026-12-06 "上游有新提交,请检查")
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
V=dsh-supercompress-0.2.63
BASE="$STG/dsh-supercompress-0.2.61-full-linux-x64.tar.gz"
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
B="$B/dsh-supercompress-0.2.61"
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
# the scd binary (REUSED from the 0.2.59 base — the image manifest is
# shell-only, the Go daemon is UNCHANGED)
cp "$B/bin/scd" "$S/bin/scd" && chmod 755 "$S/bin/scd"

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

# ── 4. package.json: 0.2.63 + the engines.dsh gate + the panel injects
python3 - "$S/package.json" "$B/package.json" <<'PY'
import json, sys
sp, bp = sys.argv[1], sys.argv[2]
d = json.load(open(bp))
d["version"] = "0.2.63"
d["files"] = d.get("files") or []
d["engines"] = { "dsh": ">=0.2.2-rc.5" }
cl = d.setdefault("dsh", {}).setdefault("client", {})
inj = cl.setdefault("inject", [])
for pkg in ("@deepseek-ai/dsh-client-ui-conversation", "@deepseek-ai/dsh-api-session-controller"):
    if pkg not in inj:
        inj.append(pkg)
json.dump(d, open(sp, "w"), indent=2); open(sp, "a").write("\n")
print("FULL package.json: 0.2.63, engines.dsh >=0.2.2-rc.5, the 2 owner injects present")
PY

# ── 5. release.json: the 0.2.63 provenance (the image manifest)
python3 - "$S/release.json" "$B/release.json" <<'PY'
import json, sys
sp, bp = sys.argv[1], sys.argv[2]
d = json.load(open(bp))
d["version"] = "0.2.63"; d["variant"] = "full"; d["engines_dsh"] = ">=0.2.2-rc.5"
d["source"]["commit"] = "the 0.2.63 dev-tree HEAD (b12215f): THE EVICT-SPAN IMAGE MANIFEST (owner 2026-12-06 图片随产随撤: the remote b7612d0 merged into the 0.2.56..0.2.59 panel line). The P1/P2 evict seam cleared the span's TEXT segments but the evicted turns' image ATTACHMENT SLOTS lingered in the rolling context (the session-068d4e2e double 400 'Image count 6 exceeds limit 5 per request'). The backfill now replaces the shadowed span's slots with a one-line deduped MANIFEST (attachmentIds, first-seen order, 8-id cap + 共 N; the attachment store keeps them re-fetchable so the model learns what picture content the span held and how to recall it). 0-LLM, deterministic; fail-soft: no image slots in the span -> no line (the stub stays the 0.2.59 shape). The sc_drill guidance gains the matching one-line. Pure shell: the Go daemon is UNCHANGED, the scd binaries are REUSED from 0.2.59."
d["source"]["dirty"] = False
d["source"]["note"] = ("0.2.63 = THE EVICT-SPAN IMAGE MANIFEST (owner 2026-12-06, remote b7612d0 merged): the evicted span's image slots withdraw into a one-line deduped manifest (the 逐出腿 image blind spot — the session-068d4e2e double 400). SHELL-ONLY — the Go daemon is UNCHANGED, the scd binaries are REUSED from 0.2.59.")
dom = d.setdefault("dist_only_modifications", [])
dom.append("0.2.63: THE EVICT-SPAN IMAGE MANIFEST (owner 2026-12-06 图片随产随撤: the sc 逐出腿 image blind spot, remote b7612d0 merged into the 0.2.56..0.2.59 panel line) — the evicted span's image attachment slots withdraw into a one-line deduped manifest in the P1/P2 evict stub (the backfill replaces the shadowed span's slots; attachmentIds deduped + first-seen order + 8-id cap + 共 N; the attachment store keeps them re-fetchable — the model learns what picture content the span held and how to recall it instead of the slots silently re-accumulating the image window). The sc_drill guidance gains the matching one-line. 0-LLM, deterministic; fail-soft: no image slots in the span -> no line (the stub stays the 0.2.59 shape). SHELL-ONLY — the Go daemon is UNCHANGED, the scd binaries are REUSED from 0.2.59.")
json.dump(d, open(sp, "w"), indent=2); open(sp, "a").write("\n")
print("FULL release.json: 0.2.63 provenance (the image manifest)")
PY

# ── 5.4. the zod staging step (0.2.62+, the obfuscate now BUNDLES zod ──
#     (the 0.2.61 phone activation fix: the dshgo seat ESM chain never reaches
#     the host node_modules, so the external-zod import broke the plugin import).
#     Make zod resolvable at build time from the dev tree's shell/node_modules
#     (b12215f devDep), copy it into the staging BEFORE the obfuscate, and
#     drop the node_modules dir BEFORE the tarball ─ the inlined zod must
#     not ship as a node_modules dir.
mkdir -p "$S/node_modules"
cp -r "$DEV/../node_modules/zod" "$S/node_modules/zod"
echo "zod staged into $S/node_modules (the closed build inlines it)"

# ── 5.5. the CLOSED BUILD (0.2.40+): bundle + engine minified IN PLACE ───────
node "$DEV/../scripts/obfuscate.mjs" "$S"
grep -q "closed build" "$S/bundle.js" || { echo "MISSING the closed-build banner in the minified bundle.js"; exit 1; }
[ ! -f "$S/preclean.js" ] || { echo "the inlined source modules must be deleted (the closed build)"; exit 1; }

# ── 6. verify the carried faces + the new image manifest ──────────────────────
grep -q "supercompress.sc" "$S/bundle.js" || { echo "LEAK-MISS: the sc projection key is not in the minified bundle.js"; exit 1; }
grep -q "supercompress.ledger" "$S/bundle.js" || { echo "LEAK-MISS: the ledger projection key is not in the minified bundle.js"; exit 1; }
grep -q "sc-ledger" "$S/client/client.js" || { echo "LEAK-MISS: the ledger entry id is not in the client.js"; exit 1; }
grep -q "useHostFace" "$S/client/client.js" || { echo "LEAK-MISS: the shared useHostFace hook is not in the client.js"; exit 1; }
grep -q "dsh-client-ui-conversation" "$S/package.json" || { echo "LEAK-MISS: the owner inject is not in package.json"; exit 1; }
# the 0.2.63 image manifest: esbuild's minify escapes non-ASCII to UPPER-case
# \uXXXX (charset: ascii default) — grep the escaped form, not the literal
# (已撤图 = \u5DF2\u64A4\u56FE; the manifest line lives in the inlined engine face)
node -e "const s=require('fs').readFileSync(process.argv[1],'utf8');process.exit(s.includes('\\\\u5DF2\\\\u64A4\\\\u56FE')?0:1)" "$S/engine.js" \
  || { echo "LEAK-MISS: the 已撤图 manifest string (escaped form) is not in the shipped engine face"; exit 1; }
node -e "const s=require('fs').readFileSync(process.argv[1],'utf8');process.exit(s.includes('\\\\u5DF2\\\\u64A4\\\\u56FE')?0:1)" "$S/bundle.js" \
  || { echo "LEAK-MISS: the sc_drill 已撤图 guidance line (escaped form) is not in the minified bundle.js"; exit 1; }
echo "OK: the carried faces + the 0.2.63 image manifest are in the shipped JS"

# the inlined zod must not ship as a node_modules dir (drop the staging copy)
rm -rf "$S/node_modules"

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
