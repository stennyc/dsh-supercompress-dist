#!/usr/bin/env node
// dsh-supercompress installer for environments without curl/wget (the dsh-Go
// phone proot userland: node is preinstalled, the download tools are not).
// Fetches the tarball + SHA256SUMS from the dist repo's releases branch over
// https (node's global fetch), verifies the checksum with node:crypto (no
// sha256sum binary needed), and extracts with tar.
//
// Usage:  node install-node.mjs [version] [variant]
//   no args        = the newest version, the host-generation-matched variant
//   0.2.0          = that exact version, auto-detected variant
//   0.2.0 rc1host  = that exact version, the RC1HOST variant (the rc.1 phone host)
//   0.2.0 full     = that exact version, the FULL variant (the rc.5+ host)
//   0.2.6 dshgo    = the DSHGO variant (the dsh-go APP-native phone format:
//   the data-plane engine + the standalone native-half panel package, both
//   registered; phone-only, linux-arm64 PRoot)
// The target platform is derived from the running node (arch + platform).
//
// dsh-Go phone host (the spec install, 0.2.7+): detected via
// /etc/dsh-app/runtime.json, $DSH_HOME/dsh-go, or the rc.1 host generation —
// the packages land under $DSH_HOME/dsh-go/plugins/ (the spec plugin dir,
// preserved across an engine reset) and auto-register into the web profile
// via `dsh plugin --profile web add`. Desktop / SSH hosts keep the classic
// extract-in-cwd + manual next-steps.
//
// VARIANT (host generation): the 0.2.0+ dist ships two host-generation builds
// (the dsh-tools export + the llm/tokenMeter DI tokens differ between the rc.1
// phone host and the rc.5+ host). The phone proot is the DEFAULT here
// (rc1host — the installer targets it); pass `full` for an rc.5+ host,
// `dshgo` for the app-native phone format (phone-only, fetches BOTH the
// engine + the panel half).
import { spawnSync } from "node:child_process";
import crypto from "node:crypto";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";

const BASE = "https://raw.githubusercontent.com/stennyc/dsh-supercompress-dist/releases";
const VER = process.argv[2] || "";
const VARIANT_ARG = process.argv[3] || "";

// platform -> the releases-branch target name
function targetName() {
  const p = process.platform, a = process.arch;
  if (p === "linux" && (a === "x64" || a === "amd64")) return "linux-x64";
  if (p === "linux" && (a === "arm64" || a === "aarch64")) return "linux-arm64";
  if (p === "darwin" && a === "arm64") return "darwin-arm64";
  if (p === "darwin" && a === "x64") return "darwin-x64";
  throw new Error("unsupported platform: " + p + "-" + a + " (the releases branch ships: linux-x64, linux-arm64, darwin-x64, darwin-arm64; Windows is not supported — the daemon uses syscall.Flock, Unix-only)");
}
const TARGET = targetName();

// resolve the host-generation variant: explicit arg > auto-detect > the
// node-only-installer default (rc1host — it targets the phone proot).
function resolveVariant() {
  if (VARIANT_ARG === "full" || VARIANT_ARG === "rc1host" || VARIANT_ARG === "dshgo") return VARIANT_ARG;
  try {
    const out = spawnSync("dsh", ["--version"], { encoding: "utf8" }).stdout || "";
    const m = out.match(/([0-9]+\.[0-9]+\.[0-9]+)-rc\.([0-9]+)/);
    if (m) {
      const gen = parseInt(m[2], 10);
      if (gen < 5) return "rc1host";
      return "full";
    }
  } catch { /* no dsh CLI on PATH — fall to the installer default */ }
  return "rc1host";
}
const VARIANT = resolveVariant();

// the DSHGO variant is phone-only (the dsh-go app's native surfaces need the
// phone's LOCAL engine + the arm64 PRoot daemon binary) — same guard as
// install.sh.
if (VARIANT === "dshgo" && TARGET !== "linux-arm64") {
  console.error("the DSHGO variant is phone-only (the dsh-go app's native surfaces need the phone's local engine + the arm64 PRoot daemon binary).");
  console.error("on this host (" + TARGET + ") use the RC1HOST variant (the data-plane build): node install-node.mjs " + (VER || "<version>") + " rc1host");
  process.exit(1);
}

// ── the dsh-Go phone host: the spec install location ─────────────────────────
// The phone proot: /etc/dsh-app/runtime.json exists, the dsh-go area under
// DSH_HOME, or the rc.1 host generation. On a phone the packages must land in
// the spec plugin dir ($DSH_HOME/dsh-go/plugins/ — preserved across an engine
// reset) and register into the web profile, not in a scratch cwd.
const DSH_HOME = process.env.DSH_HOME || path.join(os.homedir(), ".dsh");
function isPhone() {
  if (fs.existsSync("/etc/dsh-app/runtime.json")) return true;
  if (fs.existsSync(path.join(DSH_HOME, "dsh-go"))) return true;
  try {
    const out = spawnSync("dsh", ["--version"], { encoding: "utf8" }).stdout || "";
    const m = out.match(/rc\.([0-9]+)/);
    if (m && parseInt(m[1], 10) < 5) return true;
  } catch { /* no dsh CLI — the two filesystem checks already decided */ }
  return false;
}
const PHONE = isPhone();
const DEST = PHONE ? path.join(DSH_HOME, "dsh-go", "plugins") : process.cwd();
if (PHONE) {
  fs.mkdirSync(DEST, { recursive: true });
  console.log("phone host detected: installing into " + DEST + " (the dsh-go spec plugin dir)");
}

// ── the @deepseek-ai reverse-symlink bridge (the P5-brief §1 "decisive
// risk", owner 2026-12-01): the closed shell statically imports the host
// packages (bundle.js's top-level `import * as dshTools from
// "@deepseek-ai/dsh-tools"` + the schemastery fallback). Those resolve
// UPWARD from the linked plugin dir — the host tree (/opt/dsh on the phone
// PRoot) is NOT in that path, so without the bridge the main bundle fails
// to activate ("dsh: warning: 1 entry did not activate"). One shared reverse
// symlink at the plugins layer (the same host files — one module instance,
// no instanceof split; version-agnostic, outlives a 0.2.x bump).
function makeHostBridge(pluginsDir) {
  const linkDir = path.join(pluginsDir, "node_modules");
  const link = path.join(linkDir, "@deepseek-ai");
  if (fs.existsSync(link)) {
    console.log("bridge: " + link + " already present");
    return;
  }
  const exists = (p) => { try { return fs.statSync(p).isDirectory(); } catch { return false; } };
  const candidates = ["/opt/dsh/node_modules/@deepseek-ai"]; // the dsh-go phone PRoot host root
  // the dsh-app launcher shim names the host root; mine it (the nvm-style
  // desktop host ships its packages under its own prefix — same pattern):
  for (const shim of ["/usr/local/bin/dsh", process.env.DSH_SHIM || ""]) {
    if (!shim) continue;
    try {
      const m = fs.readFileSync(shim, "utf8").match(/(\/[^\s"]*node_modules\/@deepseek-ai)\/dsh\//);
      if (m) candidates.push(m[1]);
    } catch { /* not readable */ }
  }
  const target = candidates.find(exists);
  if (!target) {
    console.log("bridge: no host-tree @deepseek-ai found (tried: " + candidates.join(", ") + ") — the main bundle will not activate until one exists.");
    return;
  }
  fs.mkdirSync(linkDir, { recursive: true });
  fs.symlinkSync(target, link, "dir");
  console.log("bridge: " + link + " -> " + target + " (the P5-brief §1 reverse-symlink; shared by every plugin under " + pluginsDir + ")");
}

async function main() {
  // the ?t= cache-buster: a raw.githubusercontent CDN edge can serve a STALE
  // SHA256SUMS / tarball for minutes after a publish (observed 2026-12-01) —
  // a unique URL per run forces the fresh edge lookup.
const sumsUrl = BASE + "/SHA256SUMS?t=" + Date.now();
  const sums = (await (await fetch(sumsUrl)).text()).trim().split("\n");
  const versions = [...new Set(sums.map((l) => {
    const m = l.match(/dsh-supercompress-([0-9][0-9.]*)-(full|rc1host|dshgo)-(linux|darwin)-\w+\.tar\.gz/);
    return m ? m[1] : null;
  }).filter(Boolean))].sort((a, b) => a.localeCompare(b, undefined, { numeric: true })).pop();
  const version = VER || versions;

  // (filename, top-level dir) — the DSHGO variant ships TWO packages (the
  // dsh-go bridge only discovers BARE entry names; the native panel half is
  // the standalone bare-name package @stennyc/dsh-supercompress-dshgo).
  const jobs = [["dsh-supercompress-" + version + "-" + VARIANT + "-" + TARGET + ".tar.gz", "dsh-supercompress-" + version]];
  if (VARIANT === "dshgo") jobs.push(["dsh-supercompress-dshgo-native-0.1.0.tar.gz", "dsh-supercompress-dshgo-native-0.1.0"]);

  for (const [file, dir] of jobs) {
    const line = sums.find((l) => l.trimEnd().endsWith("  " + file) || l.includes("  " + file));
    if (!line) { console.error("no checksum row for " + file); process.exit(1); }
    const want = line.trim().split(/\s+/)[0];
    console.log("fetching " + file + " (variant: " + VARIANT + ") ...");
    const buf = Buffer.from(await (await fetch(BASE + "/" + file + "?t=" + Date.now())).arrayBuffer());
    const got = crypto.createHash("sha256").update(buf).digest("hex");
    if (got !== want) { console.error("CHECKSUM MISMATCH for " + file); process.exit(1); }
    console.log(file + ": checksum ok");
    const tmp = path.join(os.tmpdir(), file);
    fs.writeFileSync(tmp, buf);
    const r = spawnSync("tar", ["-xzf", "--no-absolute-names", tmp, "-C", DEST], { stdio: "inherit" });
    if (r.status !== 0) { console.error("tar extraction failed (is tar available in this environment?)"); process.exit(1); }
    fs.unlinkSync(tmp);
    console.log("extracted: " + path.join(DEST, dir));
  }

  // registration: on the phone, wire every package into the web profile
  // (the dsh-Go host's profile); desktop keeps the manual next-steps.
  if (PHONE) {
    // The @deepseek-ai reverse-symlink bridge (P5-brief §1): without it the
    // main bundle's top-level host imports miss and the entry fails to
    // activate. Create it in the same step as the install.
    makeHostBridge(DEST);
    try {
      for (const [, dir] of jobs) {
        const r = spawnSync("dsh", ["plugin", "--profile", "web", "add", path.join(DEST, dir)], { stdio: "inherit" });
        if (r.status !== 0) { console.error("registration failed for " + dir + " (dsh CLI exit " + r.status + ")"); process.exit(1); }
      }
      console.log("");
      console.log("registered into the web profile. restart the engine (the App's 引擎 page) to load the plugin.");
    } catch {
      console.log("");
      console.log("next: on a dsh-Go host run (one command per package):");
      for (const [, dir] of jobs) console.log("  dsh plugin --profile <your-app-profile> add " + path.join(DEST, dir));
    }
  } else {
    console.log("");
    console.log("next: add the directory as a file: dependency in your DSH profile's package.json (pnpm add <path>), or on a dsh-Go host: dsh plugin --profile <your-app-profile> add <path>");
    if (VARIANT === "dshgo") {
      console.log("the DSHGO variant ships TWO packages (the bare-name native half — the dsh-go bridge only discovers bare entries) — install both:");
      for (const [, dir] of jobs) console.log("  dsh plugin --profile <your-app-profile> add " + path.join(DEST, dir));
    }
  }
  if (VARIANT === "rc1host") {
    console.log("");
    console.log("variant note: this is the RC1HOST build (the rc.1 host generation). The LLM + tokenMeter faces run");
    console.log("their deterministic floor here — on rc.1 the core window compaction is data-plane only (ledger/recall/drill).");
    console.log("For the full feature set, use the FULL variant on an rc.5+ host: node install-node.mjs " + version + " full");
  }
}
main().catch((e) => { console.error(e.message || e); process.exit(1); });
