import { writeFileSync } from "fs";
import { dirname, join } from "path";
import { fileURLToPath } from "url";

const SERVER_NAME = "revit-mcp-lite";

/**
 * `node.exe index.mjs --write-connect-info`: run by the installer after it copies
 * the files. Writes "Connect to Claude.txt" and mcp-config.json, with this user's
 * real paths, to the folder above the server (%LocalAppData%\RevitMcpLite).
 * It never edits Claude's own settings.
 */
export function writeConnectInfo(): string {
  const node = process.execPath;
  const serverJs = fileURLToPath(import.meta.url);
  const installDir = dirname(dirname(serverJs));

  const entry = { [SERVER_NAME]: { command: node, args: [serverJs] } };
  const entryText = JSON.stringify(entry, null, 2)
    .split("\n")
    .slice(1, -1)
    .map((line) => "  " + line)
    .join("\n");
  const json = JSON.stringify({ mcpServers: entry }, null, 2) + "\n";
  const configPath = join(installDir, "mcp-config.json");
  const instructionsPath = join(installDir, "Connect to Claude.txt");

  const text = `Connect Claude to Revit MCP Lite
================================

CLAUDE DESKTOP

1. Quit Claude completely: right-click its icon in the taskbar tray and choose Quit.
   (Claude reads its settings only when it starts.)

2. Open Claude's settings file in Notepad. It is one of these:
     Standard Claude Desktop:              %APPDATA%\\Claude\\claude_desktop_config.json
     Organization-managed Claude Desktop:  %LOCALAPPDATA%\\Claude-3p\\claude_desktop_config.json
   Tip: paste the path into the File Explorer address bar, or in Claude use
   Settings > Developer > Edit Config if you have it.
   If the file doesn't exist yet, create it with exactly the JSON at the end of this file.

3. Find the "mcpServers" section and add this entry between its { and }:

${entryText}

   If "mcpServers" already lists other servers, put a comma after the previous entry's closing }.
   If the file has no "mcpServers" section, add one:  "mcpServers": { ...the entry... },

4. Save the file and start Claude. In a new conversation, ask Claude to "call say_hello".
   It should answer with your Revit version.

CLAUDE CODE

Run this in a terminal:

  claude mcp add ${SERVER_NAME} -- "${node}" "${serverJs}"

OTHER MCP CLIENTS (Cursor, VS Code, ...)

Add the entry below to the client's MCP server settings.

COMPLETE JSON (also saved as ${configPath})

${json}
IN REVIT

The add-in's server starts when Revit opens. The "MCP Server" button on the Add-Ins tab
shows whether it is on, and turns it off or on.

To uninstall, remove "Revit MCP Lite" in Windows Settings > Apps, then remove the
"${SERVER_NAME}" entry from Claude's settings file.
`;

  const crlf = (s: string) => s.replace(/\r?\n/g, "\r\n");
  writeFileSync(configPath, crlf(json), "utf-8");
  writeFileSync(instructionsPath, crlf(text), "utf-8");
  return instructionsPath;
}
