import { writeFileSync } from "fs";
import { dirname, join } from "path";
import { fileURLToPath } from "url";
import { findClaudeDesktopInstalls, type ClaudeDesktopInstall } from "./claudeDesktop.js";
import { SERVER_NAME, claudeCodeConfigPath, runClients, type ClientReport } from "./clients.js";

/**
 * The top of "Connect to Claude.txt": what is connected on this computer right now, so most
 * people can stop reading there.
 */
function summary(report: ClientReport): string {
  const lines: string[] = [];
  const kinds = new Set(report.clients.map((client) => client.client));
  for (const client of report.clients) lines.push(`  ${client.label}: ${client.message}`);
  if (!kinds.has("claude-desktop")) lines.push("  Claude Desktop: not found on this computer.");
  if (!kinds.has("claude-code")) lines.push("  Claude Code: not found on this computer.");

  const todo = report.clients.some((client) => client.state === "not-connected" || client.state === "unreadable");
  lines.push("");
  lines.push(
    report.clients.length > 0 && !todo
      ? `Nothing else to set up. Open Revit, then ask Claude to "call say_hello": it should answer
with your Revit version. The steps below are only needed to connect by hand.`
      : `To connect a Claude you install later, or one listed as not connected: in Revit, click
MCP Server on the Add-Ins tab, then Connect Claude. Or follow the steps below by hand.`
  );
  return lines.join("\n");
}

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

/**
 * `node.exe index.mjs --write-connect-info`: run by the installer after it copies the files
 * (together with --connect-clients, unless that was turned off). Writes "Connect to Claude.txt"
 * and mcp-config.json, with this user's real paths, to the folder above the server
 * (%LocalAppData%\RevitMcpLite). `report` is what --connect-clients just did; without it the
 * current state is looked up and nothing is changed.
 */
export function writeConnectInfo(report: ClientReport = runClients("status")): string {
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

ON THIS COMPUTER

${summary(report)}

CLAUDE DESKTOP, BY HAND

1. Quit Claude completely: right-click its icon in the taskbar tray and choose Quit.
   (Claude reads its settings only when it starts.)

${settingsFileStep(findClaudeDesktopInstalls(SERVER_NAME))}

3. Find the "mcpServers" section and add this entry between its { and }:

${entryText}

   If "mcpServers" already lists other servers, put a comma after the previous entry's closing }.
   If the file has no "mcpServers" section, add one:  "mcpServers": { ...the entry... },

4. Save the file and start Claude. In a new conversation, ask Claude to "call say_hello".
   It should answer with your Revit version.

CLAUDE CODE, BY HAND

Run this in a terminal:

  claude mcp add --scope user ${SERVER_NAME} -- "${node}" "${serverJs}"

If the terminal does not know "claude" (the Code tab of the Claude desktop app does not add it),
use Connect Claude in Revit instead, or add the entry below to "mcpServers" in
${claudeCodeConfigPath()}

OTHER MCP CLIENTS (Cursor, VS Code, ...)

Add the entry below to the client's MCP server settings.

COMPLETE JSON (also saved as ${configPath})

${json}
IN REVIT

The add-in's server starts when Revit opens. The "MCP Server" button on the Add-Ins tab
shows whether it is on, and turns it off or on.

The address that window shows (127.0.0.1 and a port) is used by the Revit MCP Lite server, not by
Claude: there is nothing to type into Claude.

To uninstall, remove "Revit MCP Lite" in Windows Settings > Apps. That also takes the
"${SERVER_NAME}" entry out of the Claude settings files it was added to.
`;

  const crlf = (s: string) => s.replace(/\r?\n/g, "\r\n");
  writeFileSync(configPath, crlf(json), "utf-8");
  writeFileSync(instructionsPath, crlf(text), "utf-8");
  return instructionsPath;
}
