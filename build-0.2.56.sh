#!/usr/bin/env bash
# build-0.2.56.sh — package the 0.2.56 dist: THE SC PANEL (owner 2026-12-05).
# The dshgo sc panel replicated to the web: the compression-status entry in the
# session header's utilities list (conversation.session.header.utilities), the
# host projection 'supercompress.sc' (bundle.js) folding session events
# (assistant/message usage + compaction/start) into the totals, read by the
# client via useProjection. Pure shell — the Go daemon is UNCHANGED, so the
# scd binaries are REUSED from the 0.2.55 base.
set -euo pipefail
DIST=/root/workspace/dsh-supercompress-dist
DEV=/root/workspace/dsh-supercompress/shell
STG=$DIST/.staging
V=dsh-supercompress-0.2.56
BASE55="$STG/dsh-supercompress-0.2.55-full-linux-x64.tar.gz"
[ -f "$BASE55" ] || { echo "MISSING the 0.2.55 base tarball $BASE55"; exit 1; }

# the runtime shell closure (the 0.2.55 closure — the sc panel is shell-only,
# no new shell modules)
SHELL_JS="bundle.js cache-keeper.js compaction.js engine-bare.js engine-core.js \
engine-region.js engine.js handoff-gen.js host-base.js host-session.js ipc.js \
llm-guard.js llm-one-shot.js page-llm.js preclean.js predigest.js \
summarize-ledger.js tagger.js tiering.js turn-persist.js"

# ── 0. extract the 0.2.55 base (the dist-only files + the scd binary) ─────────
B="$STG/base-0.2.55"
rm -rf "$B"; mkdir -p "$B"
tar -xzf "$BASE55" -C "$B"
B="$B/dsh-supercompress-0.2.55"
[ -f "$B/pick-daemon.js" ] || { echo "missing the 0.2.55 base dist-only files"; exit 1; }
echo "base: the 0.2.55 dist-only files + the scd binary ($B)"

# ── 1. the FULL staging: dev source (with the sc panel) + dist-only files ─────
S="$STG/$V-full"
rm -rf "$S"
mkdir -p "$S/client" "$S/docs" "$S/locale" "$S/bin"
for f in $SHELL_JS; do cp "$DEV/$f" "$S/$f"; done
cp "$DEV/client/client.js" "$S/client/"
cp "$DEV/docs/DETAIL.md" "$DEV/docs/DETAIL.zh.md" "$S/docs/" 2>/dev/null || true
cp "$DEV/locale/en.json" "$DEV/locale/zh.json" "$S/locale/"
cp "$DEV/icon.svg" "$S/" 2>/dev/null || true
# the dist-only files from the 0.2.55 base
cp "$B/pick-daemon.js" "$B/LICENSE" "$S/"
cp "$DIST/README.md" "$S/README.md"
cp "$B/EULA.md" "$S/EULA.md" 2>/dev/null || true
# the scd binary (REUSED from the 0.2.55 base — shell-only change, no Go change)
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

# ── 4. package.json: 0.2.56 + the engines.dsh gate
python3 - "$S/package.json" "$B/package.json" <<'PY'
import json, sys
sp, bp = sys.argv[1], sys.argv[2]
d = json.load(open(bp))
d["version"] = "0.2.56"
d["files"] = d.get("files") or []
d["engines"] = { "dsh": ">=0.2.2-rc.5" }   # FULL: the rc.5+ host generation
json.dump(d, open(sp, "w"), indent=2); open(sp, "a").write("\n")
print("FULL package.json: 0.2.56, engines.dsh >=0.2.2-rc.5")
PY

# ── 5. release.json: the 0.2.56 provenance (the sc panel)
python3 - "$S/release.json" "$B/release.json" <<'PY'
import json, sys
sp, bp = sys.argv[1], sys.argv[2]
d = json.load(open(bp))
d["version"] = "0.2.56"; d["variant"] = "full"; d["engines_dsh"] = ">=0.2.2-rc.5"
d["source"]["commit"] = "the 0.2.56 dev-tree HEAD: THE SC PANEL (owner 2026-12-05): the dshgo sc panel replicated to the web — the compression-status entry in the session header's utilities list (conversation.session.header.utilities), the host projection 'supercompress.sc' (bundle.js) folding session events (assistant/message usage + compaction/start) into the totals, read by the client via useProjection. Pure shell: the Go daemon is UNCHANGED, the scd binaries are REUSED from 0.2.55."
d["source"]["dirty"] = True
d["source"]["note"] = ("0.2.56 = THE SC PANEL (owner 2026-12-05): the dshgo sc panel replicated to the web. The session totals (compacts + tokens + the cache-hit breakdown) are folded by the host projection 'supercompress.sc' (bundle.js) and exposed to the web client via useProjection — the host is the ONLY computation site. The entry button sits in conversation.session.header.utilities (the right-aligned utilities list, additive); clicking it toggles an inline popover (absolute-positioned, no document.body append) with the full breakdown + the copy / compact-now actions. Pure shell: the Go daemon is UNCHANGED, the scd binaries are REUSED from 0.2.55.")
dom = d.setdefault("dist_only_modifications", [])
dom.append("0.2.56: THE SC PANEL (owner 2026-12-05) — the dshgo sc panel replicated to the web. The host projection 'supercompress.sc' (bundle.js) folds session events (assistant/message usage + compaction/start) into the totals; the client reads it via useProjection + renders the entry in conversation.session.header.utilities + the copy / compact-now actions. SHELL-ONLY — the Go daemon is UNCHANGED, the scd binaries are REUSED from 0.2.55.")
json.dump(d, open(sp, "w"), indent=2); open(sp, "a").write("\n")
print("FULL release.json: 0.2.56 provenance (the sc panel)")
PY

# ── 5.5. the CLOSED BUILD (0.2.40+): bundle + engine minified IN PLACE ───────
node "$DEV/../scripts/obfuscate.mjs" "$S"
grep -q "closed build" "$S/bundle.js" || { echo "MISSING the closed-build banner in the minified bundle.js"; exit 1; }
[ ! -f "$S/preclean.js" ] || { echo "the inlined source modules must be deleted (the closed build)"; exit 1; }

# ── 6. verify the sc panel is in the shipped JS (the projection + the entry)
grep -q "supercompress.sc" "$S/bundle.js" || { echo "LEAK-MISS: the sc projection key is not in the minified bundle.js"; exit 1; }
grep -q "conversation.session.header.utilities" "$S/client/client.js" || { echo "LEAK-MISS: the sc panel registration is not in the client.js"; exit 1; }
echo "OK: the sc panel (the projection + the entry) is in the shipped JS"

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
