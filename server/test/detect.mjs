// Checks that --detect-clients and --write-connect-info find Claude Desktop's settings file
// for each kind of installation, using made-up %APPDATA% / %LOCALAPPDATA% folders.
// Run with: npm test
import { execFileSync } from "child_process";
import { mkdtempSync, mkdirSync, writeFileSync, copyFileSync, readFileSync, utimesSync } from "fs";
import { tmpdir } from "os";
import { join } from "path";
import { fileURLToPath } from "url";
import assert from "assert";

const built = fileURLToPath(new URL("../build/index.mjs", import.meta.url));
const CONFIG = "claude_desktop_config.json";

// A fake user profile; returns its roots and helpers to fill it.
function profile() {
  const root = mkdtempSync(join(tmpdir(), "revit-mcp-lite-detect-"));
  const roaming = join(root, "Roaming");
  const local = join(root, "Local");
  mkdirSync(roaming);
  mkdirSync(local);
  const dirs = {
    standard: join(roaming, "Claude"),
    store: join(local, "Packages", "Claude_pzs8sxrjxfjjc", "LocalCache", "Roaming", "Claude"),
    organization: join(local, "Claude-3p"),
  };
  return {
    dirs,
    // A folder Claude has run from: it holds Claude's own files, last written `daysAgo` days ago.
    used(kind, daysAgo = 0, config) {
      mkdirSync(dirs[kind], { recursive: true });
      const state = join(dirs[kind], "config.json");
      writeFileSync(state, "{}");
      const when = new Date(Date.now() - daysAgo * 86400000);
      utimesSync(state, when, when);
      if (config) writeFileSync(join(dirs[kind], CONFIG), JSON.stringify(config));
    },
    // A folder with nothing but a settings file someone made by hand.
    handMade(kind) {
      mkdirSync(dirs[kind], { recursive: true });
      writeFileSync(join(dirs[kind], CONFIG), '{"mcpServers":{}}');
    },
    run(...args) {
      return execFileSync(process.execPath, [args[0] ?? built, ...args.slice(1)], {
        env: { ...process.env, APPDATA: roaming, LOCALAPPDATA: local, USERPROFILE: root, CLAUDE_CONFIG_DIR: "" },
        encoding: "utf-8",
      });
    },
    detect() {
      return JSON.parse(this.run(built, "--detect-clients"));
    },
    root,
  };
}

// Standard installer only.
{
  const p = profile();
  p.used("standard", 0, { mcpServers: { "revit-mcp-lite": { command: "node" } } });
  const found = p.detect();
  assert.equal(found.length, 1);
  assert.equal(found[0].kind, "standard");
  assert.equal(found[0].configPath, join(p.dirs.standard, CONFIG));
  assert.ok(found[0].inUse && found[0].configExists && found[0].hasServer);
}

// Microsoft Store build, plus a hand-made file in %APPDATA%\Claude that Claude never reads.
{
  const p = profile();
  p.used("store");
  p.handMade("standard");
  const found = p.detect();
  assert.deepEqual(found.map((f) => [f.kind, f.inUse]), [["store", true], ["standard", false]]);
  assert.equal(found[0].configPath, join(p.dirs.store, CONFIG));
  assert.equal(found[0].configExists, false);
}

// Two real installations: the one Claude used most recently comes first.
{
  const p = profile();
  p.used("standard", 30);
  p.used("organization", 1);
  p.used("store", 90);
  assert.deepEqual(p.detect().map((f) => f.kind), ["organization", "standard", "store"]);
}

// No Claude at all, and an unreadable settings file does not break detection.
{
  const p = profile();
  assert.deepEqual(p.detect(), []);
  p.used("standard");
  writeFileSync(join(p.dirs.standard, CONFIG), "{ not json");
  assert.equal(p.detect()[0].hasServer, false);
}

// The instructions name the file of the installation that was found.
{
  const p = profile();
  p.used("store");
  p.handMade("standard");
  const install = join(p.root, "install");
  mkdirSync(join(install, "server"), { recursive: true });
  const entry = join(install, "server", "index.mjs");
  copyFileSync(built, entry);
  p.run(entry, "--write-connect-info");
  const text = readFileSync(join(install, "Connect to Claude.txt"), "utf-8");
  assert.ok(text.includes(join(p.dirs.store, CONFIG)), "Store settings file missing from instructions");
  assert.ok(!text.includes(join(p.dirs.standard, CONFIG)), "unused %APPDATA% file offered");
  assert.ok(text.includes("Microsoft Store"));
}

console.log("detection test passed");
