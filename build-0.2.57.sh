#!/usr/bin/env bash
# build-0.2.57.sh — package the 0.2.57 dist: THE SC PANEL FIX (owner 2026-12-06).
# 0.2.56 shipped the sc panel entry but it never rendered: the entry read the
# projection through a `useProjection` prop that the header-utilities slot does
# NOT supply (its owner is the empty ConversationHeaderActionOwnerProps; that
# hook is a composer/input-context seat — the host's own dsh-client-ui-goal
# uses the sessions service's projection face instead). 0.2.57 reads the host
# projection 'supercompress.sc' through ctx.sessions.binding(id).session.
# projections.faceOf('supercompress.sc') (a HostObservable, wired into React
# with useSyncExternalStore) and declares the sessions service on the module.
# Pure shell — the Go daemon is UNCHANGED, so the scd binaries are REUSED
# from the 0.2.56 base (which already carries the classicZod fix).
set -euo pipefail
DIST=/root/workspace/dsh-supercompress-dist
DEV=/root/workspace/dsh-supercompress/shell
STG=$DIST/.staging
V=dsh-supercompress-0.2.57
BASE55="$STG/dsh-supercompress-0.2.56-full-linux-x64.tar.gz"
[ -f "$BASE55" ] || { echo "MISSING the 0.2.56 base tarball $BASE55"; exit 1; }

# the runtime shell closure (the 0.2.56 closure — the sc panel fix is shell-only,
# no new shell modules)
SHELL_JS="bundle.js cache-keeper.js compaction.js engine-bare.js engine-core.js \
engine-region.js engine.js handoff-gen.js host-base.js host-session.js ipc.js \
llm-guard.js llm-one-shot.js page-llm.js preclean.js predigest.js \
summarize-ledger.js tagger.js tiering.js turn-persist.js"

# ── 0. extract the 0.2.56 base (the dist-only files + the scd binary) ─────────
B="$STG/base-0.2.56"
rm -rf "$B"; mkdir -p "$B"
tar -xzf "$BASE55" -C "$B"
B="$B/dsh-supercompress-0.2.56"
[ -f "$B/pick-daemon.js" ] || { echo "missing the 0.2.56 base dist-only files"; exit 1; }
echo "base: the 0.2.56 dist-only files + the scd binary ($B)"

# ── 1. the FULL staging: dev source (with the sc panel) + dist-only files ─────
S="$STG/$V-full"
rm -rf "$S"
mkdir -p "$S/client" "$S/docs" "$S/locale" "$S/bin"
for f in $SHELL_JS; do cp "$DEV/$f" "$S/$f"; done
cp "$DEV/client/client.js" "$S/client/"
cp "$DEV/docs/DETAIL.md" "$DEV/docs/DETAIL.zh.md" "$S/docs/" 2>/dev/null || true
cp "$DEV/locale/en.json" "$DEV/locale/zh.json" "$S/locale/"
cp "$DEV/icon.svg" "$S/" 2>/dev/null || true
# the dist-only files from the 0.2.56 base
cp "$B/pick-daemon.js" "$B/LICENSE" "$S/"
cp "$DIST/README.md" "$S/README.md"
cp "$B/EULA.md" "$S/EULA.md" 2>/dev/null || true
# the scd binary (REUSED from the 0.2.56 base — shell-only change, no Go change)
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

# ── 4. package.json: 0.2.57 + the engines.dsh gate + the sc-panel dsh.client
python3 - "$S/package.json" "$B/package.json" <<'PY'
import json, sys
sp, bp = sys.argv[1], sys.argv[2]
d = json.load(open(bp))
d["version"] = "0.2.57"
d["files"] = d.get("files") or []
d["engines"] = { "dsh": ">=0.2.2-rc.5" }   # FULL: the rc.5+ host generation
# The sc-panel entry (owner 2026-12-06 root-cause fix): the client module must
# be INJECTED into the slot-owner package (the host packages that register
# conversation-header entries all list dsh-client-ui-conversation) and into
# dsh-api-session-controller (the source of the ctx `sessions` service whose
# projection face the entry reads). The 0.2.56 package.json had neither, so
# the registration never reached the conversation slot tree.
cl = d.setdefault("dsh", {}).setdefault("client", {})
inj = cl.setdefault("inject", [])
for pkg in ("@deepseek-ai/dsh-client-ui-conversation", "@deepseek-ai/dsh-api-session-controller"):
    if pkg not in inj:
        inj.append(pkg)
json.dump(d, open(sp, "w"), indent=2); open(sp, "a").write("\n")
print("FULL package.json: 0.2.57, engines.dsh >=0.2.2-rc.5, dsh.client.inject =+", inj[-2:])
PY

# ── 5. release.json: the 0.2.57 provenance (the sc panel)
python3 - "$S/release.json" "$B/release.json" <<'PY'
import json, sys
sp, bp = sys.argv[1], sys.argv[2]
d = json.load(open(bp))
d["version"] = "0.2.57"; d["variant"] = "full"; d["engines_dsh"] = ">=0.2.2-rc.5"
d["source"]["commit"] = "the 0.2.57 dev-tree HEAD: THE SC PANEL FIX (owner 2026-12-06): the sc panel entry (shipped in 0.2.56) never rendered — two root causes found against the host's own packages. (1) The client module was NOT injected into @deepseek-ai/dsh-client-ui-conversation (the slot owner of conversation.session.header.utilities) or into @deepseek-ai/dsh-api-session-controller — every host package that registers conversation-header entries (dsh-client-ui-schedule, dsh-client-ui-goal, dsh-client-ui-subagent) lists both in dsh.client.inject; 0.2.57 adds both. (2) The entry read the projection through a useProjection PROP that the header-utilities slot does not supply (its owner is the empty ConversationHeaderActionOwnerProps — that hook is a composer/input-context seat); 0.2.57 reads the host projection 'supercompress.sc' through ctx.sessions.binding(id).session.projections.faceOf('supercompress.sc') (a HostObservable, wired into React with useSyncExternalStore — the host's own dsh-client-ui-goal pattern), declares the sessions service on the module, and aligns the registration metadata to the host convention (id + order). Pure shell: the Go daemon is UNCHANGED, the scd binaries are REUSED from 0.2.56 (which already carries the classicZod fix)."
d["source"]["dirty"] = True
d["source"]["note"] = ("0.2.57 = THE SC PANEL FIX (owner 2026-12-06): the sc panel entry (shipped in 0.2.56) never rendered. Root causes against the host's own packages: (1) the client module was not injected into the slot-owner package @deepseek-ai/dsh-client-ui-conversation nor into @deepseek-ai/dsh-api-session-controller (every host package that registers conversation-header entries lists both in dsh.client.inject) — 0.2.57 adds both; (2) the entry read the projection through a useProjection prop the header-utilities slot does not supply (its owner is the empty ConversationHeaderActionOwnerProps) — 0.2.57 reads the host projection 'supercompress.sc' through the sessions service's projection face (a HostObservable, useSyncExternalStore — the dsh-client-ui-goal pattern) and aligns the registration metadata (id + order). Pure shell: the Go daemon is UNCHANGED, the scd binaries are REUSED from 0.2.56 (which already carries the classicZod fix).")
dom = d.setdefault("dist_only_modifications", [])
dom.append("0.2.57: THE SC PANEL FIX (owner 2026-12-06) — the sc panel entry shipped in 0.2.56 never rendered: (1) the client module was not injected into the slot-owner @deepseek-ai/dsh-client-ui-conversation nor into @deepseek-ai/dsh-api-session-controller (every host package that registers conversation-header entries lists both in dsh.client.inject) — now added to the 0.2.57 package.json; (2) the entry read the host projection through a useProjection PROP that conversation.session.header.utilities does not supply (the empty ConversationHeaderActionOwnerProps) — now read through the sessions service's projection face (a HostObservable, useSyncExternalStore, the dsh-client-ui-goal pattern) + the sessions service declared on the module + the registration metadata aligned to the host convention (id + order). SHELL-ONLY — the Go daemon is UNCHANGED, the scd binaries are REUSED from 0.2.56 (the classicZod fix).")
json.dump(d, open(sp, "w"), indent=2); open(sp, "a").write("\n")
print("FULL release.json: 0.2.57 provenance (the sc panel)")
PY

# ── 5.5. the CLOSED BUILD (0.2.40+): bundle + engine minified IN PLACE ───────
node "$DEV/../scripts/obfuscate.mjs" "$S"
grep -q "closed build" "$S/bundle.js" || { echo "MISSING the closed-build banner in the minified bundle.js"; exit 1; }
[ ! -f "$S/preclean.js" ] || { echo "the inlined source modules must be deleted (the closed build)"; exit 1; }

# ── 6. verify the sc panel is in the shipped JS (the projection + the entry)
grep -q "supercompress.sc" "$S/bundle.js" || { echo "LEAK-MISS: the sc projection key is not in the minified bundle.js"; exit 1; }
grep -q "conversation.session.header.utilities" "$S/client/client.js" || { echo "LEAK-MISS: the sc panel registration is not in the client.js"; exit 1; }
# the 0.2.57 fix: the entry reads the projection face (no useProjection prop)
grep -q "useSyncExternalStore" "$S/client/client.js" || { echo "LEAK-MISS: the projection-face read is not in the client.js"; exit 1; }
grep -q "faceOf" "$S/client/client.js" || { echo "LEAK-MISS: the projection faceOf is not in the client.js"; exit 1; }
grep -q '"sessions"' "$S/client/client.js" || { echo "LEAK-MISS: the sessions service is not declared on the module"; exit 1; }
# the 0.2.57 fix: the client module is injected into the slot-owner + the sessions package
grep -q "dsh-client-ui-conversation" "$S/package.json" || { echo "LEAK-MISS: dsh-client-ui-conversation is not in dsh.client.inject"; exit 1; }
grep -q "dsh-api-session-controller" "$S/package.json" || { echo "LEAK-MISS: dsh-api-session-controller is not in dsh.client.inject"; exit 1; }
echo "OK: the sc panel (the projection + the entry + the 0.2.57 injection/face fix) is in the shipped JS"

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
