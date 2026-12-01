import { RevitClientConnection } from "./SocketClient.js";
import { readFileSync, existsSync } from "fs";
import { join } from "path";

// Mutex to serialize all Revit connections - prevents race conditions
// when multiple requests are made in parallel
let connectionMutex: Promise<void> = Promise.resolve();

const MAX_RETRIES = 3;
const BACKOFF_MS = [1000, 2000, 4000];

// Must match the add-in: AddinFolderName in the .csproj files and the port
// range in plugin/Core/SocketService.cs.
const ADDIN_FOLDER = "RevitMcpLite";
const PORT_RANGE_START = 8090;
const PORT_RANGE_END = 8099;
const REVIT_YEARS = ["2027", "2026", "2025", "2024", "2023"];

function isValidPort(port: number): boolean {
  return Number.isInteger(port) && port >= PORT_RANGE_START && port <= PORT_RANGE_END;
}

/**
 * Find the port the add-in is listening on.
 * 1. REVIT_MCP_PORT environment variable, if set (any valid TCP port).
 * 2. mcp-port.txt written by the add-in while its MCP Server button is on, scanning
 *    Revit Addins folders from newest to oldest year.
 * 3. The first port of the range.
 */
function resolvePort(): number {
  const fromEnv = parseInt(process.env.REVIT_MCP_PORT || "", 10);
  if (Number.isInteger(fromEnv) && fromEnv > 0 && fromEnv < 65536) return fromEnv;

  const appData = process.env.APPDATA || "";
  for (const year of REVIT_YEARS) {
    const portFile = join(appData, "Autodesk", "Revit", "Addins", year, ADDIN_FOLDER, "mcp-port.txt");
    if (existsSync(portFile)) {
      try {
        const port = parseInt(readFileSync(portFile, "utf-8").trim(), 10);
        if (isValidPort(port)) return port;
      } catch { /* ignore, try next */ }
    }
  }
  return PORT_RANGE_START;
}

/**
 * Attempt a single connection to Revit and execute the operation.
 * Throws on connection failure or command error.
 */
async function attemptConnection<T>(
  port: number,
  operation: (client: RevitClientConnection) => Promise<T>,
  timeoutMs: number
): Promise<T> {
  const revitClient = new RevitClientConnection("127.0.0.1", port);
  revitClient.defaultTimeout = timeoutMs;

  try {
    // Connect to Revit client
    if (!revitClient.isConnected) {
      await new Promise<void>((resolve, reject) => {
        const onConnect = () => {
          revitClient.socket.removeListener("connect", onConnect);
          revitClient.socket.removeListener("error", onError);
          resolve();
        };

        const onError = (error: any) => {
          revitClient.socket.removeListener("connect", onConnect);
          revitClient.socket.removeListener("error", onError);
          reject(new Error("Connect to Revit client failed"));
        };

        revitClient.socket.on("connect", onConnect);
        revitClient.socket.on("error", onError);

        revitClient.connect();

        setTimeout(() => {
          revitClient.socket.removeListener("connect", onConnect);
          revitClient.socket.removeListener("error", onError);
          reject(new Error("Connection to Revit client timed out"));
        }, 5000);
      });
    }

    // Execute operation
    return await operation(revitClient);
  } finally {
    // Disconnect
    revitClient.disconnect();
  }
}

/**
 * Connect to the Revit client and execute an operation.
 * Retries on connection failure with exponential backoff.
 * Does NOT retry on command timeout (the command already ran for the full duration).
 * @param operation Function to execute once connected
 * @param timeoutMs Command timeout in milliseconds (default 120000 = 2 min)
 * @returns The operation result
 */
export async function withRevitConnection<T>(
  operation: (client: RevitClientConnection) => Promise<T>,
  timeoutMs: number = 120000
): Promise<T> {
  // Wait for any pending connection to complete before starting a new one
  const previousMutex = connectionMutex;
  let releaseMutex: () => void;
  connectionMutex = new Promise<void>((resolve) => {
    releaseMutex = resolve;
  });
  await previousMutex;

  const port = resolvePort();

  try {
    for (let attempt = 0; attempt < MAX_RETRIES; attempt++) {
      try {
        return await attemptConnection(port, operation, timeoutMs);
      } catch (error: any) {
        const msg = error?.message || "";
        const isConnectionError =
          msg.includes("Connect to Revit client failed") ||
          msg.includes("Connection to Revit client timed out");

        // Only retry on connection failures, not on command timeouts or other errors
        if (!isConnectionError) throw error;
        if (attempt >= MAX_RETRIES - 1) {
          throw new Error(
            `Cannot connect to Revit on port ${port} after ${MAX_RETRIES} attempts. ` +
              "Make sure Revit is open and MCP Server on the Revit MCP Lite ribbon panel is turned on."
          );
        }

        // Wait with backoff before retrying
        await new Promise<void>((resolve) =>
          setTimeout(resolve, BACKOFF_MS[attempt])
        );
      }
    }

    throw new Error("Unreachable");
  } finally {
    // Release the mutex so the next request can proceed
    releaseMutex!();
  }
}
