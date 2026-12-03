#!/bin/sh
# dsh-supercompress public installer (unix): fetch the current platform's
# tarball from the dist repo's releases branch, verify the checksum, extract.
# Then follow the README's install step in your DSH host (profile dir / the
# dsh CLI).
#
# Usage: install.sh [version] [variant]
#   (no args)        newest version, the host-generation-matched variant
#   install.sh 0.2.0 that exact version, auto-detected variant
#   install.sh 0.2.0 rc1host   force the RC1HOST variant (the rc.1 phone host)
#   install.sh 0.2.0 full      force the FULL variant (the rc.5+ host)
#   install.sh 0.2.6 dshgo    the DSHGO variant (the dsh-go APP-native phone
#   format: native panel / strip / tool cards; phone-only, linux-arm64 PRoot)
#
# VARIANT (host generation): the 0.2.0+ dist ships two host-generation builds
# (the dsh-tools export + the llm/tokenMeter DI tokens differ between the rc.1
# phone host and the rc.5+ host). Auto-detect: read the local DSH host version
# (`dsh --version`), the rc generation < 5 -> rc1host, else full. Pass the
# second arg to override (the phone proot where `dsh` is not on PATH: the
# default falls back to full — pass `rc1host` explicitly there).
#
# dsh-Go phone host (the spec install, 0.2.7+): on a phone (detected via
# /etc/dsh-app/runtime.json, $DSH_HOME/dsh-go, or the rc.1 host generation)
# the installer extracts into $DSH_HOME/dsh-go/plugins/ (the dsh-go plugin
# dir — the spec location, preserved across an engine reset) and auto-registers
# every package into the phone's web profile via `dsh plugin --profile web add`.
# Desktop / SSH hosts keep the classic extract-in-cwd + manual next-steps.
#
# Note: the package itself carries NO install scripts (the security posture —
# the host side executes nothing beyond the normal plugin load). This script
# only fetches + verifies + extracts (+ on the phone, adds the profile link);
# the desktop wiring is yours (README).
set -eu
BASE="https://raw.githubusercontent.com/stennyc/dsh-supercompress-dist/releases"
TS="$(date +%s)"   # the cache-buster: a raw.githubusercontent CDN edge can serve
# a STALE SHA256SUMS / tarball for minutes after a publish — every fetch below
# carries ?$TS (the per-run unique query forces the fresh edge lookup).
ARG_VER="${1:-}"
ARG_VARIANT="${2:-}"
VER="$ARG_VER"

if [ -z "$VER" ]; then
  # the newest version line on the branch (any target / any variant's row;
  # every version ships all four targets x both variants).
VER=$(curl -fsSL "$BASE/SHA256SUMS?$TS" \
    | sed -n 's/.* dsh-supercompress-\([0-9][0-9.]*\)-\(full\|rc1host\|dshgo\)-\(linux-x64\|linux-arm64\|darwin-x64\|darwin-arm64\)\.tar\.gz$/\1/p' \
    | sort -u | tail -1)
fi
[ -n "$VER" ] || { echo "no version found on the releases branch" >&2; exit 1; }

# ── the host-generation variant ──────────────────────────────────────────────
VARIANT="$ARG_VARIANT"
if [ -z "$VARIANT" ]; then
  # auto-detect from the local DSH host version: the rc generation < 5 = the
  # rc.1 phone host -> rc1host; else (rc.5+ / stable) -> full.
  DSHVER="$(dsh --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+(-rc\.[0-9]+)?' | head -1 || true)"
  RCGEN="$(printf '%s' "$DSHVER" | sed -n 's/.*rc\.\([0-9][0-9]*\).*/\1/p')"
  if [ -n "$RCGEN" ]; then
    if [ "$RCGEN" -lt 5 ]; then VARIANT="rc1host"; else VARIANT="full"; fi
  else
    VARIANT="full"   # no detectable rc marker (desktop / stable host default)
    echo "note: could not auto-detect the DSH host generation; defaulting to the FULL variant."
    echo "      on the rc.1 phone host (where `dsh` is not on PATH) run: $0 $VER rc1host"
  fi
fi
[ "$VARIANT" = "full" ] || [ "$VARIANT" = "rc1host" ] || [ "$VARIANT" = "dshgo" ] \
  || { echo "variant must be 'full', 'rc1host' or 'dshgo' (got: $VARIANT)" >&2; exit 1; }

OS=$(uname -s | tr '[:upper:]' '[:lower:]')
ARCH=$(uname -m)
case "$OS-$ARCH" in
  linux-x86_64|linux-amd64) TARGET="linux-x64" ;;
  linux-aarch64|linux-arm64) TARGET="linux-arm64" ;;
  darwin-x86_64|darwin-amd64) TARGET="darwin-x64" ;;
  darwin-arm64) TARGET="darwin-arm64" ;;
  *) echo "unsupported platform: $OS-$ARCH (the releases branch ships: linux-x64, linux-arm64, darwin-x64, darwin-arm64; Windows is not supported — the daemon uses syscall.Flock, Unix-only)" >&2; exit 1 ;;
esac

# the DSHGO variant is PHONE-ONLY: its native surfaces ride the dsh-go app's
# bridge (the phone's LOCAL engine), and its daemon binary is the linux-arm64
# PRoot build. A darwin / SSH host has no bridge (the native module degrades
# to inert) and could not run the arm64 daemon — use rc1host (data-plane) or
# full instead.
if [ "$VARIANT" = "dshgo" ] && [ "$TARGET" != "linux-arm64" ]; then
  echo "the DSHGO variant is phone-only (the dsh-go app's native surfaces need the" >&2
  echo "phone's local engine + the arm64 PRoot daemon binary)." >&2
  echo "on this host ($TARGET) use the RC1HOST variant (the data-plane build): $0 $VER rc1host" >&2
  exit 1
fi

# ── dsh-Go phone detection (the spec install location) ──────────────────────
# The phone proot: /etc/dsh-app/runtime.json exists, or the dsh-go area under
# DSH_HOME, or the rc.1 host generation. On a phone the packages must land in
# the spec plugin dir ($DSH_HOME/dsh-go/plugins/, preserved across an engine
# reset) and register into the web profile — not in a scratch cwd.
DSH_HOME="${DSH_HOME:-$HOME/.dsh}"
PHONE=0
if [ -f /etc/dsh-app/runtime.json ]; then
  PHONE=1
elif [ -d "$DSH_HOME/dsh-go" ]; then
  PHONE=1
else
  DSHVER2="$(dsh --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+(-rc\.[0-9]+)?' | head -1 || true)"
  RCGEN2="$(printf '%s' "$DSHVER2" | sed -n 's/.*rc\.\([0-9][0-9]*\).*/\1/p')"
  if [ -n "$RCGEN2" ] && [ "$RCGEN2" -lt 5 ]; then PHONE=1; fi
fi

DEST=""
if [ "$PHONE" = "1" ]; then
  DEST="$DSH_HOME/dsh-go/plugins"
  mkdir -p "$DEST"
  cd "$DEST"
  echo "phone host detected: installing into $DEST (the dsh-go spec plugin dir)"
fi

F="dsh-supercompress-$VER-$VARIANT-$TARGET.tar.gz"
echo "installing $F (variant: $VARIANT)"
curl -fL -o "$F" "$BASE/$F?$TS"
curl -fL -o SHA256SUMS "$BASE/SHA256SUMS?$TS"
if command -v sha256sum >/dev/null 2>&1; then
  grep " $F$" SHA256SUMS | sha256sum -c -
else
  WANT=$(grep " $F$" SHA256SUMS | cut -d' ' -f1)
  GOT=$(shasum -a 256 "$F" | cut -d' ' -f1)
  [ "$WANT" = "$GOT" ] || { echo "CHECKSUM MISMATCH for $F" >&2; exit 1; }
  echo "$F: checksum ok"
fi
rm -f SHA256SUMS
tar --no-absolute-names -xzf "$F"
rm -f "$F"
DIR="dsh-supercompress-$VER"
echo ""
echo "extracted: $(pwd)/$DIR"

# The panel halves (the dshgo variant): separate, platform-independent tarballs
# on the releases branch. The dsh-go bridge only discovers BARE entry names
# (the limits.js PKG regex), so the native surfaces ride standalone bare-name
# packages — install both so the phone's 起居郎 = engine + sc/ctx + 账本 in one
# go. (The 账本 half is its own package so the ui.json plugins.seats toggle can
# address it alone; owner 2026-12-01 split.)
PANEL_PKGS=""
NDIR=""
LDIR=""
if [ "$VARIANT" = "dshgo" ]; then
  # 0.2.43 (the 复盘 round-3 fix): the panel halves used to be HARDCODED
  # (the native 0.3.0, the ledger 0.1.0) — the releases-branch publishes
  # track their own versions, so the phone install silently pinned STALE
  # panel halves. Resolve the NEWEST version of each half from the SUMS
  # (the same numeric sort the main version uses).
  curl -fL -o SUMS "$BASE/SHA256SUMS?$TS"
  NVER=$(grep -oE "native-[0-9]+\.[0-9]+(\.[0-9]+)*" SUMS | sed "s/^native-//" | sort -uV | tail -1)
  LVER=$(grep -oE "ledger-[0-9]+\.[0-9]+(\.[0-9]+)*" SUMS | sed "s/^ledger-//" | sort -uV | tail -1)
  [ -n "$NVER" ] && [ -n "$LVER" ] || { echo "the SUMS carries no panel-half row" >&2; exit 1; }
  NDIR="dsh-supercompress-dshgo-native-$NVER"
  LDIR="dsh-supercompress-dshgo-ledger-$LVER"
  PANEL_PKGS="$NDIR $LDIR"
  for P in $PANEL_PKGS; do
    echo "also fetching the panel half: $P (newest published)"
    curl -fL -o "$P.tar.gz" "$BASE/$P.tar.gz?$TS"
    if command -v sha256sum >/dev/null 2>&1; then
      grep " $P.tar.gz$" SUMS | sha256sum -c -
    else
      WANT=$(grep " $P.tar.gz$" SUMS | cut -d' ' -f1)
      GOT=$(shasum -a 256 "$P.tar.gz" | cut -d' ' -f1)
      [ "$WANT" = "$GOT" ] || { echo "CHECKSUM MISMATCH for $P.tar.gz" >&2; exit 1; }
      echo "$P.tar.gz: checksum ok"
    fi
    tar --no-absolute-names -xzf "$P.tar.gz"
    rm -f "$P.tar.gz"
    echo "extracted the panel half: $(pwd)/$P"
  done
  rm -f SUMS
fi

# ── registration ─────────────────────────────────────────────────────────────
if [ "$PHONE" = "1" ] && command -v dsh >/dev/null 2>&1; then
  echo ""
  echo "registering into the web profile ..."
  dsh plugin --profile web add "$DEST/$DIR"
   for P in "$NDIR" "$LDIR"; do [ -n "$P" ] && dsh plugin --profile web add "$DEST/$P"; done
  echo ""
  echo "registered. restart the engine (the App's 引擎 page) to load the plugin."
else
  echo ""
  echo "next (in your DSH host): add the extracted directory as a file: dependency in your profile's package.json:"
  echo "  cd <your-dsh-profile-dir>"
  echo "  pnpm add $(pwd)/$DIR"
  echo "or, on a dsh-Go host:  dsh plugin --profile <your-app-profile> add $(pwd)/$DIR"
  echo "then reload the plugin (desktop: restart the DSH host process)."
  if [ -n "$NDIR" ]; then
    echo ""
    echo "install BOTH (one command each; the host side runs nothing else — the package carries no"
    echo "install scripts):"
    echo "  dsh plugin --profile <your-app-profile> add $(pwd)/$DIR"
    echo "  dsh plugin --profile <your-app-profile> add $(pwd)/$NDIR"
    echo "the native surfaces appear in the app only where the dsh-go bridge runs (the phone's local"
    echo "engine); elsewhere they degrade out (the web island + the 在网页版打开 fallback remain)."
    echo "optional P5 engine takeover (the 0-LLM compact-ledger): follow docs/P5_PHONE_AGENT_BRIEF.md"
    echo "in the main package (the phone agent writes the profile-layer group re-declaration per phone)."
  fi
fi
# ── the @deepseek-ai reverse-symlink bridge (the P5-brief §1 "decisive
# risk", owner 2026-12-01): the closed shell's top-level static imports
# (bundle.js's `@deepseek-ai/dsh-tools` + the schemastery fallback) resolve
# UPWARD from the linked plugin dir; the host tree is NOT in that path, so
# without the bridge the main bundle fails to activate ("1 entry did not
# activate"). One shared reverse symlink at the plugins layer (the same host
# files — one module instance, no instanceof split; version-agnostic).
if [ "$PHONE" = "1" ]; then
  BRIDGE="$DEST/node_modules/@deepseek-ai"
  if [ -e "$BRIDGE" ]; then
    echo "bridge: $BRIDGE already present"
  else
    BTARGET=""
    for C in "/opt/dsh/node_modules/@deepseek-ai" \
      "$(grep -oE '/[A-Za-z0-9_./-]*node_modules/@deepseek-ai/dsh/' /usr/local/bin/dsh 2>/dev/null | head -1 | sed 's|/dsh/$||')"; do
      if [ -d "$C" ]; then BTARGET="$C"; break; fi
    done
    if [ -n "$BTARGET" ]; then
      mkdir -p "$DEST/node_modules"
      ln -sfn "$BTARGET" "$BRIDGE"
      echo "bridge: $BRIDGE -> $BTARGET (the P5-brief §1 reverse-symlink; shared by every plugin under $DEST)"
    else
      echo "bridge: no host-tree @deepseek-ai found — the main bundle will not activate until one exists"
    fi
  fi
fi
# ── P5 engine takeover (auto, owner ruling 2026-12-01: 桥 + P5 影子都自动) ───
# Shadow every host agent preset's compaction-basic row onto the supercompress
# engine, reading the preset blocks LIVE from the host's own preset library
# (hostRoot/dsh-web-app/presets/*.patch.yml) so they track the installed host
# version (never a stale shipped template). Idempotent: the generated section
# is bounded by markers; a re-install refreshes it without touching the owner's
# other profile content. Opt-out: DSH_SC_NO_P5=1. (Shell twin of the
# install-node.mjs applyP5Shadow — same markers, same P5 keys.)
if [ "$PHONE" = "1" ] && [ -z "$DSH_SC_NO_P5" ] && command -v node >/dev/null 2>&1; then
  DSH_HOME="$DSH_HOME" node - <<'P5'
const fs = require("fs"), path = require("path");
const exists = (p) => { try { return fs.statSync(p).isDirectory(); } catch { return false; } };
const cands = ["/opt/dsh/node_modules/@deepseek-ai"];
try { const m = fs.readFileSync("/usr/local/bin/dsh", "utf8").match(/(\/[^\s"]*node_modules\/@deepseek-ai)\/dsh\//); if (m) cands.push(m[1]); } catch {}
const hostRoot = cands.find(exists);
if (!hostRoot) { console.log("P5: no host-tree @deepseek-ai found — skipping the P5 shadow (the host default engine stays)."); process.exit(0); }
const presetsDir = path.join(hostRoot, "dsh-web-app", "presets");
let files;
try { files = fs.readdirSync(presetsDir).filter((f) => f.endsWith(".patch.yml")).sort(); }
catch { console.log("P5: no host preset library at " + presetsDir + " — skipping the P5 shadow."); process.exit(0); }
const P5_NAME = "name: '@stennyc/dsh-supercompress/engine'";
const P5_KEYS = ["auto: true", "thresholdRatio: 0.95", "headroomTokens: 32768", "retainRatio: 0.2", "liveUserTrim: false", "maxTokens: 65536"];
const blocks = [];
for (const f of files) {
  const raw = fs.readFileSync(path.join(presetsDir, f), "utf8").split("\n");
  const start = raw.findIndex((l) => /^\s*- id: preset-/.test(l));
  if (start < 0) continue;
  const ind = raw[start].length - raw[start].trimStart().length;
  const bl = raw.slice(start).map((l) => (l.startsWith(" ".repeat(ind)) ? l.slice(ind) : l));
  const out = [];
  for (let i = 0; i < bl.length; i++) {
    out.push(bl[i]);
    if (bl[i].trim() === "- id: compaction-basic" && i + 1 < bl.length &&
        bl[i + 1].trim().startsWith("name: '@deepseek-ai/dsh-compaction-basic'")) {
      const pad = " ".repeat(bl[i + 1].length - bl[i + 1].trimStart().length);
      out.push(pad + P5_NAME, pad + "config:");
      for (const k of P5_KEYS) out.push(pad + "  " + k);
      i++;
    }
  }
  blocks.push(out.join("\n"));
}
if (blocks.length === 0) { console.log("P5: no preset blocks found — skipping."); process.exit(0); }
const section =
  "\n# >>> dsh-supercompress P5 shadow (auto at install, owner ruling 2026-12-01):\n" +
  "# every host agent preset's compaction-basic -> the supercompress engine\n" +
  "# (0-LLM ledger summarizer + the P0 write-before-compress gate). Read live from the\n" +
  "# host preset library (" + presetsDir + "), so it tracks the installed host version.\n" +
  "# Re-run the installer to refresh. Reversible: delete this marked section + engine restart.\n" +
  "# >>> generated blocks >>>\n" +
  blocks.join("\n") + "\n" +
  "# <<< generated blocks <<<\n" +
  "# <<< dsh-supercompress P5 shadow\n";
const patch = path.join(process.env.DSH_HOME, "profiles", "web", "cordis.patch.yml");
let cur = "";
try { cur = fs.readFileSync(patch, "utf8"); } catch {}
const OPEN = "# >>> dsh-supercompress P5 shadow", CLOSE = "# <<< dsh-supercompress P5 shadow";
const oi = cur.indexOf(OPEN), ci = cur.indexOf(CLOSE);
if (oi >= 0 && ci >= oi) cur = cur.slice(0, oi) + cur.slice(ci + CLOSE.length).replace(/\n{2,}$/, "\n");
if (!cur.endsWith("\n")) cur += "\n";
fs.mkdirSync(path.dirname(patch), { recursive: true });
fs.writeFileSync(patch, cur + section + "\n");
console.log("P5: shadowed " + blocks.length + " preset(s) (" + files.join(", ") + ") in " + patch);
P5
fi
if [ "$VARIANT" = "rc1host" ]; then
  echo ""
  echo "variant note: this is the RC1HOST build (the rc.1 host generation). The LLM + tokenMeter"
  echo "faces run their deterministic floor here — on rc.1 the core window compaction is data-plane"
  echo "only (ledger/recall/drill). For the full feature set, use the FULL variant on an rc.5+ host."
fi
