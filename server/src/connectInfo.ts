import { writeFileSync } from "fs";
import { dirname, join } from "path";
import { fileURLToPath } from "url";
import { findClaudeDesktopInstalls, type ClaudeDesktopInstall } from "./claudeDesktop.js";

const SERVER_NAME = "revit-mcp-lite";

/**
 * `node.exe index.mjs --write-connect-info`: run by the installer after it copies
 * the files. Writes "Connect to Claude.txt" and mcp-config.json, with this user's
 * real paths, to the folder above the server (%LocalAppData%\RevitMcpLite).
 * It never edits Claude's own settings.
 */
/**
 * Step 2 of the Claude Desktop instructions: names the settings file of the Claude found on
 * this computer, since each kind of installation keeps it somewhere else.
 */
function settingsFileStep(installs: ClaudeDesktopInstall[]): string {
  const tip = `   Tip: paste the path into the File Explorer address bar, or in Claude use
   Settings > Developer > Edit Config if you have it.
   If the file doesn't exist yet, create it with exactly the JSON at the end of this file.`;

  const inUse = installs.filter((install) => install.inUse);
  if (inUse.length === 0) {
    return `2. Open Claude's settings file in Notepad. Claude Desktop was not found on this computer;
   once it is installed and has been started, the file is one of these:
     Standard installer:    %APPDATA%\\Claude\\claude_desktop_config.json
     Microsoft Store:       %LOCALAPPDATA%\\Packages\\Claude_pzs8sxrjxfjjc\\LocalCache\\Roaming\\Claude\\claude_desktop_config.json
     Organization-managed:  %LOCALAPPDATA%\\Claude-3p\\claude_desktop_config.json
   With the Microsoft Store version, the file in %APPDATA%\\Claude is not the one Claude reads.
${tip}`;
  }

  const [first, ...others] = inUse;
  const lines = [
    `2. Open Claude's settings file in Notepad. On this computer (${first.label}) it is:`,
    `     ${first.configPath}`,
  ];
  if (others.length > 0) {
    lines.push("   More than one Claude was found. If that file has no effect, use:");
    for (const other of others) lines.push(`     ${other.configPath}   (${other.label})`);
  }
  if (first.kind === "store") {
    lines.push("   This is the Microsoft Store version: the file in %APPDATA%\\Claude is not the one it reads.");
  }
  return `${lines.join("\n")}\n${tip}`;
}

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

${settingsFileStep(findClaudeDesktopInstalls(SERVER_NAME))}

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
