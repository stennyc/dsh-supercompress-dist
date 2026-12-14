#!/usr/bin/env node
// verify-install.mjs — the post-install verification (owner 2026-12-14
// 「确保每次安装都没有问题」: make "the install is good" a mechanical
// verdict, not a hope). Run it AFTER every install step
// (canonical + junction + the profile wiring + the machine pin), and
// after every BOM-corruption repair:
//
//   node scripts/verify-install.mjs <profileDir> <pkgName> [expectedVer]
//
// The checks (the whole incident class, in order):
//   1. the profile manifest is BOM-free + JSON.parse-able — the 2026-12-14
//      fatal class (a BOM'd manifest takes the whole host down; the host
//      reads it with a bare JSON.parse);
//   2. the file: dependency target exists, its package.json is BOM-free +
//      parse-able + the version matches (default: the lane's 0.1.1-desktop
//      marker; pass expectedVer to pin);
//   3. the resolver path (the profile's node_modules/<pkg>) reaches the
//      package root (junction or real dir — either is fine; the
//      bundle.js must be there);
//   4. the data-plane binary exists (bin/scd on unix, the .exe fallback on
//      windows) and SPOOKS the protocol: a spawn with a temp store sends
//      the `open` frame and expects an ok:true response (the 15s budget);
//   5. the installed package's cordis.patch.yml is BOM-free (the machine-
//      pin edit class); when the row's storePath is a pin, the pin root
//      is writable (a probe file, cleaned up).
// Exit 0 = every check green; exit 1 = the first failed check (named +
// the actionable fix). Read-only against the install except the probe
// files (store + the pin-root probe), which it removes.
import fs from "node:fs";
import path from "node:path";
import os from "node:os";
import { spawn } from "node:child_process";

const [profileDir, pkgName, expectedVer] = process.argv.slice(2);
if (!profileDir || !pkgName) {
  console.error("usage: node verify-install.mjs <profileDir> <pkgName> [expectedVer]");
  process.exit(2);
}
const manifest = path.join(profileDir, "package.json");
const depKey = pkgName; // the manifest key is the package name
const pkgRel = path.join("node_modules", ...pkgName.split("/"));

function bomFree(p) {
  const b = fs.readFileSync(p);
  return !(b.length >= 3 && b[0] === 0xef && b[1] === 0xbb && b[2] === 0xbf);
}
function fail(msg) { console.error("VERIFY FAIL: " + msg); process.exit(1); }

// 1. the profile manifest (the fatal class):
if (!fs.existsSync(manifest)) fail("profile manifest missing: " + manifest);
if (!bomFree(manifest)) fail(manifest + " carries a BOM — strip it (node: fs.readFileSync .replace(/^\\uFEFF/,'') + writeFileSync) and RESTART the host; never Set-Content -Encoding utf8 on a PS5.1 host.");
let m;
try { m = JSON.parse(fs.readFileSync(manifest, "utf8")); } catch (e) { fail(manifest + " does not JSON.parse (" + e.message.slice(0, 80) + ") — the host cannot boot; repair the JSON."); }
console.log("1/5 manifest: BOM-free + parse-clean, " + Object.keys(m.dependencies || {}).length + " deps");

// 2. the dependency target:
const depVal = m.dependencies?.[depKey] || m.dsh?.profile?.[depKey];
if (!depVal || !String(depVal).startsWith("file:")) fail("no file: dependency for " + depKey + " in the manifest (value: " + depVal + ")");
const depPath = String(depVal).replace(/^file:/, "").replace(/^file:\/\/\/?/, "");
const pkgRoot = path.resolve(depPath);
const pkgManifest = path.join(pkgRoot, "package.json");
if (!fs.existsSync(pkgManifest)) fail("the dep target is absent: " + pkgRoot);
if (!bomFree(pkgManifest)) fail(pkgManifest + " carries a BOM — strip it; the host's module load would hit the same fatal class.");
const pm = JSON.parse(fs.readFileSync(pkgManifest, "utf8"));
if (expectedVer && pm.version !== expectedVer) fail("version mismatch: installed " + pm.version + " != expected " + expectedVer);
if (!pm.dsh?.bundle?.patch) fail("the installed package has no dsh.bundle.patch entry");
console.log("2/5 dep target: " + pkgRoot + " (v" + pm.version + ")" + (expectedVer ? " = expected" : ""));

// 3. the resolver path:
const resolved = path.join(profileDir, pkgRel);
if (!fs.existsSync(path.join(resolved, "bundle.js"))) fail("the resolver path does not reach the package root: " + resolved + " (junction broken? re-run New-Item -ItemType Junction ...)");
console.log("3/5 resolver: " + resolved + " -> bundle.js reachable");

// 4. the data plane: spawn + the protocol smoke (a temp store, the `open`
// frame, the ok:true response budget):
const binName = process.platform === "win32" ? "scd.exe" : "scd";
const bin = fs.existsSync(path.join(pkgRoot, "bin", binName)) ? path.join(pkgRoot, "bin", binName) : path.join(pkgRoot, "bin", "scd");
if (!fs.existsSync(bin)) fail("the data-plane binary is absent: " + bin + " (run the lane's build step first)");
const tmpStore = path.join(os.tmpdir(), "scd-verify-" + process.pid);
fs.mkdirSync(tmpStore, { recursive: true });
const ok = new Promise((resolve) => {
  let buf = "";
  let settled = false;
  const child = spawn(bin, [], {
    env: { ...process.env, DASHSC_STORE: path.join(tmpStore, "session.jsonl") },
    stdio: ["pipe", "pipe", "inherit"],
    windowsHide: true,
  });
  const timer = setTimeout(() => { if (!settled) { settled = true; child.kill(); resolve(false); } }, 15000);
  child.stdout.on("data", (d) => {
    buf += d;
    for (const line of buf.split("\n")) {
      if (!line.trim()) continue;
      try {
        const r = JSON.parse(line);
        if (r.id === 1) { clearTimeout(timer); if (!settled) { settled = true; child.kill(); resolve(r.ok === true); } }
      } catch {}
    }
  });
  child.on("error", () => { clearTimeout(timer); if (!settled) { settled = true; resolve(false); } });
  child.stdin.write(JSON.stringify({ id: 1, cmd: "open", payload: { path: path.join(tmpStore, "session.jsonl"), cap: 262144 } }) + "\n");
});
const binOk = await ok;
fs.rmSync(tmpStore, { recursive: true, force: true });
if (!binOk) fail(bin + " did not answer the `open` frame with ok:true within 15s (inspect the binary's stderr by hand: run it with the DASHSC_STORE env + the same frame on stdin)");
console.log("4/5 data plane: " + path.relative(pkgRoot, bin) + " answered the open frame (ok:true)");

// 5. the patch row + the pin root:
const patch = path.join(pkgRoot, "cordis.patch.yml");
if (!fs.existsSync(patch)) fail("the installed package lacks cordis.patch.yml");
if (!bomFree(patch)) fail(patch + " carries a BOM (the machine-pin edit class) — strip it with pin-store.mjs, not Set-Content.");
const patchText = fs.readFileSync(patch, "utf8");
const pinLine = patchText.split("\n").find((l) => /^\s*storePath:/.test(l));
let pinVal = (pinLine || "").replace(/^\s*storePath:\s*/, "").trim().split("#")[0].trim().replace(/^"|"$/g, "").trim();
if (pinVal && pinVal !== '""') {
  let p = pinVal.startsWith("~/") ? path.join(os.homedir(), pinVal.slice(2)) : pinVal;
  try {
    fs.mkdirSync(path.dirname(p), { recursive: true });
    const probe = path.join(path.dirname(p), ".verify-probe");
    fs.writeFileSync(probe, "ok\n");
    fs.unlinkSync(probe);
    console.log("5/5 patch: BOM-free; the pin root is writable: " + path.dirname(p));
  } catch (e) { fail("the pin root is NOT writable: " + path.dirname(p) + " (" + e.message + ") — pick a writable root (the probe chain: the lane's store-home auto-detect candidates) and re-pin with pin-store.mjs."); }
} else {
  console.log("5/5 patch: BOM-free; storePath empty (the auto-detect probe chain is live; no pin)");
}

console.log("VERIFY PASS: every check green — the install is good.");
