#!/usr/bin/env bash
#!/usr/bin/env bash
# build-0.2.59.sh — package the 0.2.59 dist: THE LEDGER PANEL (owner 2026-12-06)
#
# THE 0.2.58 FINDING (why the sc entry was silent — NOT a registration bug):
#   the owner's 0.2.58 console markers showed `sc entry rendered {sessionId,
#   hasFace: true, hasData: false}` on refresh — the host renders the entry
#   and the face exists, but the face's snapshot is null. Root cause: a
#   fresh client-UI store has NO checkpointed projection state for
#   supercompress.sc; the sc projection's state stays at init() (all zeros,
#   calls: 0) until a new assistant/message lands. An existing session's
#   totals are NOT backfilled into a fresh store — so a brand-new session
#   shows no strip at all, and an old session shows "no data" until its
#   first new turn.
#
# THE 0.2.59 CHANGE (the ledger panel port, owner 2026-12-06):
#   - a second host projection 'supercompress.ledger' (bundle.js): the 起居郎
#     (scd) data-plane ledger for the session — the summary (segment totals +
#     the P0/P1/P2 tier split + the P1 sidecar count + the compact
#     generation/seals + the pre40 count + the store size) + the recent
#     segments + the recent pre40 LLM digests. It READS THE STORE FILES
#     DIRECTLY (readLedgerSnapshot, read-only + fail-soft, mirroring the
#     dshgo ledger package's readLedger) at the first events until data
#     appears + every compaction/start. No backfill gap: a resumed session's
#     ledger is present at load.
#   - a second header entry LedgerPanelEntry (client.js): the ledger
#     browse panel (the dshgo panel's render model: the keyValue summary +
#     two bounded text blocks, read-only — no action buttons, parity).
#   - the shared useHostFace hook (the host projection face -> React via
#     useSyncExternalStore; both entries use it); the 0.2.58 diagnostic
#     console markers are REMOVED (the finding is recorded here).
#   Pure shell: the Go daemon is UNCHANGED, the scd binaries are REUSED
#   from the 0.2.58 base.
set -euo pipefail
DIST=/root/workspace/dsh-supercompress-dist
DEV=/root/workspace/dsh-supercompress/shell
STG=$DIST/.staging
V=dsh-supercompress-0.2.59
BASE55="$STG/dsh-supercompress-0.2.58-full-linux-x64.tar.gz"
[ -f "$BASE55" ] || { echo "MISSING the 0.2.58 base tarball $BASE55"; exit 1; }

# the runtime shell closure (the 0.2.58 closure — the ledger panel is shell-only,
# no new shell modules)
SHELL_JS="bundle.js cache-keeper.js compaction.js engine-bare.js engine-core.js \
engine-region.js engine.js handoff-gen.js host-base.js host-session.js ipc.js \
llm-guard.js llm-one-shot.js page-llm.js preclean.js predigest.js \
summarize-ledger.js tagger.js tiering.js turn-persist.js"

# ── 0. extract the 0.2.58 base (the dist-only files + the scd binary) ─────────
B="$STG/base-0.2.58"
rm -rf "$B"; mkdir -p "$B"
tar -xzf "$BASE55" -C "$B"
B="$B/dsh-supercompress-0.2.58"
[ -f "$B/pick-daemon.js" ] || { echo "missing the 0.2.58 base dist-only files"; exit 1; }
echo "base: the 0.2.58 dist-only files + the scd binary ($B)"

# ── 1. the FULL staging: dev source (with the sc panel) + dist-only files ─────
S="$STG/$V-full"
rm -rf "$S"
mkdir -p "$S/client" "$S/docs" "$S/locale" "$S/bin"
for f in $SHELL_JS; do cp "$DEV/$f" "$S/$f"; done
cp "$DEV/client/client.js" "$S/client/"
cp "$DEV/docs/DETAIL.md" "$DEV/docs/DETAIL.zh.md" "$S/docs/" 2>/dev/null || true
cp "$DEV/locale/en.json" "$DEV/locale/zh.json" "$S/locale/"
cp "$DEV/icon.svg" "$S/" 2>/dev/null || true
# the dist-only files from the 0.2.58 base
cp "$B/pick-daemon.js" "$B/LICENSE" "$S/"
cp "$DIST/README.md" "$S/README.md"
cp "$B/EULA.md" "$S/EULA.md" 2>/dev/null || true
# the scd binary (REUSED from the 0.2.58 base — shell-only change, no Go change)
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

# ── 4. package.json: 0.2.59 + the engines.dsh gate + the sc-panel dsh.client
python3 - "$S/package.json" "$B/package.json" <<'PY'
import json, sys
sp, bp = sys.argv[1], sys.argv[2]
d = json.load(open(bp))
d["version"] = "0.2.59"
d["files"] = d.get("files") or []
d["engines"] = { "dsh": ">=0.2.2-rc.5" }   # FULL: the rc.5+ host generation
# The sc-panel entry (owner 2026-12-06 root-cause fix): the client module must
# be INJECTED into the slot-owner package (the host packages that register
# conversation-header entries all list dsh-client-ui-conversation) and into
# dsh-api-session-controller (the source of the ctx `sessions` service whose
# projection face the entry reads). The 0.2.58 base's package.json already has both,
# the registration never reached the conversation slot tree.
cl = d.setdefault("dsh", {}).setdefault("client", {})
inj = cl.setdefault("inject", [])
for pkg in ("@deepseek-ai/dsh-client-ui-conversation", "@deepseek-ai/dsh-api-session-controller"):
    if pkg not in inj:
        inj.append(pkg)
json.dump(d, open(sp, "w"), indent=2); open(sp, "a").write("\n")
print("FULL package.json: 0.2.59, engines.dsh >=0.2.2-rc.5, dsh.client.inject =+", inj[-2:])
PY

# ── 5. release.json: the 0.2.59 provenance (the ledger panel)
python3 - "$S/release.json" "$B/release.json" <<'PY'
import json, sys
sp, bp = sys.argv[1], sys.argv[2]
d = json.load(open(bp))
d["version"] = "0.2.59"; d["variant"] = "full"; d["engines_dsh"] = ">=0.2.2-rc.5"
d["source"]["commit"] = "the 0.2.59 dev-tree HEAD: THE LEDGER PANEL (owner 2026-12-06). The 0.2.58 console markers settled the sc panel question: sc entry rendered {sessionId, hasFace: true, hasData: false} — the host renders the entry + the face exists, but a fresh client-UI store has NO checkpointed projection state (the sc projection's totals are event-folds that only accumulate from NEW assistant/message events, so an old session shows no data until its first new turn; a brand-new session shows nothing yet). 0.2.59 ports the dshgo LEDGER panel to web: a second host projection 'supercompress.ledger' (bundle.js) reads the 起居郎 scd data-plane store files directly (readLedgerSnapshot — the summary: segment totals + P0/P1/P2 tiers + P1 sidecars + compact generation/seals + pre40 + store size; the recent segments; the recent pre40 LLM digests — read-only + fail-soft, mirroring the dshgo ledger package; refresh at first events until data appears + every compaction/start) + a second header entry LedgerPanelEntry (client.js, the dshgo render model: keyValue summary + two bounded text blocks, read-only) + the shared useHostFace hook; the 0.2.58 diagnostic console markers are REMOVED. Pure shell: the Go daemon is UNCHANGED, the scd binaries are REUSED from 0.2.58."
d["source"]["dirty"] = True
d["source"]["note"] = ("0.2.59 = THE LEDGER PANEL (owner 2026-12-06): the dshgo 账本 panel ported to web. 0.2.58's console markers showed the sc entry RENDERED (hasFace: true, hasData: false) — the sc projection's totals only fold from NEW events, so an old session shows nothing until its first new turn; the ledger panel has NO such gap (it reads the scd store files directly at load + on every compaction/start). The 0.2.58 diagnostic markers are removed. SHELL-ONLY — the Go daemon is UNCHANGED, the scd binaries are REUSED from 0.2.58.")
dom = d.setdefault("dist_only_modifications", [])
dom.append("0.2.59: THE LEDGER PANEL (owner 2026-12-06, ported from the dshgo 账本 panel 0.1.2) — a second host projection 'supercompress.ledger' (bundle.js readLedgerSnapshot reads the scd data-plane store files directly: the summary + the recent segments + the recent pre40 LLM digests, read-only + fail-soft; refresh at first events until data appears + every compaction/start) + a second header entry LedgerPanelEntry (client.js, the dshgo render model: keyValue summary + two bounded text blocks, read-only — no action buttons) + the shared useHostFace hook (host projection face -> React via useSyncExternalStore); the 0.2.58 diagnostic console markers are REMOVED (the 0.2.58 finding: the sc entry was rendered all along — hasFace: true, hasData: false — a fresh client-UI store has no checkpointed sc state, and the sc totals only fold from NEW events). SHELL-ONLY — the Go daemon is UNCHANGED, the scd binaries are REUSED from 0.2.58.")
json.dump(d, open(sp, "w"), indent=2); open(sp, "a").write("\n")
print("FULL release.json: 0.2.59 provenance (the ledger panel)")
PY

# ── 5.5. the CLOSED BUILD (0.2.40+): bundle + engine minified IN PLACE ───────
node "$DEV/../scripts/obfuscate.mjs" "$S"
grep -q "closed build" "$S/bundle.js" || { echo "MISSING the closed-build banner in the minified bundle.js"; exit 1; }
[ ! -f "$S/preclean.js" ] || { echo "the inlined source modules must be deleted (the closed build)"; exit 1; }

# ── 6. verify the sc + ledger panels are in the shipped JS (projections + entries)
grep -q "supercompress.sc" "$S/bundle.js" || { echo "LEAK-MISS: the sc projection key is not in the minified bundle.js"; exit 1; }
grep -q "supercompress.ledger" "$S/bundle.js" || { echo "LEAK-MISS: the ledger projection key is not in the minified bundle.js"; exit 1; }
grep -q "DSHSC_STORE_DIR" "$S/bundle.js" || { echo "LEAK-MISS: the ledger store-dir env knob is not in the minified bundle.js"; exit 1; }
grep -q "conversation.session.header.utilities" "$S/client/client.js" || { echo "LEAK-MISS: the panel registrations are not in the client.js"; exit 1; }
grep -q "sc-ledger" "$S/client/client.js" || { echo "LEAK-MISS: the ledger entry id is not in the client.js"; exit 1; }
grep -q "ledgerProjection" "$S/client/client.js" || { echo "LEAK-MISS: the ledger face injection is not in the client.js"; exit 1; }
# the 0.2.59 shared hook: both entries read the host projection faces
grep -q "useHostFace" "$S/client/client.js" || { echo "LEAK-MISS: the shared useHostFace hook is not in the client.js"; exit 1; }
grep -q "useSyncExternalStore" "$S/client/client.js" || { echo "LEAK-MISS: the projection-face read is not in the client.js"; exit 1; }
grep -q '"sessions"' "$S/client/client.js" || { echo "LEAK-MISS: the sessions service is not declared on the module"; exit 1; }
# the 0.2.58 diagnostic markers are REMOVED (0.2.59 finding recorded in release.json)
if grep -q "sc entry rendered" "$S/client/client.js"; then echo "STALE: the 0.2.58 mount marker is still in the client.js"; exit 1; fi
if grep -q "sc panel effect running" "$S/client/client.js"; then echo "STALE: the 0.2.58 effect marker is still in the client.js"; exit 1; fi
# the client module is injected into the slot-owner + the sessions package
grep -q "dsh-client-ui-conversation" "$S/package.json" || { echo "LEAK-MISS: dsh-client-ui-conversation is not in dsh.client.inject"; exit 1; }
grep -q "dsh-api-session-controller" "$S/package.json" || { echo "LEAK-MISS: dsh-api-session-controller is not in dsh.client.inject"; exit 1; }
echo "OK: the sc + ledger panels (the 2 projections + the 2 entries + the injection/face) are in the shipped JS"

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
