#!/usr/bin/env bash
# build-0.2.9.sh — package the 0.2.9 dist: THE RECIPE MOVE (owner 2026-12-01,
# plan 1 / hybrid). The LLM-face prompt templates + the reply parsers now live
# in the CLOSED scd daemon (the face_plan / face_parse ops, go/daemon/
# llmface.go); the shell keeps only the host-coupled ctx.llm transport + the
# fail-open floors. So 0.2.9 is NOT shell-only: the scd binaries are NEW
# (rebuilt from the dev tree at e639fc1, the recipe-move commit) and carry the
# recipe; the shell JS (shared by all variants) is the post-move transport.
#
#   FULL    -> dsh-supercompress-0.2.9-full-<plat>.tar.gz    (rc.5+ host)
#   RC1HOST -> dsh-supercompress-0.2.9-rc1host-<plat>.tar.gz (the rc.1 phone host)
#   DSHGO   -> dsh-supercompress-0.2.9-dshgo-linux-arm64.tar.gz (the app-native
#              phone format: the rc1host base + the dshgo overlay + the tool
#              cards, built by the dev tree's scripts/build-dshgo.mjs)
# The top-level dir inside every tarball is unified as dsh-supercompress-0.2.9/
# (the variant marker lives in the ARCHIVE FILENAME only).
set -euo pipefail
DIST=/root/workspace/dsh-supercompress-dist
DEV=/root/workspace/dsh-supercompress/shell
BIN=/root/workspace/build-0.2.9/scd            # the 0.2.9 scd binaries (cross-built)
BASE_URL="https://raw.githubusercontent.com/stennyc/dsh-supercompress-dist/releases"
STG=$DIST/.staging
V=dsh-supercompress-0.2.9
rm -rf "$STG/$V-full" "$STG/$V-rc1host"
rm -rf "$STG/$V"
rm -f  "$STG"/$V-*.tar.gz "$STG/SHA256SUMS.new"

# the runtime shell closure (the 0.2.9 shell - the 0.2.8 closure + the retrospective fixes; the list is unchanged)
# from 0.2.6 — the recipe move touched files already shipped, no new files)
SHELL_JS="bundle.js cache-keeper.js compaction.js engine-bare.js engine-core.js \
engine-region.js engine.js handoff-gen.js host-base.js host-session.js ipc.js \
llm-guard.js llm-one-shot.js page-llm.js preclean.js predigest.js \
summarize-ledger.js tagger.js tiering.js turn-persist.js"

# ── 0. the 0.2.8 rc1host dist base (the dist-only files: pick-daemon.js /
#    LICENSE / README / the aligned cordis.patch.yml / package.json files list /
#    release.json) — fetched + checksum-verified from the releases branch ─────
B="$STG/base-0.2.8-rc1host"
rm -rf "$B"
if [ ! -d "$B" ]; then
  # SECURITY (the 2026-12-01 retrospective A#3): the base tarball is verified
  # against a PINNED hash constant — NOT the branch's live SHA256SUMS. An
  # attacker who controls the releases branch can no longer atomically swap the
  # base tarball + a matching SHA256SUMS row; the build fails closed. The pin
  # is the published 0.2.8 rc1host tarball's SHA256 (from the releases branch).
  node -e '
    const fs = require("fs");
    (async () => {
      const base = process.argv[1];
      const f = "dsh-supercompress-0.2.8-rc1host-linux-arm64.tar.gz";
      const PINNED = "8b22eb27deacc60d2687a92329989ffbbf8c0c2061997615f3b42b2cfecd7b77";
      const buf = Buffer.from(await (await fetch(base + "/" + f + "?t=" + Date.now())).arrayBuffer());
      const got = require("crypto").createHash("sha256").update(buf).digest("hex");
      if (got !== PINNED) throw new Error("BASE HASH MISMATCH for " + f + " (got " + got + ", want pinned " + PINNED + ")");
      fs.writeFileSync("/tmp/" + f, buf);
      console.log(f + ": pinned-hash ok");
    })().catch((e) => { console.error(e.message); process.exit(1); });
  ' "$BASE_URL"
  mkdir -p "$B"
  tar -xzf "/tmp/dsh-supercompress-0.2.8-rc1host-linux-arm64.tar.gz" -C "$B"
  B="$B/dsh-supercompress-0.2.8"
fi
[ -f "$B/pick-daemon.js" ] || { echo "missing the 0.2.8 base dist-only files"; exit 1; }

# ── 1. the FULL staging: dev source (the post-move shell) + dist-only files ──
S=$STG/$V-full
mkdir -p "$S/client" "$S/docs" "$S/locale" "$S/bin"
for f in $SHELL_JS; do cp "$DEV/$f" "$S/$f"; done
cp "$DEV/client/client.js" "$S/client/"
cp "$DEV/docs/DETAIL.md" "$DEV/docs/DETAIL.zh.md" "$S/docs/"
cp "$DEV/locale/en.json" "$DEV/locale/zh.json" "$S/locale/"
cp "$DEV/icon.svg" "$S/" 2>/dev/null || true
cp "$B/pick-daemon.js" "$B/LICENSE" "$B/README.md" "$S/"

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
# dsh-supercompress 0.2.9 FULL (the local / rc.5+ host variant).
# The shipped mount row carries an EMPTY config ({}) — a fresh install starts
# from the bundle's schemastery schema defaults (the local host's hand-drawn
# card + its card-save layer are untouched).
- insert:
    - id: dsh-supercompress
      name: '@stennyc/dsh-supercompress'
      config: {}
YML

# ── 4. package.json: 0.2.9 + the engines.dsh gate (files list inherited) ────
python3 - "$S/package.json" "$B/package.json" <<'PY'
import json, sys
sp, bp = sys.argv[1], sys.argv[2]
d = json.load(open(bp))
d["version"] = "0.2.9"
files = d.get("files") or []
# the 0.2.9 retrospective cleanup: drop the dead files-array entries (the
# removed rerank face + the long-deleted recall-inject); keep the inherited
# closure otherwise authoritative.
files = [f for f in files if f not in ("rerank.js", "recall-inject.js")]
d["files"] = files
d["engines"] = { "dsh": ">=0.2.2-rc.5" }   # FULL: the rc.5+ host generation
json.dump(d, open(sp, "w"), indent=2); open(sp, "a").write("\n")
print("FULL package.json: 0.2.9, engines.dsh >=0.2.2-rc.5")
PY

# ── 5. release.json: the 0.2.9 full-variant provenance (the NEW binaries) ────
python3 - "$S/release.json" "$B/release.json" <<PY
import json, sys, hashlib
sp, bp = sys.argv[1], sys.argv[2]
d = json.load(open(bp))
d["version"] = "0.2.9"; d["variant"] = "full"; d["engines_dsh"] = ">=0.2.2-rc.5"
d["built_at"] = d.get("built_at", "2026-12-01")
d["source"]["commit"] = "the 0.2.9 dev-tree HEAD (the 2026-12-01 retrospective: two recall data-plane correctness bugs fixed + the 砍中间 unification completed on the shell + dead code / stale comments removed + security hardening; scd rebuilt)"
d["source"]["dirty"] = False
d["source"]["note"] = ("0.2.9 = the RETROSPECTIVE CLEANUP (the 2026-12-01 global audit). "
 "(1) Two RECALL DATA-PLANE CORRECTNESS BUGS fixed: (a) the ⑥ reuse-drift guard "
 "(reuseDataDrifted) was a no-op on the in-process reuse path (it asserted "
 "data['hits'] as []any only, but the in-process state carries []map[string]any, "
 "so a P1→P2 demotion / reopen stale-mark between two same-process recalls was "
 "NOT re-validated); now dual-shape (mirrors capRecallHits). (b) the cap aliasing "
 "poisoned the in-memory reuse state (st.reuse.Data aliased r.Data; capRecallHits "
 "mutated the shared hit maps in place, so a later cap-off reuse replayed CAPPED "
 "text + truncated, violating the 'the cap is a REPLY-VIEW; the reuse state stays "
 "uncapped' contract); the reuse state is now a deep copy (cloneReuseData). "
 "(2) The 砍中间 unification is COMPLETED on the shell (0.2.8 only covered the Go "
 "daemon's evict stub): the shell compactLedgerStage no-LLM / digest-miss floor now "
 "emits the dual-end landmark (kanChūkan, replacing raw.slice(0,80) head80), and the "
 "model-facing sc_drill/sc_digest tool descriptions + the client.js card hints + the "
 "P5 brief §5-A + the DETAIL docs + the predigest.test renderer mirror all reworded "
 "head80 -> landmark (pre-0.2.8 rows may still carry legacy head80 stubs on disk). "
 "(3) Dead code + stale comments cleaned: the removed-rerank leftovers "
 "(allStrings/isDigits/sortedStrings/equalSorted/equalInts + the sort import, the "
 "duplicated unreachable return in facePlan tier), the stale 'rerank' / "
 "'ready:head80' doc comments (Go + shell + DETAIL), the stale rerank.js / "
 "recall-inject.js files-array entries, the parseBatchDigest negative-expected_count "
 "clamp (would panic -> now the empty floor), the scd-crash.jsonl marker 0644->0600. "
 "(4) SECURITY: the build now PINS the base-tarball hash (a constant, not the branch "
 "live SHA256SUMS - breaks the poisoned-base chain) + the installers add "
 "tar --no-absolute-names containment. GPG signing is a follow-up (no gpg/gnupg on "
 "the build host). The scd binaries are rebuilt from the 0.2.9 dev tree; everything "
 "else inherits 0.2.8.")
d["build"]["go"] = "go1.22.5 (cross-compiled from the phone PRoot, CGO off)"
bins = {}
for t in ["linux-amd64", "linux-arm64", "darwin-amd64", "darwin-arm64"]:
    p = "/root/workspace/build-0.2.9/scd/scd-" + t
    bins["releases/scd-" + t] = "sha256:" + hashlib.sha256(open(p, "rb").read()).hexdigest()
d["binaries"] = bins
dom = d.setdefault("dist_only_modifications", [])
dom.append("0.2.9: the retrospective cleanup (the 2026-12-01 global audit): two recall data-plane correctness bugs fixed (the ⑥ reuse-drift guard in-process no-op + the cap aliasing poison; reuseDataDrifted dual-shape + cloneReuseData), the 砍中间 unification completed on the shell (compactLedgerStage floor + the model-facing sc_drill/sc_digest tool descriptions + P5brief §5-A + DETAIL + client.js + the predigest.test mirror, head80 -> landmark), dead code + stale comments swept (the removed-rerank leftovers + the stale rerank/head80 comments + the files arrays), the scd-crash marker 0600, and SECURITY (the base-tarball hash PINNED in the build + tar --no-absolute-names in the installers). GPG signing is a follow-up. Everything else inherits 0.2.8.")
json.dump(d, open(sp, "w"), indent=2); open(sp, "a").write("\n")
print("FULL release.json: the 0.2.9 full-variant provenance + the NEW binary shas")
PY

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
# THE BRANCH (inherited from 0.2.6): the RC1HOST variant ships the aligned
# (non-empty) phone config — the 0.2.6 rc1host base's cordis.patch.yml carries
# it verbatim (the knobs are version-agnostic main-row values).
cp "$B/cordis.patch.yml" "$R/cordis.patch.yml"
echo "RC1HOST cordis.patch.yml: the aligned (non-empty) config (inherited from 0.2.8)"
python3 - "$R/release.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p))
d["variant"] = "rc1host"; d["engines_dsh"] = ">=0.2.2-rc.1"
d["source"]["note"] += " 0.2.9 RC1HOST = the phone-generation variant: the SAME shell as the FULL variant + the aligned non-empty cordis.patch.yml (inherited from 0.2.8) + the NEW scd binaries (rebuilt with the 2026-12-01 retrospective fixes)."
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
    [ -f "$SCDB" ] || { echo "MISSING 0.2.9 binary $SCDB (rebuild: cd go && for t in linux-amd64 linux-arm64 darwin-amd64 darwin-arm64; do CGO_ENABLED=0 GOOS=\${t%%-*} GOARCH=\${t#*-} go build -trimpath -ldflags '-s -w' -o $BIN/scd-\$t ./daemon; done)"; exit 1; }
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
#       reproducible packager (the rc1host base + the dshgo overlay + the
#       3-line tool-card patch), parameterized to 0.2.9 ─────────────────────
echo "=== DSHGO: build-0.2.9-dshgo (dev tree scripts/build-dshgo.mjs, SC_VERSION=0.2.9) ==="
SC_VERSION=0.2.9 SC_BASE_TARBALL="$STG/$V-rc1host-linux-arm64.tar.gz" \
  node "$DEV/../scripts/build-dshgo.mjs"
cp "$DEV/../dshgo-out/dsh-supercompress-0.2.9-dshgo-linux-arm64.tar.gz" "$STG/"

# ── 9. SHA256SUMS (the new rows; the publishing step appends to the branch's) ─
cd "$STG"; : > SHA256SUMS.new
for f in dsh-supercompress-0.2.9-*.tar.gz; do
  if command -v sha256sum >/dev/null; then sha256sum "$f" >> SHA256SUMS.new
  else echo "$(shasum -a 256 "$f" | cut -d' ' -f1)  $f" >> SHA256SUMS.new; fi
done
echo "=== the new SHA256SUMS rows ==="; cat SHA256SUMS.new

# ── 10. verify: the recipe is NOT in the shipped JS (only in the binary) ────
echo "=== the recipe-leak check (the instruction templates must be ABSENT from the shipped JS) ==="
LEAK=0
for f in $SHELL_JS; do
  if grep -q "no code fence, no extra text" "$S/$f" 2>/dev/null; then
    echo "LEAK: $f still carries an instruction template"; LEAK=1
  fi
done
[ "$LEAK" = "0" ] && echo "OK: no instruction template in the shipped JS (the recipe is in bin/scd)"
grep -aq "no code fence, no extra text" "$BIN/scd-linux-arm64" \
  && echo "OK: the template is present in the closed binary (grep -a hit)"
exit "$LEAK"
