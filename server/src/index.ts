import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { StdioServerTransport } from "@modelcontextprotocol/sdk/server/stdio.js";
import { registerTools } from "./tools/register.js";

// Injected by esbuild from package.json.
declare const __SERVER_VERSION__: string;

const server = new McpServer({
  name: "revit-mcp-lite",
  version: __SERVER_VERSION__,
});

async function main() {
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
