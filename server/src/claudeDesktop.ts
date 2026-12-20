import { existsSync, readdirSync, readFileSync, statSync } from "fs";
import { join } from "path";

const CONFIG_FILE = "claude_desktop_config.json";

export type ClaudeDesktopKind = "store" | "standard" | "organization";

export interface ClaudeDesktopInstall {
  kind: ClaudeDesktopKind;
  /** Plain-language name of this kind of installation. */
  label: string;
  /** The settings file, as a path that works from any program (Notepad, an installer). */
  configPath: string;
  configExists: boolean;
  /** Claude keeps its own files in this folder, so it really uses this settings file. */
  inUse: boolean;
  /** When Claude last wrote one of its own files there (ms since 1970), 0 if never. */
  lastUsed: number;
  /** The settings file already lists the given server. */
  hasServer: boolean;
}

const LABELS: Record<ClaudeDesktopKind, string> = {
  store: "Claude from the Microsoft Store",
  standard: "Claude from the standard installer",
  organization: "Claude managed by your organization",
};

/**
 * Finds every place a Claude Desktop on this computer may keep claude_desktop_config.json,
 * the one Claude actually uses first.
 *
 * Claude Desktop comes in several builds that keep their settings in different folders:
 *   standard installer      %APPDATA%\Claude
 *   Microsoft Store (MSIX)  %LOCALAPPDATA%\Packages\<Claude package>\LocalCache\Roaming\Claude
 *                           Windows redirects the packaged app's %APPDATA% there, so the file
 *                           an outside program finds in %APPDATA%\Claude is one Claude never reads.
 *   organization-managed    %LOCALAPPDATA%\Claude-3p (redirected the same way for a Store build)
 *
 * Nothing is assumed about which build is installed, or that there is only one: every candidate
 * folder is looked at, and the ones Claude has written its own files into are ranked by how
 * recently it did. A folder holding only a hand-made settings file does not count as in use.
 */
export function findClaudeDesktopInstalls(
  serverName: string,
  env: NodeJS.ProcessEnv = process.env
): ClaudeDesktopInstall[] {
  const candidates: { kind: ClaudeDesktopKind; dir: string }[] = [];
  const roaming = env.APPDATA;
  const local = env.LOCALAPPDATA;

  // Store builds first: when this runs inside the package, %APPDATA%\Claude is the same folder
  // under another name, and the Packages path is the one that works from everywhere.
  if (local) {
    const packages = join(local, "Packages");
    for (const name of listDirectories(packages)) {
      // Package folders are "<Name>_<publisher id>", e.g. Claude_pzs8sxrjxfjjc.
      if (!/(^|\.)Claude[^_]*_/i.test(name)) continue;
      const cache = join(packages, name, "LocalCache");
      candidates.push({ kind: "store", dir: join(cache, "Roaming", "Claude") });
      candidates.push({ kind: "organization", dir: join(cache, "Local", "Claude-3p") });
    }
  }
  if (roaming) candidates.push({ kind: "standard", dir: join(roaming, "Claude") });
  if (local) candidates.push({ kind: "organization", dir: join(local, "Claude-3p") });

  const seen = new Set<string>();
  const installs: ClaudeDesktopInstall[] = [];
  for (const { kind, dir } of candidates) {
    const id = folderIdentity(dir);
    if (!id || seen.has(id)) continue;
    seen.add(id);

    const configPath = join(dir, CONFIG_FILE);
    const lastUsed = lastWriteByClaude(dir);
    installs.push({
      kind,
      label: LABELS[kind],
      configPath,
      configExists: existsSync(configPath),
      inUse: lastUsed > 0,
      lastUsed,
      hasServer: configListsServer(configPath, serverName),
    });
  }

  return installs.sort((a, b) => b.lastUsed - a.lastUsed);
}

function listDirectories(dir: string): string[] {
  try {
    return readdirSync(dir, { withFileTypes: true })
      .filter((entry) => entry.isDirectory())
      .map((entry) => entry.name);
  } catch {
    return [];
  }
}

/** Identifies a folder whatever path it was reached by; undefined when it does not exist. */
function folderIdentity(dir: string): string | undefined {
  try {
    const stat = statSync(dir, { bigint: true });
    return stat.isDirectory() ? `${stat.dev}:${stat.ino}` : undefined;
  } catch {
    return undefined;
  }
}

/** Newest change to anything in the folder except the settings file and its backups. */
function lastWriteByClaude(dir: string): number {
  let newest = 0;
  try {
    for (const name of readdirSync(dir)) {
      if (name.toLowerCase().startsWith(CONFIG_FILE)) continue;
      try {
        newest = Math.max(newest, statSync(join(dir, name)).mtimeMs);
      } catch {
        // A file Claude holds locked: skip it.
      }
    }
  } catch {
    // Unreadable folder: treated as not in use.
  }
  return newest;
}

function configListsServer(configPath: string, serverName: string): boolean {
  try {
    const config = JSON.parse(readFileSync(configPath, "utf-8").replace(/^\uFEFF/, ""));
    return typeof config?.mcpServers === "object" && config.mcpServers !== null && serverName in config.mcpServers;
  } catch {
    return false;
  }
}
