// End-to-end smoke test: starts a fake Revit add-in (TCP, newline-delimited
// JSON-RPC), launches the built server over stdio from an empty directory, and
// checks initialize, tools/list and a say_hello round trip.
// Run with: npm test
import { spawn } from "child_process";
import { createServer } from "net";
import { mkdtempSync, copyFileSync } from "fs";
import { tmpdir } from "os";
import { join } from "path";
import { fileURLToPath } from "url";
import assert from "assert";

const built = fileURLToPath(new URL("../build/index.mjs", import.meta.url));

// Copy the bundle somewhere with no node_modules to prove it is self-contained.
const isolated = mkdtempSync(join(tmpdir(), "revit-mcp-lite-"));
const entry = join(isolated, "index.mjs");
copyFileSync(built, entry);
copyFileSync(fileURLToPath(new URL("../build/sql-wasm.wasm", import.meta.url)), join(isolated, "sql-wasm.wasm"));

const fakeRevit = createServer((socket) => {
  let buffer = "";
  socket.on("data", (chunk) => {
    buffer += chunk.toString();
    let i;
    while ((i = buffer.indexOf("\n")) >= 0) {
      const request = JSON.parse(buffer.slice(0, i));
      buffer = buffer.slice(i + 1);
      const reply =
        request.method === "say_hello"
          ? { jsonrpc: "2.0", id: request.id, result: { success: true, message: request.params.message ?? "Hello MCP!", revitVersion: "Fake Revit" } }
          : { jsonrpc: "2.0", id: request.id, error: { code: -32601, message: `Method '${request.method}' not found` } };
      socket.write(JSON.stringify(reply) + "\n");
    }
  });
});
await new Promise((resolve) => fakeRevit.listen(0, "127.0.0.1", resolve));
const port = fakeRevit.address().port;

const child = spawn(process.execPath, [entry], {
  cwd: isolated,
  env: { ...process.env, REVIT_MCP_PORT: String(port) },
  stdio: ["pipe", "pipe", "inherit"],
});

const pending = new Map();
let out = "";
child.stdout.on("data", (chunk) => {
  out += chunk.toString();
  let i;
  while ((i = out.indexOf("\n")) >= 0) {
    const line = out.slice(0, i).trim();
    out = out.slice(i + 1);
    if (!line) continue;
    const message = JSON.parse(line);
    pending.get(message.id)?.(message);
  }
});

let nextId = 1;
function request(method, params) {
  const id = nextId++;
  child.stdin.write(JSON.stringify({ jsonrpc: "2.0", id, method, params }) + "\n");
  return new Promise((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error(`${method} timed out`)), 20000);
    pending.set(id, (message) => {
      clearTimeout(timer);
      resolve(message);
    });
  });
}

try {
  const init = await request("initialize", {
    protocolVersion: "2024-11-05",
    capabilities: {},
    clientInfo: { name: "smoke-test", version: "0" },
  });
  assert.equal(init.result.serverInfo.name, "revit-mcp-lite");
  child.stdin.write(JSON.stringify({ jsonrpc: "2.0", method: "notifications/initialized" }) + "\n");

  const list = await request("tools/list", {});
  const toolNames = list.result.tools.map((t) => t.name);
  assert.ok(toolNames.includes("say_hello"), "say_hello missing");
  console.log(`${toolNames.length} tools registered`);

  const call = await request("tools/call", { name: "say_hello", arguments: { message: "ping" } });
  assert.ok(!call.result.isError, JSON.stringify(call.result));
  const payload = JSON.parse(call.result.content[0].text);
  assert.equal(payload.message, "ping");
  assert.equal(payload.revitVersion, "Fake Revit");

  console.log("smoke test passed");
} finally {
  child.kill();
  fakeRevit.close();
}
