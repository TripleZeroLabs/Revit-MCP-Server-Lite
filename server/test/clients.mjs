// Checks --connect-clients, --client-status and --disconnect-clients against a made-up user
// profile: Claude Desktop (Store build) and Claude Code get the server added and removed, other
// settings survive, and files that are broken or point to someone's own build are left alone.
// Run with: npm test
import { execFileSync } from "child_process";
import { mkdtempSync, mkdirSync, writeFileSync, copyFileSync, readFileSync, existsSync } from "fs";
import { tmpdir } from "os";
import { join } from "path";
import { fileURLToPath } from "url";
import assert from "assert";

const built = fileURLToPath(new URL("../build/index.mjs", import.meta.url));
const NAME = "revit-mcp-lite";

function profile() {
  const root = mkdtempSync(join(tmpdir(), "revit-mcp-lite-clients-"));
  const roaming = join(root, "Roaming");
  const local = join(root, "Local");
  const desktopDir = join(local, "Packages", "Claude_pzs8sxrjxfjjc", "LocalCache", "Roaming", "Claude");
  mkdirSync(roaming);
  mkdirSync(desktopDir, { recursive: true });
  writeFileSync(join(desktopDir, "config.json"), "{}"); // Claude's own file: this install is in use

  // The server as installed: <root>\install\server\index.mjs.
  const entry = join(root, "install", "server", "index.mjs");
  mkdirSync(join(root, "install", "server"), { recursive: true });
  copyFileSync(built, entry);

  const env = { ...process.env, APPDATA: roaming, LOCALAPPDATA: local, USERPROFILE: root, HOME: root };
  delete env.CLAUDE_CONFIG_DIR;
  return {
    root,
    entry,
    desktop: join(desktopDir, "claude_desktop_config.json"),
    code: join(root, ".claude.json"),
    run: (...flags) => execFileSync(process.execPath, [entry, ...flags], { env, encoding: "utf-8" }),
    report(flag) {
      return JSON.parse(this.run(flag)).clients;
    },
  };
}
const read = (file) => JSON.parse(readFileSync(file, "utf-8"));

// Connect: both clients get the entry, their other settings and file style are kept.
{
  const p = profile();
  writeFileSync(p.desktop, '{\r\n    "mcpServers": {\r\n        "other": { "command": "x" }\r\n    },\r\n    "theme": "dark"\r\n}\r\n');
  writeFileSync(p.code, JSON.stringify({ numStartups: 7, projects: { "C:/a": {} } }));

  assert.deepEqual(p.report("--client-status").map((c) => [c.client, c.state]), [
    ["claude-desktop", "not-connected"],
    ["claude-code", "not-connected"],
  ]);
  assert.ok(!existsSync(`${p.desktop}.${NAME}.bak`), "status must not write anything");

  const done = p.report("--connect-clients");
  assert.ok(done.every((c) => c.state === "connected" && c.changed), JSON.stringify(done));

  const desktop = read(p.desktop);
  assert.deepEqual(desktop.mcpServers[NAME], { command: process.execPath, args: [p.entry] });
  assert.deepEqual(desktop.mcpServers.other, { command: "x" });
  assert.equal(desktop.theme, "dark");
  const desktopText = readFileSync(p.desktop, "utf-8");
  assert.ok(desktopText.includes('\r\n    "mcpServers"'), "indentation and line endings changed");
  assert.equal(read(`${p.desktop}.${NAME}.bak`).mcpServers[NAME], undefined, "backup is not the original");

  const code = read(p.code);
  assert.deepEqual(code.mcpServers[NAME], { type: "stdio", env: {}, command: process.execPath, args: [p.entry] });
  assert.equal(code.numStartups, 7);

  // Again: nothing to do.
  assert.ok(p.report("--connect-clients").every((c) => c.state === "connected" && !c.changed));

  // Disconnect: only this server's entry goes.
  assert.ok(p.report("--disconnect-clients").every((c) => c.state === "not-connected" && c.changed));
  assert.deepEqual(Object.keys(read(p.desktop).mcpServers), ["other"]);
  assert.deepEqual(read(p.code).mcpServers, {});
  assert.equal(read(p.code).numStartups, 7);
}

// Claude Desktop with no settings file yet gets one; Claude Code that never ran is not created.
{
  const p = profile();
  const done = p.report("--connect-clients");
  assert.deepEqual(done.map((c) => c.client), ["claude-desktop"]);
  assert.deepEqual(Object.keys(read(p.desktop).mcpServers), [NAME]);
  assert.ok(!existsSync(p.code));
}

// A broken settings file and a developer's own entry are left exactly as they are;
// an entry whose files are gone is repaired.
{
  const p = profile();
  writeFileSync(p.desktop, "{ not json");
  const own = { mcpServers: { [NAME]: { command: process.execPath, args: [built] } } };
  writeFileSync(p.code, JSON.stringify(own));

  const done = p.report("--connect-clients");
  assert.deepEqual(done.map((c) => [c.state, c.changed]), [["unreadable", false], ["custom", false]]);
  assert.equal(readFileSync(p.desktop, "utf-8"), "{ not json");
  assert.deepEqual(read(p.code), own);
  assert.deepEqual(p.report("--disconnect-clients").map((c) => c.changed), [false, false]);
  assert.deepEqual(read(p.code), own);

  const gone = join(p.root, "gone", "index.mjs");
  writeFileSync(p.code, JSON.stringify({ mcpServers: { [NAME]: { command: process.execPath, args: [gone] } } }));
  assert.equal(p.report("--client-status")[1].state, "not-connected");
  assert.equal(p.report("--connect-clients")[1].state, "connected");
  assert.deepEqual(read(p.code).mcpServers[NAME].args, [p.entry]);
}

// The installer's call: connect, then write instructions that say what was done.
{
  const p = profile();
  writeFileSync(p.code, "{}");
  p.run("--connect-clients", "--write-connect-info");
  const text = readFileSync(join(p.root, "install", "Connect to Claude.txt"), "utf-8");
  assert.ok(/Claude Desktop \(Microsoft Store\): Connected\./.test(text), text);
  assert.ok(/Claude Code: Connected\./.test(text), text);
  assert.ok(text.includes("Nothing else to set up."));
  assert.ok(NAME in read(p.code).mcpServers);
}

console.log("client connection test passed");
