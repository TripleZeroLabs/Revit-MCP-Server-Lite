import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { StdioServerTransport } from "@modelcontextprotocol/sdk/server/stdio.js";
import { registerTools } from "./tools/register.js";
import { getDatabase } from "./database/db.js";
import { writeConnectInfo } from "./connectInfo.js";
import { findClaudeDesktopInstalls } from "./claudeDesktop.js";

// Injected by esbuild from package.json.
declare const __SERVER_VERSION__: string;

const server = new McpServer({
  name: "revit-mcp-lite",
  version: __SERVER_VERSION__,
});

async function main() {
  // Run by the installer: write the Claude connection instructions and exit.
  if (process.argv.includes("--write-connect-info")) {
    console.log(writeConnectInfo());
    return;
  }

  // Support aid: print the Claude Desktop installations found on this computer.
  if (process.argv.includes("--detect-clients")) {
    console.log(JSON.stringify(findClaudeDesktopInstalls("revit-mcp-lite"), null, 2));
    return;
  }

  // Local SQLite store (~/.mcp-revit/revit-data.db) for store_project_data,
  // store_room_data and query_stored_data. Only those tools need it.
  try {
    await getDatabase();
  } catch (error) {
    console.error("Stored-data database unavailable; store/query tools will fail:", error);
  }

  registerTools(server);

  // stdout is the MCP transport: log to stderr only.
  const transport = new StdioServerTransport();
  await server.connect(transport);
  console.error("Revit MCP Lite server started");
}

main().catch((error) => {
  console.error("Error starting Revit MCP Lite server:", error);
  process.exit(1);
});
