# dsh-supercompress (closed-source distribution)

Reversible session-context compression + on-demand BM25 recall for the DSH
agent: a Go data-plane daemon (`scd`, the persistent session ledger, the
BM25 recall + the compact-ledger faces) behind a thin JS Cordis shell.

This repo is the **closed-source distribution** — the plugin ships as
compiled artifacts only: the daemon as per-platform native binaries, the
shell as the built JS modules. No development source is distributed.
Provenance (source commit, binary sha256s, dist-only modifications) is in
[release.json](release.json); the same file ships inside every tarball.

## Supported platforms

| platform | target | binary inside the tarball |
|---|---|---|
| Linux x86-64 | `linux-x64` | `bin/scd` (ELF, x86-64, static) |
| Linux ARM64 | `linux-arm64` | `bin/scd` (ELF, aarch64, static) |
| macOS Intel | `darwin-x64` | `bin/scd` (Mach-O, x86_64) |
| macOS Apple Silicon | `darwin-arm64` | `bin/scd` (Mach-O, arm64) |
| **Windows x86-64** | `windows-x64` | `bin/scd.exe` (PE, x86-64, static — the **desktop lane** only, see below) |

Windows **is supported by the desktop lane** (owner 2026-12-14): the
cross-process lock layer is ported to windows in the source trunk
(`go/lock_windows.go` — the kernel32 `LockFileEx` leg, lazily resolved,
the same fail-open contract as the unix `Flock` leg; this dist's
0.1.0-era "Windows is not supported" note pre-dates the port). The
windows-x64 artifact ships as the **`-desktop` lane build only**
(`dsh-supercompress-0.1.1-desktop-windows-x64.tar.gz`) — the
`full` / `rc1host` channels (the pc / phone streams) remain unix-only.

## Requirements

- A DSH host with the `@deepseek-ai/dsh-*` packages in the host install
  (the host provides them — the peer note under Install).
- Node >= 20 to run the shell; the daemon binary is native — no toolchain
  needed.

## Host-generation variants (0.2.0+)

The 0.2.0+ dist ships **two host-generation builds** (the KB tutorial's
双代际 build): the `@deepseek-ai/dsh-*` packages and the DI token
vocabulary differ between the **rc.1** host generation (the dsh-Go phone
proot) and the **rc.5+** host generation (the desktop / the newer phone
engines). Concretely the rc.1 generation's `dsh-tools` has no
`ToolContextUnavailableError` export — handled by a namespace import +
fallback (`bundle.js` top), so one static build loads + activates on both
generations.

LLM availability is **not** a generation line: the LLM + meter faces resolve
`ctx.llm` / `ctx.tokenMeter` **when the host provides them** and fall to a
coded deterministic floor only on a transient LLM miss (fail-open — the floor
never drops data). A phone host wired with an LLM provider (e.g.
`dsh-llm-pi-ai` + a custom route) **does** provide `ctx.llm` — verified live
on the 0.2.2-rc.1 phone proot (182 `digest_ref:pre40` LLM pre-digest rows in
one session: the 40% pre-digest face ran the real model, not the floor). So
"rc.1 ⇒ no LLM" is not a hard rule — the same binary runs the host's real LLM
on any host that exposes `ctx.llm`. (Historical note: an earlier revision of
this table described the rc.1 build as "LLM faces run their coded
deterministic floor"; that assumed rc.1 hosts never expose `ctx.llm`, which a
phone host with an LLM provider does not hold.)

> **2026-12-02 re-verification (owner, on the current rc.1 phone proot with
> `dsh-supercompress` 0.2.22):** the data-plane ledger of one active session
> holds **4383 `provenance:model` rows** and **3965 `digest_ref:pre40` LLM
> digests** (natural-language key-fact summaries from the 40% pre-digest face
> — e.g. "Cloning failed; need to verify repository existence"), plus a
> cache-keeper heartbeat that actually called the LLM (a `beat` with
> `ok:true`, streaming chunks `block-start / reasoning-delta / usage /
> finish:max-tokens`). The LLM faces are decisively live on this host; the
> deterministic floor is only the transient-miss fallback, never a
> generation limit.

| variant | filename marker | host generation | feature set |
|---|---|---|---|
| `full` | `dsh-supercompress-<v>-full-<plat>.tar.gz` | rc.5+ | every face active (window compaction + LLM digest/tiering/rerank + all data-plane) |
| `rc1host` | `dsh-supercompress-<v>-rc1host-<plat>.tar.gz` | rc.1 | the data-plane faces (ledger / recall / `sc_drill`) **plus** the LLM faces, which run the host's real `ctx.llm` when the host provides it (the deterministic floor is only the transient-miss fallback, not a generation limit); no window compaction on rc.1 |

The installers auto-detect the host generation (`dsh --version` → the rc
generation < 5 ⇒ `rc1host`, else `full`); pass the variant explicitly to
override (the phone proot where `dsh` is not on PATH: pass `rc1host`).

## The DSH Desktop lane (0.1.1-desktop, owner 2026-12-14)

The **DSH Desktop application host** (the `dsh-desktop` Electron app,
0.2.2-rc.3 host generation — a third host generation beside the rc.1
phone and the rc.5+ pc streams) gets its own lane build:

| | the desktop lane |
|---|---|
| artifact | `dsh-supercompress-0.1.1-desktop-windows-x64.tar.gz` (windows-x64 only; `releases` branch) |
| version marker | `0.1.1-desktop` — a **SEMVER PRERELEASE** (0.1.1-desktop < 0.1.1): a "pick highest release" install script keeps the bare releases for the other generations; the desktop artifact is chosen **by name** |
| host gate | `engines.dsh >=0.2.2-rc.3 <0.3.0-0` in the package manifest |
| hardenings | the silent windows spawn (`windowsHide` + the `.exe`-suffixed daemon name fallback: the row's `daemonPath: ./bin/scd` resolves to `bin/scd.exe`), and the **store-home auto-detect**: an empty patch-row `storePath` probes candidate homes (`$DSH_HOME/dsh-supercompress` first — the host's own home when injected — then `~/.dsh-supercompress`, the windows `%APPDATA%` app-data home, a last-resort dot-dir; first fully-writable wins — zero behavior change on a normal machine). A non-empty value is the owner pin (verbatim; the selected home rides into the daemon via `DASHSC_STORE` + `DASHSC_SWEEP_LOG`) |
| P5 engine mount (opt-in) | the shipped fragment (`docs/p5-desktop-takeover.fragment.yml`) mounts the compaction engine via an **`insert:` list row** (`sc-compaction-engine` → `@stennyc/dsh-supercompress/engine`, the owner's P5 values). Verified rc.3 composition rules (2026-12-14): the host-managed patch disables `compaction-basic` explicitly and the loader OR-merges `disabled` flags — no user-layer row can re-enable it, and a new top-level row must use the `insert:` form (a plain new-id row is silently refused). The engine is **lazy-instantiated**: the audit lines (`module-loaded` / c-band / pre40) land on the first band hit (pressure ≥ t40 or `/compact`), not at boot |
| provenance | built from `stennyc/dsh-supercompress` **`split/desktop`** via `node scripts/stage-desktop.mjs` (the closed-build obfuscation + the cross-built `bin/scd.exe` + the public manifest rewrite); the SHA256SUMS ledger line on the `releases` branch |

Install (a DSH Desktop profile — the same manual flow as above, the
desktop tarball): extract, add the extracted dir as a `file:` dependency
in the desktop profile's `package.json` + the `dsh.profile.bundles`
entry, restart the host. On a hardened host where the per-app sandbox
denies the unsigned daemon the auto-detect candidates, pin the patch
row's `storePath` to a writable root (the lane's `scripts/pin-store.mjs`
does the BOM-free line surgery; **never** a PowerShell 5.1
`Set-Content -Encoding utf8` — that encodes UTF-8 *with* BOM and a BOM
in the host's JSON manifest takes the whole DSH Desktop down).

## Retired faces / retained data plane (why the recall code stays)

Two recall-related faces are **retired**, but the Go **data plane is
intentionally retained** (owner ruling: the 2026-11-27 clean sweep retired the
shell face and kept the data plane for parity / a future re-wire):

- **auto-recall face** (per-step top-k injection) — the shell ipc `recall()`
  method + the injection are GONE. The pull model (`sc_drill`) replaced it.
- **LLM rerank face** — removed as dead code (no live caller; the recall face
  that would have consumed it is retired).

What **stays** in the `scd` binary, dormant:

| file | what it carries | why kept |
|---|---|---|
| `go/recall.go` | the BM25 `Recaller` + the shared core `Window` / `EstTokens` / `Segment` types | the types are used by the **live** `distill` / `compact_ledger` faces — the file cannot be deleted wholesale |
| `go/rerank.go` | `RerankGate` / `RerankCacheKey` (the deterministic recall-reorder gate) | retired data plane, parity |
| `go/fingerprint.go` | `QueryFingerprint` (the CJK-safe Jaccard key) | the recall-reuse + data plane |
| `go/reuse_sidecar.go` | `ReuseSidecar` (the R1 cross-process recall reuse) | the recall data plane |
| `daemon/main.go` `case "recall"` | the `recall` cmd handler | **dozens of the daemon's data-plane tests drive it for setup** — deleting it breaks the test suite |

Status: **dormant** — no live shell caller reaches the `recall` cmd or the
rerank gate; they exist for parity and a possible future re-wire, and because
the shared core types + the test suite depend on them. Not dead weight to be
swept: removing the data plane is a larger refactor (extract `Window` /
`EstTokens` / `Segment` into their own file + rewrite the dozen test setups),
deliberately **not** part of the clean sweep.

## The two-store tier model (why "P0-only" and "P1/P2" coexist)

The data plane is **two stores with different on-disk tier behavior** — the
source of the "P0-only vs P1/P2" confusion (verified against live sessions:
the main ledger held `P0/P1/P2 = 117/388/40` for one session; its model
sidecar was all-P0 for its model segments).

| store | file | on-disk tier | P1 / P2 |
|---|---|---|---|
| main shard / compact ledger | `<sid>.jsonl` | **P0 / P1 / P2** | P2 is **durable on disk** — a `demote` (`SetTier`) rewrites the row |
| model sidecar — model-segment rows | `<sid>.model.jsonl` | **P0 floor** (persist-then-refine) | P1/P2 are **in-memory only** for the model segments — the on-disk byte stays P0 ("never re-tier on replay", the scdata locked invariant) |
| model sidecar — digest-ref rows | `<sid>.model.jsonl` | the row's own tier | a **separate row kind** (the digest backfill / `sc_digest` face), written via a different path — these MAY carry P1/P2 on disk |

- The persist-then-refine invariant (`model_store.go`): at ingest the
  **model-segment** disk row is always written `tier="P0"` (`diskSeg.Tier =
  "P0"`, "the byte contract stays P0"). The caller's refined P1/P2 tier is
  the **runtime** truth (the `tag` cmd's `SetTier` on the main-shard handle);
  the sidecar row's in-memory `Tier` mirrors it, but the on-disk byte stays
  P0, so a cold restart replays to the P0 floor. `ModelStore.SetTier` mutates
  the in-memory tier only (no disk write) — that is what keeps the byte
  contract P0.
- The `demote` (the wash / a 50-band pre-step) acts on the **main-shard**
  tier durably: `ShardStore.SetTier` delegates the P0-demotion to the shard's
  durable re-write **first** (the ⑨ demotion-face fix: the legacy order
  mutated memory before delegating, so the shard's own idempotence check
  short-circuited the durable re-write and a cold restart's replay restored
  the on-disk P0 — the demotion was lost). It never rewrites the model
  sidecar's P0 model-segment anchor.

So "P0-only" (the model-sidecar **model-segment** disk floor) and "P1/P2
exist" (the main-shard on-disk tier + the sidecar's in-memory refinement, and
the digest-ref rows) are **both true at once** — they refer to different
stores / different layers / different row kinds.

## The eviction waterlines (the cool-window design, 0.2.15)

The data-plane distill runs on every host compaction and evicts **by tier, at
a waterline of the ledger capacity** (`cap = contextWindow × capacityRatio`,
default 0.5 → half the host window). The waterlines are **fixed on the Go
4-band system (40/50/70/90) — no new waterline is introduced** (owner ruling
2026-12-02). The design intent: eviction is the "context-window cooling" leg —
evict EARLY so the window stays small and cheap (even a prefix-cache READ
token is billed, just cheaper), the evicted segments fold to **recallable
砍中间 stubs** in the compact ledger (the `c#N` blocks, the `sc_drill`
point-fetch / the 90-handoff re-inject), so the detail is re-fetchable.

| waterline | tier evicted | semantics | why |
|---|---|---|---|
| **50%** | P2 → P1 (earliest-seq first) | the **cool-window** leg | P1/P2 are process state / intermediate reasoning — evicting them early keeps the window small (low cost). The evicted stubs are recallable, and P1/P2 are not the model's "north star", so no direction loss. |
| **90%** | P0 (earliest-seq, non-structural) | the **P0 north-star** leg | P0 is the model's "north star" (the user instructions / goal / decisions the model orients on every step). Evicting P0 EARLY risked the model **losing direction** (the P0 folds to a 砍中间 stub, but the model must actively recall it to get the context back). So P0 stays resident until the window is TRULY over-pressured (90%). |
| **90% (R3 escape-hatch)** | P0-only, gated on the endpoint degrade-streak ≥ 3 + the cooldown | the **handoff lifeline** leg | the P0-only safety net when the host LLM endpoint is persistently degraded: it evicts the pending non-structural P0 down to the 90% line (a redundant safety net AT the 90% P0 band — the normal 90% band already evicts P0 there; R3 adds the resend-storm cooldown so the degrade-storm does not re-release the P0 in a tight loop). |

So the P1/P2 evict **early (50%, the cool-window leg)** and the P0 evicts
**late (90%, the north-star leg)** — the two legs are deliberately asymmetric
because their cost-of-loss is asymmetric (P1/P2 = process state, recallable,
no direction loss; P0 = the north star, direction-critical). All three
waterlines sit on existing Go 4-band lines — no new waterline.

The structural P0 floor (the `goal` / the `ledger` tail) is **never evicted**
even at the 90% band (the 90% band only opens the user-instruction P0,
`kind=segment`; the goal/ledger tail stays pinned). And the push-cap fallback
(P0 resident set ≤ 15% usable) is the last-resort P0 exit when the bands
evicted nothing. 宁漏勿错: an eviction miss degrades exactly like an LLM
miss — the 砍中间 stub is always populated, never dropped, never blocked.

## The dshgo variant (the dsh-go app-native format, 0.2.6-dshgo)

The phone build can also ship in the **dsh-go app's native plugin format**
(the app's own Flutter surfaces, instead of the web GUI's settings card
alone): the `package.json` `dshGo` manifest + a standalone native-half
module (a panel「压缩状态」with this-chat compact counts / tokens and a
「立即压缩」button that runs the host's `/compact`, a composer status
strip, the two static compact capsules) + native **tool cards** for
`sc_drill` / `sc_digest` (every host — the card rides the conversation
log), with the web client island kept as the fallback carrier. Data comes
from the host's own session events only (no daemon coupling, no new file
artifact on the phone; the in-memory "today" resets on an engine restart,
by design). The closed `bundle.js` stays byte-identical apart from the
3-line tool-card patch recorded in the package's `release-dshgo.json`;
without the dsh-go bridge the native module is inert.

Built by the packager `build-0.2.6-dshgo.sh` (the dev tree's reproducible
`scripts/build-dshgo.mjs`: the rc1host tarball + the dshgo overlay + the
3-line card patch) and PUBLISHED on the releases branch: on the phone
(linux-arm64 PRoot) run `sh install.sh 0.2.6 dshgo` (or the pure-node
installer below: `node install-node.mjs 0.2.6 dshgo`). The installer detects
the phone host, lands BOTH packages in `$DSH_HOME/dsh-go/plugins/` (the
dsh-go spec plugin dir — preserved across an engine reset) and auto-registers
them into the web profile — no manual `pnpm add` / `dsh plugin add` needed.
The variant is phone-only — the installer enforces the guard; on an
SSH/darwin host use `rc1host` instead.
The P5 engine takeover remains the profile-layer step
(`docs/P5_PHONE_AGENT_BRIEF.md`, shipped in the package). See
[CHANGELOG.md](CHANGELOG.md) (the `0.2.6-dshgo` entry) for the full
notes + the base tarball's pre-existing daemon-sha provenance gap it
records.

## Install

One-liner (the installer lives on the dist repo's main branch; it fetches
the host-generation-matched tarball + `SHA256SUMS` from the releases branch,
verifies, extracts; `[version]` and `[variant]` are optional):

```sh
# auto-detect the host generation (rc.1 -> rc1host, rc.5+ -> full):
curl -fsSL https://raw.githubusercontent.com/stennyc/dsh-supercompress-dist/main/install.sh | sh
# the rc.1 phone host (force the RC1HOST variant):
curl -fsSL https://raw.githubusercontent.com/stennyc/dsh-supercompress-dist/main/install.sh | sh -s -- 0.2.6 rc1host
```

**No curl/wget available?** (the dsh-Go phone proot userland: node is
preinstalled, the download tools are not) — the pure-node installer does the
fetch + the checksum (node:crypto) + the extract (tar). Its default variant
is `rc1host` (the phone); pass `full` for an rc.5+ host, `dshgo` for the
app-native phone format (phone-only, fetches BOTH packages):

```sh
node -e "fetch('https://raw.githubusercontent.com/stennyc/dsh-supercompress-dist/main/install-node.mjs').then(r=>r.arrayBuffer()).then(b=>require('fs').writeFileSync('/tmp/install-node.mjs', Buffer.from(b)))"
node /tmp/install-node.mjs            # newest version, the rc1host variant (the phone default)
node /tmp/install-node.mjs 0.2.6 dshgo  # the DSHGO variant (phone-only, the engine + the panel half)
node /tmp/install-node.mjs 0.2.6 full # the FULL variant (an rc.5+ host)
```

> **Phone hosts auto-register (both installers):** when the installer detects
> the dsh-Go phone ( `/etc/dsh-app/runtime.json`, `$DSH_HOME/dsh-go`, or the
> rc.1 host generation), it extracts into `$DSH_HOME/dsh-go/plugins/` — the
> dsh-go spec plugin dir, preserved across an engine reset — and runs
> `dsh plugin --profile web add` for every package itself. Desktop / SSH
> hosts keep the classic extract-in-cwd + manual next-steps flow.

Manual: download `dsh-supercompress-<version>-<variant>-<platform>.tar.gz`
(e.g. `dsh-supercompress-0.2.6-rc1host-linux-arm64.tar.gz`) from
https://github.com/stennyc/dsh-supercompress-dist/tree/releases and verify
with the branch's `SHA256SUMS`. The top-level directory inside every
tarball is `dsh-supercompress-<version>` (unified across variants). Then add
the extracted directory as a `file:` dependency in your DSH profile's
`package.json` and install:

```sh
cd <your-dsh-profile-dir>
pnpm add <path-to-extracted>/dsh-supercompress-<version>
```

> **Peer warning note:** when installing by path, pnpm prints "The linked
> dependency will not resolve the peer dependencies…" — the peers
> (`@deepseek-ai/cordis`, the `dsh-*` services, schemastery) are provided
> by the DSH host install. The warning is expected and harmless; the
> plugin loads from the host's tree.

Finally, the host must reload the plugin (restart the DSH host process).
The package carries **no install scripts** (`postinstall` etc.) — the host
side executes nothing beyond the normal plugin load.

## Configure

All knobs are the volatile config fields documented in the package's
`docs/DETAIL.md` (en) / `docs/DETAIL.zh.md` (zh). The shipped
`cordis.patch.yml` row mounts the bundle with an **empty config** — the
bundle's schemastery schema applies every `.default()` at validation, so a
fresh install starts from the schema defaults. Tune via the Web GUI's
Plugins settings card (the volatile knobs hot-apply, no restart) or by
restating keys in the patch row (patch replaces whole config, no merge —
the dsh-base contract). `daemonPath` / `storePath` stay patch-row fields —
point `daemonPath` at `./bin/scd` inside the package if you move the install.
Store root defaults to `~/.dsh-supercompress/session.jsonl` (per-user
isolated). The **desktop lane** ships an empty `storePath` (the
auto-detect probe chain; a machine pin is the owner's choice — see the
desktop-lane section).

## Uninstall

`pnpm remove @stennyc/dsh-supercompress` in the profile (on dsh-Go:
`dsh plugin --profile <profile> remove @stennyc/dsh-supercompress` + delete
the installed directory), then delete `~/.dsh-supercompress` if you also
want the local session ledger gone.

## Security posture

- The daemon is a closed binary: verify the release checksums
  (`SHA256SUMS` on the releases branch; per-tarball sha256 also in
  `release.json`) before use.
- The session ledger is local to your home; nothing leaves the machine.
- The package carries no install scripts.

## License

Proprietary / closed-source. See [LICENSE](LICENSE).
