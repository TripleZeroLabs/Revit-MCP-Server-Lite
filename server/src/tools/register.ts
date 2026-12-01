import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { registerSayHelloTool } from "./say_hello.js";

/**
 * Every tool the server exposes is registered here.
 * To add one: create src/tools/<name>.ts, export a register function, and call it below.
 */
export function registerTools(server: McpServer) {
  registerSayHelloTool(server);
}
