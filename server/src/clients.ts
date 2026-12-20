import { copyFileSync, existsSync, readFileSync, renameSync, writeFileSync } from "fs";
import { homedir } from "os";
import { join, resolve } from "path";
import { fileURLToPath } from "url";
import { findClaudeDesktopInstalls } from "./claudeDesktop.js";

export const SERVER_NAME = "revit-mcp-lite";

export type ClientKind = "claude-desktop" | "claude-code";

/**
 * connected      the client's settings list this server
 * custom         they list a server of this name that runs another copy (a developer's own build): left alone
 * not-connected  the client is installed but does not list the server
 * unreadable     the settings file could not be read or written; it was left untouched
 */
export type ClientState = "connected" | "custom" | "not-connected" | "unreadable";

export interface ClientResult {
  client: ClientKind;
  /** Plain-language name, e.g. "Claude Desktop (Microsoft Store)". */
  label: string;
  configPath: string;
  state: ClientState;
  /** This run changed the settings file. */
  changed: boolean;
  /** One sentence for the user about this client. */
  message: string;
}

export interface ClientReport {
  server: { command: string; args: string[] };
  clients: ClientResult[];
}

type Mode = "status" | "connect" | "disconnect";

interface Target {
  client: ClientKind;
  label: string;
  configPath: string;
  /** Extra fields this client writes for a stdio server. */
  entryExtras: Record<string, unknown>;
  /** What the user must do before the client sees a change. */
  reloadHint: string;
}

/** The command a client runs to start this server: this node.exe with this script. */
export function serverCommand(): { command: string; args: string[] } {
  return { command: process.execPath, args: [fileURLToPath(import.meta.url)] };
}

/**
 * Where Claude Code keeps its user-wide MCP servers: .claude.json in the user's profile, or in
 * CLAUDE_CONFIG_DIR when that is set. It is a different file from Claude Desktop's, and the Code
 * tab of the Claude desktop app reads this one too.
 */
export function claudeCodeConfigPath(env: NodeJS.ProcessEnv = process.env): string {
  const dir = env.CLAUDE_CONFIG_DIR || env.USERPROFILE || env.HOME || homedir();
  return join(dir, ".claude.json");
}

function findTargets(env: NodeJS.ProcessEnv): Target[] {
  const targets: Target[] = [];

  // Every Claude Desktop that has really run here: a computer can have more than one build.
  for (const install of findClaudeDesktopInstalls(SERVER_NAME, env)) {
    if (!install.inUse) continue;
    const build = { store: "Microsoft Store", standard: "standard installer", organization: "organization-managed" }[install.kind];
    targets.push({
      client: "claude-desktop",
      label: `Claude Desktop (${build})`,
      configPath: install.configPath,
      entryExtras: {},
      reloadHint: "Quit Claude from the taskbar tray and start it again to load it.",
    });
  }

  // Claude Code counts as installed once it has written its settings file.
  const codeConfig = claudeCodeConfigPath(env);
  if (existsSync(codeConfig)) {
    targets.push({
      client: "claude-code",
      label: "Claude Code",
      configPath: codeConfig,
      entryExtras: { type: "stdio", env: {} },
      reloadHint: "Start a new Claude Code session to load it.",
    });
  }
  return targets;
}

const samePath = (a: unknown, b: string) => typeof a === "string" && resolve(a).toLowerCase() === resolve(b).toLowerCase();

/** How an existing entry relates to this copy of the server. */
function classify(entry: unknown, server: { command: string; args: string[] }): "ours" | "stale" | "custom" | "none" {
  if (typeof entry !== "object" || entry === null) return "none";
  const { command, args } = entry as { command?: unknown; args?: unknown };
  const script = Array.isArray(args) ? args[0] : undefined;
  if (samePath(command, server.command) && samePath(script, server.args[0])) return "ours";
  // An entry whose program or script is gone cannot work: it is ours to repair or remove.
  const exists = (p: unknown) => typeof p === "string" && existsSync(p);
  if (typeof command === "string" && /[\\/]/.test(command) && !exists(command)) return "stale";
  if (typeof script === "string" && /[\\/]/.test(script) && !exists(script)) return "stale";
  return "custom";
}

interface Loaded {
  text: string;
  config: Record<string, unknown>;
}

/** Reads a settings file. A missing file is an empty object; anything else unreadable is null. */
function load(configPath: string): Loaded | null {
  let text: string;
  try {
    text = readFileSync(configPath, "utf-8");
  } catch (error) {
    return (error as NodeJS.ErrnoException).code === "ENOENT" ? { text: "", config: {} } : null;
  }
  try {
    const config = text.trim() === "" ? {} : JSON.parse(text.replace(/^\uFEFF/, ""));
    return typeof config === "object" && config !== null && !Array.isArray(config) ? { text, config } : null;
  } catch {
    return null;
  }
}

/**
 * Writes a settings file back in the style it had (indentation, line endings), through a temporary
 * file so a crash cannot leave it half-written. The first time, the original is kept beside it as
 * <name>.revit-mcp-lite.bak.
 */
function save(configPath: string, before: string, config: Record<string, unknown>): void {
  const indent = /^([ \t]+)"/m.exec(before)?.[1] ?? "  ";
  let text = JSON.stringify(config, null, indent) + "\n";
  if (before.includes("\r\n")) text = text.replace(/\n/g, "\r\n");

  const backup = `${configPath}.${SERVER_NAME}.bak`;
  if (before !== "" && !existsSync(backup)) copyFileSync(configPath, backup);

  const temp = `${configPath}.${SERVER_NAME}.tmp`;
  writeFileSync(temp, text, "utf-8");
  renameSync(temp, configPath);
}

function apply(target: Target, mode: Mode, server: { command: string; args: string[] }): ClientResult {
  const result = (state: ClientState, changed: boolean, message: string): ClientResult => ({
    client: target.client,
    label: target.label,
    configPath: target.configPath,
    state,
    changed,
    message,
  });

  const loaded = load(target.configPath);
  if (!loaded) {
    return result("unreadable", false, "Its settings file could not be read as JSON, so it was left untouched.");
  }
  const { text, config } = loaded;
  const servers =
    typeof config.mcpServers === "object" && config.mcpServers !== null
      ? (config.mcpServers as Record<string, unknown>)
      : undefined;
  const kind = classify(servers?.[SERVER_NAME], server);

  if (kind === "custom") {
    return result("custom", false, `It already has a "${SERVER_NAME}" entry that runs another copy of the server; left as it is.`);
  }

  try {
    if (mode === "connect" && kind !== "ours") {
      config.mcpServers = { ...servers, [SERVER_NAME]: { ...target.entryExtras, ...server } };
      save(target.configPath, text, config);
      return result("connected", true, `Connected. ${target.reloadHint}`);
    }
    if (mode === "disconnect" && kind !== "none") {
      delete servers![SERVER_NAME];
      save(target.configPath, text, config);
      return result("not-connected", true, "Disconnected.");
    }
  } catch (error) {
    const reason = error instanceof Error ? error.message : String(error);
    return result("unreadable", false, `Its settings file could not be changed (${reason}).`);
  }

  if (kind === "ours") return result("connected", false, "Connected.");
  return result("not-connected", false, kind === "stale" ? "Its entry points to files that no longer exist." : "Not connected.");
}

/**
 * Looks at, connects or disconnects every Claude found on this computer.
 *   status      changes nothing
 *   connect     adds the server where it is missing; repairs an entry whose files are gone
 *   disconnect  removes the entries that run this copy of the server
 * An entry that runs another copy of the server (a developer's build) is never changed.
 */
export function runClients(mode: Mode, env: NodeJS.ProcessEnv = process.env): ClientReport {
  const server = serverCommand();
  return { server, clients: findTargets(env).map((target) => apply(target, mode, server)) };
}
