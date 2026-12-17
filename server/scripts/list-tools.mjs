import { spawn } from "child_process";
import { fileURLToPath } from "url";
// Prints docs/TOOLS.md from the built server: node server/scripts/list-tools.mjs > docs/TOOLS.md
const entry = fileURLToPath(new URL("../build/index.mjs", import.meta.url));
const child = spawn(process.execPath, [entry], { stdio: ["pipe", "pipe", "ignore"] });
let buf = "";
const send = (o) => child.stdin.write(JSON.stringify(o) + "\n");
child.stdout.on("data", (c) => {
  buf += c; let i;
  while ((i = buf.indexOf("\n")) >= 0) {
    const m = JSON.parse(buf.slice(0, i)); buf = buf.slice(i + 1);
    if (m.id === 1) { send({ jsonrpc: "2.0", method: "notifications/initialized" }); send({ jsonrpc: "2.0", id: 2, method: "tools/list", params: {} }); }
    if (m.id === 2) {
      const tools = m.result.tools.sort((a, b) => a.name.localeCompare(b.name));
      const esc = (s) => s.replace(/\s+/g, " ").replace(/\|/g, "\\|").trim();
      const firstSentence = (d) => { const s = esc(d || ""); const j = s.search(/\.\s/); return j > 0 ? s.slice(0, j + 1) : s; };
      const lines = [
        "# Tools", "",
        `The MCP server exposes ${tools.length} tools. Most are ported from`,
        "[LuDattilo/revit-mcp-server](https://github.com/LuDattilo/revit-mcp-server); see its",
        "[COMMANDS.md](https://github.com/LuDattilo/revit-mcp-server/blob/main/COMMANDS.md) for parameter examples.",
        "Lengths are in millimeters. Your AI client sees each tool's full description and parameters.", "",
        "Regenerate this file from the built server with `node server/scripts/list-tools.mjs > docs/TOOLS.md`.", "",
        "| Tool | Description |", "|---|---|",
        ...tools.map((t) => `| \`${t.name}\` | ${firstSentence(t.description)} |`), "",
      ];
      process.stdout.write(lines.join("\n"));
      child.kill();
    }
  }
});
send({ jsonrpc: "2.0", id: 1, method: "initialize", params: { protocolVersion: "2024-11-05", capabilities: {}, clientInfo: { name: "gen", version: "0" } } });
