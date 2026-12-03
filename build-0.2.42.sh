#!/usr/bin/env bash
# build-0.2.42.sh — package the 0.2.42 dist: 复盘 round-2（text 腿歧义对齐 + route-d 门 + drill digest_ref 字段；Go 有改动，重建二进制）。
# The two safety-invariant switches (enableCompaction = the 写前压 P0 gate,
# enableCompactLedger = the sc_drill compact-ledger recall) are PINNED ON:
# the P0 durable write + the compact ledger now run unconditionally — a toggle
# that could disable either was a liability, not a knob (the owner switch
# audit: "还有那些开关基本没必要开关控制的"). The dead live-ledger
# instruction face (enableLedger) was already retired from bundle.js in the
# same audit round. SHELL-ONLY — the Go daemon is UNCHANGED, so the 4 scd
# binaries are REUSED from 0.2.17 (as 0.2.20-0.2.27); 0.2.28 adds ONLY the
# 9 main tarballs (the new shell JS + client.js carry the retirement). The
# shipped JS also fixes the enableCompactLedger schema/read default mismatch
# (schema default true vs read fallback false — gone with the switch).
#
#   FULL    -> dsh-supercompress-0.2.25-full-<plat>.tar.gz    (rc.5+ host)
#   RC1HOST -> dsh-supercompress-0.2.25-rc1host-<plat>.tar.gz (the rc.1 phone host)
#   DSHGO   -> dsh-supercompress-0.2.27-dshgo-linux-arm64.tar.gz (the app-native
#              phone format: the rc1host base + the dshgo overlay + the tool
#              cards, built by the dev tree's scripts/build-dshgo.mjs)
# The top-level dir inside every tarball is unified as dsh-supercompress-0.2.25/
# (the variant marker lives in the ARCHIVE FILENAME only).
#
# BASE: 0.2.9 was built locally (never published to the releases branch, which
# is still at 0.2.7), so the dist-only base is the LOCAL 0.2.9 rc1host tarball
# in .staging — NOT fetched from the branch (a pinned-hash fetch would 404).
set -euo pipefail
DIST=/root/workspace/dsh-supercompress-dist
DISTDIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"   # the dist-repo root (the current README.md ships in the tarball)
DEV=/root/workspace/dsh-supercompress/shell
BIN=/root/workspace/build-0.2.42/scd            # NEW 0.2.42 scd binaries (the drill op digest_ref + the text-leg parity are Go — rebuilt at 7c7e46e)
STG=$DIST/.staging
V=dsh-supercompress-0.2.42
rm -rf "$STG/$V-full" "$STG/$V-rc1host"
rm -rf "$STG/$V"
rm -f  "$STG"/$V-*.tar.gz "$STG/SHA256SUMS.new"

# the runtime shell closure — UNCHANGED from 0.2.9 (the recall deletion is
# Go-daemon-only; the shell already retired the recall face earlier). The list
# is the 0.2.9 closure (rerank.js / recall-inject.js already dropped).
SHELL_JS="bundle.js cache-keeper.js compaction.js engine-bare.js engine-core.js \
engine-region.js engine.js handoff-gen.js host-base.js host-session.js ipc.js \
llm-guard.js llm-one-shot.js page-llm.js preclean.js predigest.js \
summarize-ledger.js tagger.js tiering.js turn-persist.js"

# 0.2.42+ INSTALL ORDER RULE (owner 2026-12-04: the 0.2.39 ENOENT locale
# error — the app's plugin scan hit the just-deleted old dir in the window
# between `rm -rf <old>` and `dsh plugin add <new>`): add the NEW dir FIRST
# (the profile symlink flips, the package resolves), verify the link, THEN
# rm the old dir. The orphan dir may also just stay until the next engine
# restart (the 0.2.7 conservative practice).

# ── 0. the 0.2.9 rc1host dist base (the dist-only files: pick-daemon.js /
#    LICENSE / README / the aligned cordis.patch.yml / package.json files list /
#    release.json) — the LOCAL 0.2.9 tarball (0.2.9 is not on the releases
#    branch, so no pinned-hash fetch; extract the local build) ─────────────────
BASE9="$STG/dsh-supercompress-0.2.9-rc1host-linux-arm64.tar.gz"
[ -f "$BASE9" ] || { echo "MISSING the local 0.2.9 base tarball $BASE9 (rebuild 0.2.9 first)"; exit 1; }
B="$STG/base-0.2.9-rc1host"
rm -rf "$B"; mkdir -p "$B"
tar -xzf "$BASE9" -C "$B"
B="$B/dsh-supercompress-0.2.9"
[ -f "$B/pick-daemon.js" ] || { echo "missing the 0.2.9 base dist-only files"; exit 1; }
echo "base: the local 0.2.9 rc1host dist-only files ($B)"

# ── 1. the FULL staging: dev source (the shell, unchanged from 0.2.9) + dist-only
#    files from the 0.2.9 base ────────────────────────────────────────────────
S=$STG/$V-full
mkdir -p "$S/client" "$S/docs" "$S/locale" "$S/bin"
for f in $SHELL_JS; do cp "$DEV/$f" "$S/$f"; done
cp "$DEV/client/client.js" "$S/client/"
cp "$DEV/docs/DETAIL.md" "$DEV/docs/DETAIL.zh.md" "$S/docs/"
cp "$DEV/locale/en.json" "$DEV/locale/zh.json" "$S/locale/"
cp "$DEV/icon.svg" "$S/" 2>/dev/null || true
cp "$B/pick-daemon.js" "$B/LICENSE" "$S/"
cp "$DISTDIR/README.md" "$S/README.md"   # the CURRENT dist-repo README (not the frozen 0.2.9 base one)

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
assert old in s, "the nvm schemastery block was not found in the FULL staging bundle.js"
s = s.replace(old, new, 1)
assert "/root/.nvm" not in s, "an nvm hardcode survived the probe patch"
open(p, "w", encoding="utf-8").write(s)
print("FULL bundle.js: applied the dist-only schemastery probe")
PY

# ── 3. the dist-only empty config (the FULL variant) ─────────────────────────
cat > "$S/cordis.patch.yml" <<'YML'
# dsh-supercompress 0.2.11 FULL (the local / rc.5+ host variant).
# The shipped mount row carries an EMPTY config ({}) — a fresh install starts
# from the bundle's schemastery schema defaults (the local host's hand-drawn
# card + its card-save layer are untouched).
- insert:
    - id: dsh-supercompress
      name: '@stennyc/dsh-supercompress'
      config: {}
YML

# ── 4. package.json: 0.2.10 + the engines.dsh gate (files list inherited) ────
python3 - "$S/package.json" "$B/package.json" <<'PY'
import json, sys
sp, bp = sys.argv[1], sys.argv[2]
d = json.load(open(bp))
d["version"] = "0.2.42"
d["files"] = d.get("files") or []
d["engines"] = { "dsh": ">=0.2.2-rc.5" }   # FULL: the rc.5+ host generation
json.dump(d, open(sp, "w"), indent=2); open(sp, "a").write("\n")
print("FULL package.json: 0.2.10, engines.dsh >=0.2.2-rc.5")
PY

# ── 5. release.json: the 0.2.10 full-variant provenance (the NEW binaries) ───
python3 - "$S/release.json" "$B/release.json" <<PY
import json, sys, hashlib
sp, bp = sys.argv[1], sys.argv[2]
d = json.load(open(bp))
d["version"] = "0.2.42"; d["variant"] = "full"; d["engines_dsh"] = ">=0.2.2-rc.5"
d["built_at"] = d.get("built_at", "2026-12-01")
d["source"]["commit"] = "7c7e46e (the 0.2.42 dev-tree HEAD: THE RETROSPECTIVE ROUND-2 — the full JS<->Go protocol key audit (clean after the 0.2.41 recall fix) + three residual findings: (1) the text-leg ambiguity parity (the text leg served the FIRST/oldest match on a shared landmark; the sibling legs serve the highest seq + note the ambiguity — the text leg now has the same parity); (2) the route-d gate (the directive fired for EVERY evicted P1/P2 row on a no-LLM host, including pre40-upgraded rows — it now fires only for the placeholder refs via the new drill-response digest_ref field, the same gate as the 0.2.41 stage reuse); (3) the test legs (the shared-landmark case + the drill digest_ref assertions). The 4 scd binaries are NEW.)"
d["source"]["dirty"] = False  # the shipped closure (SHELL_JS + client.js + docs + locale) is fully in 1bd1cab; the view.js label fix is now committed (1015bb9) + the 5 keepalive card-label rewording is in a4de16f
d["source"]["note"] = ("0.2.42 = THE RETROSPECTIVE ROUND-2 (owner 2026-12-04 继续找、扩大范围 — the full JS<->Go protocol key audit + three residual findings). The protocol surface (every op\u2019s request payload keys vs the Go Payload tags, every op\u2019s response keys vs the shell\u2019s reads, the nested ladder tags, the panel + ledger packages\u2019 protocol copies) was audited IN FULL: clean after the 0.2.41 recall fix. (1) THE TEXT-LEG AMBIGUITY PARITY — the sc_drill text leg served the FIRST match (the window\u2019s oldest row); a SHARED landmark (every checkpoint stub\u2019s identical head) silently served the OLDEST stub while the reference meant the newest. The sibling legs (the hash prefix, the seq tie) both serve the highest seq + note the ambiguity; the text leg now has the same parity (the highest-seq match, the ambiguous-landmark note, the c#N/sha16 advice). (2) THE ROUTE-D GATE — the route-d directive fired for EVERY evicted P1/P2 row on a no-LLM host, including rows the 40% face / the sc_digest back-fill already upgraded to a semantic pre40 digest (re-digest noise on a paid row). The drill response now carries the row\u2019s LIVE digest_ref; the directive fires only for the placeholder refs (the none / ready:landmark / absent set — the same gate as the 0.2.41 stage reuse). (3) THE TEST LEGS — the shared-landmark parity case (drill_test.go) + the drill digest_ref assertions (TestDaemonDistillDigestText: the pre40 row rides pre40, the undigested row rides the LIVE none — the ready:landmark marker lives at the render/manifest layer; the gate\u2019s exclusion set covers both). The 4 scd binaries are NEW (the drill op\u2019s digest_ref field is Go, at 7c7e46e). Inherits 0.2.41: the recall key alignment + the stage reuse gate + the live digest_ref + 0.2.40: the closed build (the obfuscated shell + the EULA) + 0.2.39: the ledger-awareness mandate + 0.2.38: the drill miss renders NO card + 0.2.37: the 8-probe lesson + 0.2.36: the sc_drill QUERY leg + 0.2.35: the t-name labels + 0.2.34: the Go waterlines + 0.2.33: the t90 flow + 0.2.32: the P0 t90 trigger + 0.2.31: the digest face fix + 0.2.30: the drill round-2 + 0.2.29: the drill trio + 0.2.28: the P0-switch retirement.")
bins = {}
for t in ["linux-amd64", "linux-arm64", "darwin-amd64", "darwin-arm64"]:
    p = "/root/workspace/build-0.2.42/scd/scd-" + t  # the NEW 0.2.42 scd set (the drill digest_ref + the text-leg parity are Go)
    bins["releases/scd-" + t] = "sha256:" + hashlib.sha256(open(p, "rb").read()).hexdigest()
d["binaries"] = bins
dom = d.setdefault("dist_only_modifications", [])
dom.append("0.2.42: THE RETROSPECTIVE ROUND-2 (owner 2026-12-04 继续找、扩大范围 — the full JS<->Go protocol key audit + three residual findings). The protocol surface (every op\u2019s request payload keys vs the Go Payload tags, the response keys vs the shell\u2019s reads, the nested ladder tags, the panel + ledger packages\u2019 protocol copies) was audited IN FULL: clean after the 0.2.41 recall fix. The three residual findings: (1) THE TEXT-LEG AMBIGUITY PARITY — the sc_drill text leg served the FIRST match (the oldest row); a shared landmark (every checkpoint stub\u2019s identical head) silently served the OLDEST stub. The sibling legs (the hash prefix, the seq tie) serve the highest seq + note the ambiguity — the text leg now has the same parity. (2) THE ROUTE-D GATE — the route-d directive fired for EVERY evicted P1/P2 row on a no-LLM host, including rows already upgraded to a semantic pre40 digest (re-digest noise on a paid row). The drill response now carries the row\u2019s LIVE digest_ref; the directive fires only for the placeholder refs (the none / ready:landmark / absent set — the same gate as the 0.2.41 stage reuse). (3) THE TEST LEGS — the shared-landmark parity case + the drill digest_ref assertions. The 4 scd binaries are NEW (the drill op\u2019s digest_ref field is Go, at 7c7e46e). Inherits 0.2.41: the recall key alignment + the stage reuse gate + the live digest_ref + 0.2.40: the closed build (the obfuscated shell + the EULA) + 0.2.39: the ledger-awareness mandate + 0.2.38: the drill miss renders NO card + 0.2.37: the 8-probe lesson + 0.2.36: the sc_drill QUERY leg.")
dom.append("0.2.29: THE DRILL-STABILITY TRIO (owner 2026-12-03, the 'drill 好像出问题' screenshot audit — sc_drill c#2167 resolved via a stale c#N after a store-generation reset). (B) The distill evicted entries gain 'sha16' (the first 16 hex of the segment's content hash — the sc_drill exact/prefix locator, content-addressed: a store reset re-ingests identical turns with the SAME hash via the F4 backfill, so the sha16 recall survives the reset while the c#N does not). The 50% band's host evict stub (engine-core.js _evictHostP1P2) now cites the range's sha16 anchors (可钻 sha16=<first>…<last> 共 N 段, stashed from the P0 gate's distill into this._sc.lastEvictedSha16s), and the compact-ledger stage lines carry per-segment (sha16=…) markers. (C) The c#N counter persists across a store reset: the <path>.seqmax sidecar (atomic tmp+rename at every seq allocation; OpenStore reads the high-water after the replay) — a reset continues the numbering (a gap, never a reuse: the 宁漏勿错 side). (A) The phone card's parseDrill note parsing: the nested-paren landmark note no longer leaves a stray ')' line (greedy outer-paren extraction) + the note truncation 80 -> 200 (the longest daemon note is ~110 chars). GO CHANGES (B evicted field + C sidecar) -> the 4 scd binaries are NEW (rebuilt from the dev tree at 049398a). SHELL: bundle.js (the compact-ledger line markers) + engine-core.js (the stub anchors) + dshgo-card.js (+test).")
dom.append("0.2.28: THE P0-SWITCH RETIREMENT (owner 2026-12-03 switch audit, \"还有那些开关基本没必要开关控制的\"). The two safety-invariant switches are PINNED ON: (1) enableCompaction (the 写前压 P0 gate) — its two 'if (!readBool(config.enableCompaction, true)) return' early-returns (the compaction/start gate + the token-pressure gate) are removed, the schema field + the client.js card row/projection/boolField/locale are gone; the P0 gate now always runs. (2) enableCompactLedger (the sc_drill compact-ledger recall) — compactLedgerStage's 'if (!readBool(config.enableCompactLedger, false)) return 0' guard is removed + the schema field + locale; the staging now always runs. This ALSO fixes the enableCompactLedger schema/read default mismatch (schema default true vs read fallback false — the 'default ON' test failed on the clean tree because of exactly this). Zero default-config behavior change (both read fallbacks were ON in the phone row config, except enableCompaction which the phone row set FALSE — after 0.2.28 that value is IGNORED and the phone P0 gate flips ON: the point of the release). The dead live-ledger instruction face (enableLedger + ledgerGoal + ledgerCheckpointEvery, off the card since 0.2.20, the branch never ran) was removed from bundle.js in the same audit round (0d83b09). SHELL-ONLY (bundle.js + client.js + compaction-gate.test.js + card-smoke.test.js) — the Go daemon is UNCHANGED, so the 4 scd binaries are REUSED from 0.2.17. Also in this build (same version, re-published): the 5 cache-keeper card labels got distinct first clauses (保活·空闲触发 / 保活·重放周期 / 保活·死会话 / 保活·前缀上限 / 保活·超时) so the phone generated card stops rendering five identical 缓存保活 rows (description text only, zero behavior change; a4de16f).")
dom.append("0.2.27: FULL SESSION ISOLATION of the 3 dsh-go panels (owner 2026-12-02, must-be-fully-session-isolated). The ctx panel's 召回 count was the last cross-session item (the 上下文 panel counted sc-drill + 90-handoff recalls GLOBALLY from ledger-audit.jsonl). Now: (1) the sc_drill audit marker gains the conversation key — ipc.js writeAuditMarker(branch, reason, session) + the bundle.js sc_drill call site passes the ingest-scoped session (sessionKeyOf); the 90-handoff branch was already stamped by the engine's _appendAuditLine (agent.session.id). (2) The ctx panel's readRecallCount(auditPath, sessionId) counts ONLY this conversation's sc-drill + 90-handoff recalls (normalizing the optional session- prefix); pre-stamp lines with no session are excluded. SHELL-ONLY (ipc.js + bundle.js + ctx.js) — the Go daemon is UNCHANGED, so the 4 scd binaries are REUSED from 0.2.17. The panel pkgs: native 0.3.2->0.3.3 (the per-session today + the per-conversation recall), ledger 0.1.1->0.1.2 (the per-session compact sidecar).")
dom.append("0.2.26: the cache-keeper's escalating exponential backoff REPLACES the hard fail-latch (owner 2026-12-02). The old behavior latched a session's heartbeats OFF FOREVER after MAX_CONSEC_FAILS (3) consecutive fails, so a transient endpoint dip (TIMEOUT/ABORTED) KILLED the keep-alive: the prefix stopped being refreshed, the provider's cache TTL'd out, and the next real request cold-started the entire ~200k prefix (observed: 6 fail-runs armed 3 >5min stop-gaps = 3 of a session's 31 cold calls). Now the keeper ESCALATES a backoff wait (base 30s, x2 per extra fail, capped at 300s ~= the cache-TTL floor) and RETRIES: tick() skips only while (consecFails>=MAX && now < nextBackoffAt); when the wait elapses it beats again (success clears the streak, failure escalates). New options backoffBaseMs/backoffMaxMs wired via config.ckBackoffBaseMs/ckBackoffMaxMs. SHELL-ONLY (cache-keeper.js + bundle.js + cache-keeper.test.js) — the Go daemon is UNCHANGED, so the 4 scd binaries are REUSED from 0.2.17.")
dom.append("0.2.25: FIXED the broken sc_drill (the owner found it by actually triggering the sid-recall channel, which had 0 real calls): bundle.js called writeAuditMarker but never imported it, so a real sc_drill call threw a writeAuditMarker-not-defined error. Added writeAuditMarker to the ipc.js import. ALSO optimized the sc_drill + sc_digest guidance prompts to be scannable (a concrete USE-WHEN trigger, an explicit locator priority c_index > sha16 > text, a tight DO-NOT, streamlined route-d blocks). The drill/digest LOGIC + the Go daemon are UNCHANGED — the 4 scd binaries are REUSED from 0.2.17.")
dom.append("0.2.24: the dshgo variant README LLM-live empirical note (DOCS-ONLY, owner 2026-12-02). The dshgo overlay README (the rc.1 phone-host variant doc) gains a short 'LLM faces on this host (verified live, 2026-12-02)' section: the LLM faces make REAL ctx.llm calls on this rc.1 phone host — verified on the owner's phone (4383 provenance:model rows + 3965 pre40 LLM digests + a cache-keeper beat that actually called the LLM). NO shell/Go change — the 4 scd binaries are UNCHANGED (REUSED from 0.2.17); only the dshgo variant README gains the note (shipped in the dshgo tarball).")
dom.append("0.2.23: the README rc1host empirical footnote (DOCS-ONLY, owner 2026-12-02). Added to the rc1host section: the 2026-12-02 owner verification on the current rc.1 phone proot (with dsh-supercompress 0.2.22) — one active session's data-plane ledger holds 4383 provenance:model rows + 3965 digest_ref:pre40 LLM digests (natural-language key-fact summaries from the 40% pre-digest face) + a cache-keeper heartbeat that actually called the LLM (a beat with ok:true, streaming chunks block-start/reasoning-delta/usage/finish:max-tokens). The LLM faces are decisively live on this host; the deterministic floor is only the transient-miss fallback. NO shell/Go change — the 4 scd binaries are UNCHANGED (REUSED from 0.2.17); only the shipped README gains the empirical footnote.")
dom.append("0.2.22: corrected the 7 wrong 'rc1host/rc.1 = no LLM' generation claims (owner 2026-12-02). The owner verified the rc.1 phone host DOES expose a live LLM (the dsh-llm runtime + a configured provider, e.g. agnes via api.riway30.com; a 1-token real call returned 200 + 80 tokens), so the LLM faces make REAL calls on this host (NOT floor-only). The floor is a RUNTIME condition (transient miss / no route / llm token absent), NOT a generation limit. Corrected engine-bare.js (3), bundle.js (3 comments + the sc_drill [route-d] tool description), compaction.js (1). COMMENT + TOOL-DESCRIPTION ONLY — zero behavior change; the Go daemon is UNCHANGED, so the 4 scd binaries are REUSED from 0.2.17.")
dom.append("0.2.21: the 2 dead ledger-face params off the card (owner 2026-12-02, the ledgerCheckpointEvery question). The ledger instruction face is fully retired on this generation (the B-tier bare engine has no consumption points; the client.ledger('instruction') op is gated behind the retired enableLedger, off + already off the card in 0.2.20). So its 2 remaining parameters are dead knobs: ledgerGoal (the 台账 goal) + ledgerCheckpointEvery (the ledger checkpoint cadence) are off the card. Their row-config read paths stay in the logic (harmless no-ops). The Go NewLedger/CheckpointEvery stays (real; only the shell trigger is retired). Consistent with the 0.2.20 enableLedger cleanup. SHELL-ONLY (the bundle.js schema) — the Go daemon is UNCHANGED, so the 4 scd binaries are REUSED from 0.2.17.")
dom.append("0.2.20: the 起居郎 settings-card round 2 (owner 2026-12-02, three asks on the app-native settings page). (1) The RETIRED item is off the card: enableLedger (the B-tier bare-engine zero-consumption dead knob, retired 2026-11-24) is removed from the schema (its row-config read path stays as a harmless no-op). (2) ledgerGoal (the 台账 goal) gained a 中/EN description. (3) ckProviders (the prefix-cache keepalive provider route keys) gained a 中/EN description (EMPTY = the face is inert). SHELL-ONLY (the bundle.js schema) — the Go daemon is UNCHANGED, so the 4 scd binaries are REUSED from 0.2.17.")
dom.append("0.2.19: the 压缩台账 actually captures the 50% band's host-window evictions + writes the per-session path (owner 2026-12-02 follow-up; the 压缩台账 panel showed 无 even after the 50% band fired). (A) The 50% band's host-window P1/P2 evictions never fed the compact ledger (the _evictHostP1P2 seam backfilled the 砍中间 stub into the host window + the original went to the data-plane ledger, but the compact.json host consumer face only staged the data-plane distill's evictions, which had none). Now _evictHostP1P2 (engine-core.js) stages the evicted span's deterministic 砍中间 stub into the per-conversation compact.json via client.compactLedger('append', {text, session}) after the backfill (0-LLM, fail-open). (B) The compact-ledger session key was empty (the compaction gate's session/event session has no .id, so it wrote the legacy GLOBAL compact.json, which the ctx panel does NOT read). Now the shell tracks activeSessionKey from the session/created handler and passes it to compactLedgerStage, so it writes sessions/<sid>.jsonl.compact.json. SHELL-ONLY (bundle.js + engine-core.js) — the Go daemon is UNCHANGED, so the 4 scd binaries are REUSED from 0.2.17."
)
dom.append("0.2.18: the 起居郎 settings-card cleanup (owner 2026-12-02, the 4 asks on the app-native settings page). (1) The waterline (band) toggles now DEFAULT ON: the enableBand90/70/50/40 schema fields gained .default(true) (they had no default, so the card rendered the untouched/undefined field as OFF, misleading — the engine actually runs all-enabled). (2) The thresholds are grouped under their band gates (t90 follows enableBand90, t70 follows enableBand70, etc.). (3) The 2 deprecated settings are off the card: capacityTokens (superseded by capacityRatio) + enableTiering (superseded by enable40PreDigest); their row-config read paths stay in the logic for back-compat. (4) 中/EN descriptions added to every t* + enableBand* field. SHELL-ONLY (the bundle.js schema) — the Go daemon is UNCHANGED, so the 4 scd binaries are REUSED from 0.2.17 (the per-session compact ledger)."
)
dom.append("0.2.17: the 压缩台账 per-conversation + the 账本 P1 marker-exclusion (owner 2026-12-02 "
 "window-cooling follow-up, two panel data bugs). (1) The compact.json sidecar is now "
 "PER-CONVERSATION: the Go daemon keys the compact ledger by session (st.compactLedgers map + "
 "the CLSession payload field) and writes sessions/<sid>.jsonl.compact.json (the "
 "ShardStore.CompactLedgerPathForSession splitext single-source); the shell compactLedgerStage "
 "passes the session; the ctx panel reads the per-session path. An empty session keeps the "
 "legacy global sidecar (backward compat). The 4 scd binaries are REBUILT (this per-session "
 "compact ledger). (2) The 账本 panel P1 count is no longer inflated: ledger.js now counts only "
 "kind=segment rows (the digest-ref marker rows are excluded, aligning with the 0.2.15 ctx "
 "panel P1 count fix). The panel pkg versions bump: native 0.3.0->0.3.1 (the ctx.js path fix) "
 "+ ledger 0.1.0->0.1.1 (the ledger.js P1 fix).")
json.dump(d, open(sp, "w"), indent=2); open(sp, "a").write("\n")
print("FULL release.json: the 0.2.10 full-variant provenance + the NEW binary shas")
PY

# ── 2.5. the 0.2.42 CLOSED BUILD (owner 2026-12-04: 壳 JS 混淆打包 + EULA) ──
# the two code entries (bundle.js + engine.js) are bundled + minified +
# local-symbol-mangled IN PLACE by the dev tree's scripts/obfuscate.mjs;
# the inlined source modules are deleted (the client/ settings factory +
# pick-daemon.js stay verbatim — the UI surface + the utility, not the
# orchestration). The EULA rides the package. RC1HOST inherits (it copies S).
node "$DEV/../scripts/obfuscate.mjs" "$S"
cp "$DEV/../docs/EULA.md" "$S/EULA.md"
# the probe: the minified bundle loads with its full export surface (the host deps resolve
# from the dev tree's shell/node_modules via the probe copy's location).
cp "$S/bundle.js" "$DEV/.obf-probe.mjs"
node -e "import('${DEV}/.obf-probe.mjs').then(m => { if (typeof m.apply !== 'function' || typeof m.DaemonClient !== 'function') { console.error('obf probe: export surface missing'); process.exit(1); } console.log('probe: the minified bundle loads (apply + DaemonClient)') }).catch(e => { console.error('obf probe load fail:', e.message); process.exit(1) })" || { rm -f "$DEV/.obf-probe.mjs"; echo "OBFUSCATION PROBE FAILED"; exit 1; }
rm -f "$DEV/.obf-probe.mjs"
grep -q "closed build" "$S/bundle.js" || { echo "MISSING the closed-build banner in the minified bundle.js"; exit 1; }
[ ! -f "$S/preclean.js" ] || { echo "the inlined source modules must be deleted (the closed build)"; exit 1; }

# ── 6. the RC1HOST variant: copy FULL + the rc.1 gate + the aligned config ───
R=$STG/$V-rc1host
rm -rf "$R"; cp -r "$S" "$R"
python3 - "$R/package.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p))
d["engines"] = { "dsh": ">=0.2.2-rc.1" }
json.dump(d, open(p, "w"), indent=2); open(p, "a").write("\n")
print("RC1HOST package.json: engines.dsh >=0.2.2-rc.1")
PY
cp "$B/cordis.patch.yml" "$R/cordis.patch.yml"
echo "RC1HOST cordis.patch.yml: the aligned (non-empty) config (inherited from the 0.2.9 base)"
python3 - "$R/release.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p))
d["variant"] = "rc1host"; d["engines_dsh"] = ">=0.2.2-rc.1"
d["source"]["note"] += " 0.2.42 RC1HOST = the phone-generation variant: the SAME shell (the parity text leg + the gated route-d) + the NEW 0.2.42 scd binaries (the drill digest_ref + the text-leg parity) + the closed-build packaging (the obfuscated shell + the EULA) + the aligned non-empty cordis.patch.yml (inherited)."
json.dump(d, open(p, "w"), indent=2); open(p, "a").write("\n")
print("RC1HOST release.json: rc1host-variant provenance")
PY

# ── 7. materialize bin/scd per platform + tar (unified top-level dir) ────────
scd_for() { case "$1" in
  linux-x64) echo scd-linux-amd64;; linux-arm64) echo scd-linux-arm64;;
  darwin-x64) echo scd-darwin-amd64;; darwin-arm64) echo scd-darwin-arm64;; esac; }
for VARIANT in full rc1host; do
  VDIR="$STG/$V-$VARIANT"
  for PLAT in linux-x64 linux-arm64 darwin-x64 darwin-arm64; do
    SCDB="$BIN/$(scd_for "$PLAT")"
    [ -f "$SCDB" ] || { echo "MISSING 0.2.10 binary $SCDB (rebuild: cd go && for t in linux-amd64 linux-arm64 darwin-amd64 darwin-arm64; do CGO_ENABLED=0 GOOS=\${t%%-*} GOARCH=\${t#*-} go build -trimpath -ldflags '-s -w' -o $BIN/scd-\$t ./daemon; done)"; exit 1; }
    rm -rf "$VDIR/bin/scd"; mkdir -p "$VDIR/bin"
    cp "$SCDB" "$VDIR/bin/scd"; chmod 755 "$VDIR/bin/scd"
    ARCH="$STG/$V-$VARIANT-$PLAT.tar.gz"
    rm -rf "$STG/$V"
    cp -r "$VDIR" "$STG/$V"
    tar czf "$ARCH" -C "$STG" "$V"
    echo "built $ARCH ($(du -h "$ARCH" | cut -f1))"
  done
done

# ── 8. the DSHGO variant (the app-native phone format): the dev tree's
#       reproducible packager, parameterized to 0.2.10 (the 0.2.10 rc1host base) ──
echo "=== DSHGO: build-dshgo (dev tree scripts/build-dshgo.mjs, SC_VERSION=0.2.28) ==="
SC_VERSION=0.2.42 SC_BASE_TARBALL="$STG/$V-rc1host-linux-arm64.tar.gz" \
  node "$DEV/../scripts/build-dshgo.mjs"
cp "$DEV/../dshgo-out/dsh-supercompress-0.2.42-dshgo-linux-arm64.tar.gz" "$STG/"

# NOTE: the panel packages (native 0.3.1 + ledger 0.1.1) + the 4 scd binaries
# are UNCHANGED in 0.2.25 (the 0.2.21 change is the 2 dead ledger-face params
# round 2, shell-only). They were published on 0.2.17 and stay on the
# releases branch; 0.2.25 adds ONLY the 9 main tarballs.

# ── 9. SHA256SUMS (the 9 main 0.2.25 tarballs; the publishing step appends to
#       the branch's — the panel + scd rows are already there from 0.2.17) ─
cd "$STG"; : > SHA256SUMS.new
for f in dsh-supercompress-0.2.42-*.tar.gz; do
  if command -v sha256sum >/dev/null; then sha256sum "$f" >> SHA256SUMS.new
  else echo "$(shasum -a 256 "$f" | cut -d' ' -f1)  $f" >> SHA256SUMS.new; fi
done
echo "=== the new SHA256SUMS rows (9 main tarballs) ==="; cat SHA256SUMS.new

# ── 10. verify: the recall data plane is NOT in the shipped binary (the shared
#        primitives are; the deleted recall symbols must be ABSENT) ──────────────
echo "=== the recall-deletion check (Recaller/RerankGate/ReuseSidecar must be ABSENT from the binary) ==="
for sym in Recaller RerankGate ReuseSidecar RecallMaxChars; do
  if grep -aoc "$sym" "$BIN/scd-linux-arm64" >/dev/null 2>&1; then
    echo "LEAK: $sym still in the 0.2.10 binary"; exit 1
  fi
done
echo "OK: no recall data-plane symbol in the 0.2.10 binary (the deletion held)"
# the shared primitives the live faces use MUST still be present:
grep -aoc "EstTokens" "$BIN/scd-linux-arm64" >/dev/null 2>&1 \
  && echo "OK: the shared EstTokens primitive is present in the binary (the live faces keep it)"
# the recipe-leak check (the instruction templates stay in the binary, not the JS):
LEAK=0
for f in $SHELL_JS; do
  if grep -q "no code fence, no extra text" "$S/$f" 2>/dev/null; then
    echo "LEAK: $f still carries an instruction template"; LEAK=1
  fi
done
[ "$LEAK" = "0" ] && echo "OK: no instruction template in the shipped JS (the recipe is in bin/scd)"
# the switch-retirement check: the two retired switches have NO live config
# read in the shipped JS (the retired enableLedger too — same audit round):
SWLEAK=0
for sw in "readBool(config.enableCompaction" "readBool(config.enableCompactLedger" "readBool(config.enableLedger"; do
  for f in $SHELL_JS; do
    if grep -q "$sw" "$S/$f" 2>/dev/null; then
      echo "LEAK: $f still reads the retired switch: $sw"; SWLEAK=1
    fi
  done
done
[ "$SWLEAK" = "0" ] && echo "OK: no live read of the retired P0 switches in the shipped JS (pinned ON)"
exit 0
