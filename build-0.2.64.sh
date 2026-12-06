#!/usr/bin/env bash
# build-0.2.64.sh — package the 0.2.64 dist: THE POISONED-SESSION RESCUE FACE
# (owner 2026-12-06 「该会话无法继续，修插件侧，不动宿主」).
#
# THE CHANGE (94427bf, the go/ daemon — the scd BINARY is REBUILT here for the
# first time since 0.2.49): a DATA-LEVEL rescue that unlocks a host session
# dead-locked by a poisoned empty tool-call id row. When the model/provider
# emits a tool-call block with an EMPTY id/name, the host persists that empty
# tool/call row verbatim; on reopen the host's interruptedTurnClosers
# synthesizes a closing tool/result for the pending empty call, and the host's
# NATIVE v4 admission (assertV4ToolResultMessage) REJECTS it -> every open
# fails at the same seq -> the session is permanently "无法继续". The rescue
# (scdata.RescueHostSession + the scd 'rescue' command) truncates the host zstd
# log to the last completed step/end|turn/end STRICTLY before the first poison
# row (the kept prefix is seq-dense, so the host's reopen synthesizes only
# LEGAL closers). Backup + atomic rewrite + verify + roll-back + dry-run.
# ZERO host-code changes (the owner's red line: the host dsh is untouched).
#
# ALSO carries the 0.2.63 image-slot gate (54b4dc2, shell/engine-core.js): the
# compactIfNeeded pressure path probes the live image-slot count BEFORE the
# band switch (the proactive withdrawal). The dev tree HEAD (94427bf) has
# both, so the shell closure carries both.
#
# BUILD: the 0.2.63 base (dist-only files) with the current dev-tree shell
# overlaid + the NEW cross-compiled scd binary (linux-x64 here; the channel
# publish swaps the per-platform binary).
set -euo pipefail
DIST=/root/workspace/dsh-supercompress-dist
DEV=/root/workspace/dsh-supercompress/shell
STG=$DIST/.staging
V=dsh-supercompress-0.2.64
BASE="$STG/dsh-supercompress-0.2.63-full-linux-x64.tar.gz"
[ -f "$BASE" ] || { echo "MISSING the 0.2.63 base tarball $BASE"; exit 1; }
NEWSCD="$STG/scd-0.2.64/linux-x64/scd"
[ -x "$NEWSCD" ] || { echo "MISSING the cross-compiled linux-x64 scd $NEWSCD (build it first: GOOS=linux GOARCH=amd64 CGO_ENABLED=0 go build -o ... ./daemon)"; exit 1; }

# the runtime shell closure (the 0.2.59 closure — the image manifest + the
# image-slot gate are in engine-core.js / bundle.js, both in the closure; no
# new modules)
SHELL_JS="bundle.js cache-keeper.js compaction.js engine-bare.js engine-core.js \
engine-region.js engine.js handoff-gen.js host-base.js host-session.js ipc.js \
llm-guard.js llm-one-shot.js page-llm.js preclean.js predigest.js \
summarize-ledger.js tagger.js tiering.js turn-persist.js"

# ── 0. extract the 0.2.63 base (the dist-only files) ──────────────────────────
B="$STG/base-0.2.63"
rm -rf "$B"; mkdir -p "$B"
tar -xzf "$BASE" -C "$B"
B="$B/dsh-supercompress-0.2.63"
[ -f "$B/pick-daemon.js" ] || { echo "missing the 0.2.63 base dist-only files"; exit 1; }
echo "base: the 0.2.63 dist-only files ($B)"

# ── 1. the FULL staging: current dev source + dist-only files ─────────────────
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
# the NEW scd binary (the rescue face — this is the 0.2.64 point; NOT reused
# from the base the way 0.2.55..0.2.63 did).
cp "$NEWSCD" "$S/bin/scd" && chmod 755 "$S/bin/scd"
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

# ── 4. package.json: 0.2.64 + the engines.dsh gate + the panel injects
python3 - "$S/package.json" "$B/package.json" <<'PY'
import json, sys
sp, bp = sys.argv[1], sys.argv[2]
d = json.load(open(bp))
d["version"] = "0.2.64"
d["files"] = d.get("files") or []
d["engines"] = { "dsh": ">=0.2.2-rc.5" }
cl = d.setdefault("dsh", {}).setdefault("client", {})
inj = cl.setdefault("inject", [])
for pkg in ("@deepseek-ai/dsh-client-ui-conversation", "@deepseek-ai/dsh-api-session-controller"):
    if pkg not in inj:
        inj.append(pkg)
json.dump(d, open(sp, "w"), indent=2); open(sp, "a").write("\n")
print("FULL package.json: 0.2.64, engines.dsh >=0.2.2-rc.5, the 2 owner injects present")
PY

# ── 5. release.json: the 0.2.64 provenance (the rescue face + the image gate)
python3 - "$S/release.json" "$B/release.json" <<'PY'
import json, sys
sp, bp = sys.argv[1], sys.argv[2]
d = json.load(open(bp))
d["version"] = "0.2.64"; d["variant"] = "full"; d["engines_dsh"] = ">=0.2.2-rc.5"
d["source"]["commit"] = "the 0.2.64 dev-tree HEAD (94427bf): THE POISONED-SESSION RESCUE FACE (owner 2026-12-06 该会话无法继续 修插件侧不动宿主) — the first scd BINARY rebuild since 0.2.49. scdata.RescueHostSession + the scd 'rescue' command truncate a host session dead-locked by a poisoned empty tool-call id row to the last completed step/end|turn/end before it, so the host's reopen synthesizes only legal closers (backup + atomic + verify + roll-back + dry-run; ZERO host-code changes). ALSO carries the 0.2.63 image-slot gate (54b4dc2, the proactive image-slot withdrawal in compactIfNeeded)."
d["source"]["dirty"] = False
d["source"]["note"] = ("0.2.64 = THE POISONED-SESSION RESCUE FACE (owner 2026-12-06): the scd binary is REBUILT with go/rescue.go (scdata.RescueHostSession) + the daemon 'rescue' command — a data-level unlock for a host session dead-locked by a poisoned empty tool-call id row (truncate to the last completed step/end|turn/end before the first poison row; the host's reopen then synthesizes only legal closers). The 0.2.63 image-slot gate (54b4dc2) is in the shell closure. GO-CHANGE — unlike 0.2.55..0.2.63 the scd binaries are NOT reused; each platform carries its freshly cross-compiled binary.")
dom = d.setdefault("dist_only_modifications", [])
dom.append("0.2.64: THE POISONED-SESSION RESCUE FACE (owner 2026-12-06 该会话无法继续): the scd binary is REBUILT (go/rescue.go + the daemon 'rescue' command, 94427bf) — a data-level rescue that truncates a host session dead-locked by a poisoned empty tool-call id row to the last completed step/end|turn/end before it, so the host's native reopen synthesizes only legal closers and the session unlocks (backup + atomic rewrite + verify + roll-back + dry-run; ZERO host-code changes, the owner's red line). The shell also carries the 0.2.63 image-slot gate (54b4dc2). GO-CHANGE: each platform tarball carries its freshly cross-compiled scd binary (CGO_ENABLED=0), NOT the reused 0.2.49-era one.")
json.dump(d, open(sp, "w"), indent=2); open(sp, "a").write("\n")
print("FULL release.json: 0.2.64 provenance (the rescue face)")
PY

# ── 5.4. the zod staging step (the obfuscate now BUNDLES zod)
mkdir -p "$S/node_modules"
cp -r "$DEV/../node_modules/zod" "$S/node_modules/zod"
echo "zod staged into $S/node_modules (the closed build inlines it)"

# ── 5.5. the CLOSED BUILD (0.2.40+): bundle + engine minified IN PLACE
node "$DEV/../scripts/obfuscate.mjs" "$S"
grep -q "closed build" "$S/bundle.js" || { echo "MISSING the closed-build banner in the minified bundle.js"; exit 1; }
[ ! -f "$S/preclean.js" ] || { echo "the inlined source modules must be deleted (the closed build)"; exit 1; }

# ── 6. verify the carried faces + the image gate + the new scd binary
grep -q "supercompress.sc" "$S/bundle.js" || { echo "LEAK-MISS: the sc projection key is not in the minified bundle.js"; exit 1; }
grep -q "supercompress.ledger" "$S/bundle.js" || { echo "LEAK-MISS: the ledger projection key is not in the minified bundle.js"; exit 1; }
grep -q "sc-ledger" "$S/client/client.js" || { echo "LEAK-MISS: the ledger entry id is not in the client.js"; exit 1; }
grep -q "dsh-client-ui-conversation" "$S/package.json" || { echo "LEAK-MISS: the owner inject is not in package.json"; exit 1; }
# the 0.2.63 image-slot gate: a stable ASCII marker (the band probe tag) that
# survives minify — it lives in the inlined engine face.
grep -q "c-band-image-gate" "$S/engine.js" "$S/bundle.js" 2>/dev/null \
  || { echo "LEAK-MISS: the 0.2.63 image-slot gate (c-band-image-gate) is not in the shipped JS"; exit 1; }
echo "OK: the carried faces + the 0.2.63 image-slot gate are in the shipped JS"

# the NEW scd binary must actually answer the 'rescue' command (a one-line
# dry-run against a throwaway path — proves the face is wired in THIS binary).
# NOTE: the daemon's stdin reader is line-delimited (ReadString('\n')), so the
# probe line MUST carry a trailing newline or the daemon blocks then hits EOF
# and exits without processing the command.
probe="$STG/.rescue-probe"
printf '{"id":1,"cmd":"rescue","payload":{"host_session":"/nonexistent-rescue-probe","rescue_dry_run":true}}\n' | "$S/bin/scd" > "$probe" 2>/dev/null \
  || { echo "the shipped scd binary does not answer 'rescue' (the face is missing)"; exit 1; }
grep -q '"error"\|"poisoned"\|"rescued"' "$probe" || { echo "the rescue probe got no rescue-shaped reply: $(cat "$probe")"; exit 1; }
rm -f "$probe"
echo "OK: the shipped scd binary answers the 'rescue' command"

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
