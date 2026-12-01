import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { z } from "zod";
import { withRevitConnection } from "../utils/ConnectionManager.js";
import { toolError, toolResult } from "../utils/toolResponse.js";

/**
 * Sample tool and connection check. Copy this file as the starting point for
 * your own tools: the name passed to sendCommand() must match the CommandName
 * of a command in the Revit add-in's command set.
 */
export function registerSayHelloTool(server: McpServer) {
  server.tool(
    "say_hello",
    "Check the connection to Revit. Returns the Revit version and the active document.",
    {
      message: z
        .string()
        .optional()
        .describe("Optional message to echo back. Defaults to 'Hello MCP!'"),
    },
    async (args) => {
      try {
        const response = await withRevitConnection(
          (revit) => revit.sendCommand("say_hello", args),
          30000
        );
        return toolResult(response);
      } catch (error) {
        return toolError("say_hello", error);
      }
    }
  );
}
