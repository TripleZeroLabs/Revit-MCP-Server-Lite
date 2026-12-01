import { errorMessage } from "./errorUtils.js";

/** Wrap a Revit command result as MCP tool output. */
export function toolResult(result: unknown) {
  return {
    content: [{ type: "text" as const, text: JSON.stringify(result) }],
  };
}

/** Wrap a failure as MCP tool output so the client sees what went wrong. */
export function toolError(toolName: string, error: unknown) {
  return {
    isError: true,
    content: [{ type: "text" as const, text: `${toolName} failed: ${errorMessage(error)}` }],
  };
}
