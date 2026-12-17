import { compactResponse } from "./responseCompactor.js";

/**
 * Response helpers used by the tools ported from LuDattilo/revit-mcp-server.
 * Upstream also logged token usage to a file next to the build; that is
 * dropped here because the installed server lives in a shared folder.
 */

/** Tool response with optional compaction (nulls stripped, arrays capped at 100). */
export function toolResponse(toolName: string, response: any, args?: { compact?: boolean }) {
  const compacted = compactResponse(response, {
    compact: args?.compact ?? false,
    stripNulls: true,
    maxArrayItems: 100,
  });
  return {
    content: [{ type: "text" as const, text: JSON.stringify(compacted) }],
  };
}

export function toolError(toolName: string, message: string) {
  return {
    content: [{ type: "text" as const, text: message }],
    isError: true,
  };
}

/** Tool response with the Revit result passed through unchanged. */
export function rawToolResponse(toolName: string, response: any) {
  return {
    content: [{ type: "text" as const, text: JSON.stringify(response) }],
  };
}

export function rawToolError(toolName: string, message: string) {
  return {
    content: [{ type: "text" as const, text: message }],
    isError: true,
  };
}
