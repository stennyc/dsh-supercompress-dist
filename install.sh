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
# Note: the package itself carries NO install scripts (the security posture —
# the host side executes nothing beyond the normal plugin load). This script
# only fetches + verifies + extracts; the host wiring is yours (README).
set -eu
BASE="https://raw.githubusercontent.com/stennyc/dsh-supercompress-dist/releases"
ARG_VER="${1:-}"
ARG_VARIANT="${2:-}"
VER="$ARG_VER"

if [ -z "$VER" ]; then
  # the newest version line on the branch (any target / any variant's row;
  # every version ships all four targets x both variants).
  VER=$(curl -fsSL "$BASE/SHA256SUMS" \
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

F="dsh-supercompress-$VER-$VARIANT-$TARGET.tar.gz"
echo "installing $F (variant: $VARIANT)"
curl -fL -o "$F" "$BASE/$F"
curl -fL -o SHA256SUMS "$BASE/SHA256SUMS"
if command -v sha256sum >/dev/null 2>&1; then
  grep " $F$" SHA256SUMS | sha256sum -c -
else
  WANT=$(grep " $F$" SHA256SUMS | cut -d' ' -f1)
  GOT=$(shasum -a 256 "$F" | cut -d' ' -f1)
  [ "$WANT" = "$GOT" ] || { echo "CHECKSUM MISMATCH for $F" >&2; exit 1; }
  echo "$F: checksum ok"
fi
rm -f SHA256SUMS
tar -xzf "$F"
rm -f "$F"
DIR="dsh-supercompress-$VER"
echo ""
echo "extracted: $(pwd)/$DIR"
echo ""
echo "next (in your DSH host): add the extracted directory as a file: dependency in your profile's package.json:"
echo "  cd <your-dsh-profile-dir>"
echo "  pnpm add $(pwd)/$DIR"
echo "or, on a dsh-Go host:  dsh plugin --profile <your-app-profile> add $(pwd)/$DIR"
echo "then reload the plugin (desktop: restart the DSH host process)."
if [ "$VARIANT" = "rc1host" ]; then
  echo ""
  echo "variant note: this is the RC1HOST build (the rc.1 host generation). The LLM + tokenMeter"
  echo "faces run their deterministic floor here — on rc.1 the core window compaction is data-plane"
  echo "only (ledger/recall/drill). For the full feature set, use the FULL variant on an rc.5+ host."
fi
if [ "$VARIANT" = "dshgo" ]; then
  echo ""
  echo "variant note: this is the DSHGO build (the dsh-go APP-native phone format). It ships as"
  echo "TWO tarballs, because the dsh-go bridge only discovers BARE entry names — the engine (this"
  echo "package: the data plane + the P5 engine row + the sc_drill / sc_digest tool cards) and the"
  echo "native UI half (the 压缩状态 / 上下文 panels + the composer strip + the 立即压缩 row)"
  echo "are the standalone bare-name package @stennyc/dsh-supercompress-dshgo. Install both below so"
  echo "the phone's 起居郎 = engine + panel in one go."
  # the panel half: a separate, platform-independent tarball on the releases branch.
  NARF="dsh-supercompress-dshgo-native-0.1.0.tar.gz"
  NDIR="dsh-supercompress-dshgo-native-0.1.0"
  echo "also fetching the panel half: $NARF"
  curl -fL -o "$NARF" "$BASE/$NARF"
  curl -fL -o SHA256SUMS "$BASE/SHA256SUMS"
  if command -v sha256sum >/dev/null 2>&1; then
    grep " $NARF$" SHA256SUMS | sha256sum -c -
  else
    WANT=$(grep " $NARF$" SHA256SUMS | cut -d' ' -f1)
    GOT=$(shasum -a 256 "$NARF" | cut -d' ' -f1)
    [ "$WANT" = "$GOT" ] || { echo "CHECKSUM MISMATCH for $NARF" >&2; exit 1; }
    echo "$NARF: checksum ok"
  fi
  rm -f SHA256SUMS
  tar -xzf "$NARF"
  rm -f "$NARF"
  echo "extracted the panel half: $(pwd)/$NDIR"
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
