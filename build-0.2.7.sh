#!/usr/bin/env bash
# build-0.2.7.sh — package the 0.2.7 dist: THE RECIPE MOVE (owner 2026-12-01,
# plan 1 / hybrid). The LLM-face prompt templates + the reply parsers now live
# in the CLOSED scd daemon (the face_plan / face_parse ops, go/daemon/
# llmface.go); the shell keeps only the host-coupled ctx.llm transport + the
# fail-open floors. So 0.2.7 is NOT shell-only: the scd binaries are NEW
# (rebuilt from the dev tree at e639fc1, the recipe-move commit) and carry the
# recipe; the shell JS (shared by all variants) is the post-move transport.
#
#   FULL    -> dsh-supercompress-0.2.7-full-<plat>.tar.gz    (rc.5+ host)
#   RC1HOST -> dsh-supercompress-0.2.7-rc1host-<plat>.tar.gz (the rc.1 phone host)
#   DSHGO   -> dsh-supercompress-0.2.7-dshgo-linux-arm64.tar.gz (the app-native
#              phone format: the rc1host base + the dshgo overlay + the tool
#              cards, built by the dev tree's scripts/build-dshgo.mjs)
# The top-level dir inside every tarball is unified as dsh-supercompress-0.2.7/
# (the variant marker lives in the ARCHIVE FILENAME only).
set -euo pipefail
DIST=/root/workspace/dsh-supercompress-dist
DEV=/root/workspace/dsh-supercompress/shell
BIN=/root/workspace/build-0.2.7/scd            # the 0.2.7 scd binaries (cross-built)
BASE_URL="https://raw.githubusercontent.com/stennyc/dsh-supercompress-dist/releases"
STG=$DIST/.staging
V=dsh-supercompress-0.2.7
rm -rf "$STG/$V-full" "$STG/$V-rc1host"
rm -rf "$STG/$V"
rm -f  "$STG"/$V-*.tar.gz "$STG/SHA256SUMS.new"

# the runtime shell closure (the 0.2.7 post-move shell; the list is unchanged
# from 0.2.6 — the recipe move touched files already shipped, no new files)
SHELL_JS="bundle.js cache-keeper.js compaction.js engine-bare.js engine-core.js \
engine-region.js engine.js handoff-gen.js host-base.js host-session.js ipc.js \
llm-guard.js llm-one-shot.js page-llm.js preclean.js predigest.js rerank.js \
summarize-ledger.js tagger.js tiering.js turn-persist.js"

# ── 0. the 0.2.6 rc1host dist base (the dist-only files: pick-daemon.js /
#    LICENSE / README / the aligned cordis.patch.yml / package.json files list /
#    release.json) — fetched + checksum-verified from the releases branch ─────
B="$STG/base-0.2.6-rc1host"
rm -rf "$B"
if [ ! -d "$B" ]; then
  node -e '
    const fs = require("fs");
    (async () => {
      const base = process.argv[1];
      const f = "dsh-supercompress-0.2.6-rc1host-linux-arm64.tar.gz";
      const sums = await (await fetch(base + "/SHA256SUMS")).text();
      const line = sums.trim().split("\n").find((l) => l.includes("  " + f));
      if (!line) throw new Error("no checksum row for " + f);
      const want = line.trim().split(/\s+/)[0];
      const buf = Buffer.from(await (await fetch(base + "/" + f)).arrayBuffer());
      const got = require("crypto").createHash("sha256").update(buf).digest("hex");
      if (got !== want) throw new Error("CHECKSUM MISMATCH for " + f);
      fs.writeFileSync("/tmp/" + f, buf);
      console.log(f + ": checksum ok");
    })().catch((e) => { console.error(e.message); process.exit(1); });
  ' "$BASE_URL"
  mkdir -p "$B"
  tar -xzf "/tmp/dsh-supercompress-0.2.6-rc1host-linux-arm64.tar.gz" -C "$B"
  B="$B/dsh-supercompress-0.2.6"
fi
[ -f "$B/pick-daemon.js" ] || { echo "missing the 0.2.6 base dist-only files"; exit 1; }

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
# dsh-supercompress 0.2.7 FULL (the local / rc.5+ host variant).
# The shipped mount row carries an EMPTY config ({}) — a fresh install starts
# from the bundle's schemastery schema defaults (the local host's hand-drawn
# card + its card-save layer are untouched).
- insert:
    - id: dsh-supercompress
      name: '@stennyc/dsh-supercompress'
      config: {}
YML

# ── 4. package.json: 0.2.7 + the engines.dsh gate (files list inherited) ────
python3 - "$S/package.json" "$B/package.json" <<'PY'
import json, sys
sp, bp = sys.argv[1], sys.argv[2]
d = json.load(open(bp))
d["version"] = "0.2.7"
files = d.get("files") or []
# the 0.2.7 recipe move adds NO shipped files (the recipe is inside the
# scd binary); keep the 0.2.6 closure authoritative.
d["files"] = files
d["engines"] = { "dsh": ">=0.2.2-rc.5" }   # FULL: the rc.5+ host generation
json.dump(d, open(sp, "w"), indent=2); open(sp, "a").write("\n")
print("FULL package.json: 0.2.7, engines.dsh >=0.2.2-rc.5")
PY

# ── 5. release.json: the 0.2.7 full-variant provenance (the NEW binaries) ────
python3 - "$S/release.json" "$B/release.json" <<PY
import json, sys, hashlib
sp, bp = sys.argv[1], sys.argv[2]
d = json.load(open(bp))
d["version"] = "0.2.7"; d["variant"] = "full"; d["engines_dsh"] = ">=0.2.2-rc.5"
d["built_at"] = d.get("built_at", "2026-12-01")
d["source"]["commit"] = "e639fc1 (the 0.2.7 recipe move: the LLM-face prompt templates + the reply parsers move into the closed scd daemon — the face_plan / face_parse ops)"
d["source"]["dirty"] = False
d["source"]["note"] = ("0.2.7 = THE RECIPE MOVE (owner 2026-12-01, plan 1 / the hybrid). "
  "The host-coupled ctx.llm transport stays in the shell; the RECIPE — the five "
  "instruction templates (digest / batch_digest / tier / rerank / page_compress) "
  "+ the reply parse / scoring / floor rules (the boundary-bump, the strict-"
  "permutation + index-face rerank tolerance, the 宁漏勿错 P0 structural floors) — "
  "now lives in the CLOSED scd daemon behind two new ops: face_plan {face,...} -> "
  "{prompt, meta} and face_parse {face, raw, ...} -> the parsed decision (a parse "
  "miss returns the floor INSIDE the daemon; it never fails the call). The shell "
  "modules (predigest / tiering / tagger / rerank / page-llm / the bundle's "
  "compactLedgerStage) are thin transports: send the raw ingredients, call the "
  "host LLM with the daemon-built prompt, hand the raw reply back. A recipe-call "
  "miss degrades exactly like an LLM miss (no data drop, no block). The prompts "
  "are verbatim ports of the 0.2.6 shell strings (byte-stable behavior); the Go "
  "test vectors mirror the JS test corpus (go/daemon/llmface_test.go). The scd "
  "binaries are NEW (rebuilt from the dev tree; the 0.2.2..0.2.6 bins were "
  "shell-only-carried).")
d["build"]["go"] = "go1.22.5 (cross-compiled from the phone PRoot, CGO off)"
bins = {}
for t in ["linux-amd64", "linux-arm64", "darwin-amd64", "darwin-arm64"]:
    p = "/root/workspace/build-0.2.7/scd/scd-" + t
    bins["releases/scd-" + t] = "sha256:" + hashlib.sha256(open(p, "rb").read()).hexdigest()
d["binaries"] = bins
dom = d.setdefault("dist_only_modifications", [])
dom.append("0.2.7: the recipe move (the face_plan / face_parse ops + the 5 template/parse ports in the closed daemon; the shell keeps the transport + the floors). The schemastery probe + the empty-branch config inherit from 0.2.6.")
json.dump(d, open(sp, "w"), indent=2); open(sp, "a").write("\n")
print("FULL release.json: the 0.2.7 full-variant provenance + the NEW binary shas")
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
echo "RC1HOST cordis.patch.yml: the aligned (non-empty) config (the 0.2.6 branch, inherited)"
python3 - "$R/release.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p))
d["variant"] = "rc1host"; d["engines_dsh"] = ">=0.2.2-rc.1"
d["source"]["note"] += " 0.2.7 RC1HOST = the phone-generation variant: the SAME post-move shell as the FULL variant + the aligned non-empty cordis.patch.yml (the 0.2.6 branch, inherited) + the NEW recipe-carrying scd binaries."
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
    [ -f "$SCDB" ] || { echo "MISSING 0.2.7 binary $SCDB (rebuild: cd go && for t in linux-amd64 linux-arm64 darwin-amd64 darwin-arm64; do CGO_ENABLED=0 GOOS=\${t%%-*} GOARCH=\${t#*-} go build -trimpath -ldflags '-s -w' -o $BIN/scd-\$t ./daemon; done)"; exit 1; }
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
#       3-line tool-card patch), parameterized to 0.2.7 ─────────────────────
echo "=== DSHGO: build-0.2.7-dshgo (dev tree scripts/build-dshgo.mjs, SC_VERSION=0.2.7) ==="
SC_VERSION=0.2.7 SC_BASE_TARBALL="$STG/$V-rc1host-linux-arm64.tar.gz" \
  node "$DEV/../scripts/build-dshgo.mjs"
cp "$DEV/../dshgo-out/dsh-supercompress-0.2.7-dshgo-linux-arm64.tar.gz" "$STG/"

# ── 9. SHA256SUMS (the new rows; the publishing step appends to the branch's) ─
cd "$STG"; : > SHA256SUMS.new
for f in dsh-supercompress-0.2.7-*.tar.gz; do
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
