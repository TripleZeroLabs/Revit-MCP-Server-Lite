# Revit MCP Server Lite

A minimal bridge between Autodesk Revit and AI clients that speak the
[Model Context Protocol](https://modelcontextprotocol.io) (Claude Desktop, Claude Code, Cursor and others).

It installs the add-in, connects an AI client to Revit, and exposes about 140 tools for querying, editing and
documenting Revit models (ported from [LuDattilo/revit-mcp-server](https://github.com/LuDattilo/revit-mcp-server)).
See [docs/TOOLS.md](docs/TOOLS.md) for the list. `say_hello` checks the connection and is the template for your own tools.

```
AI client  ──stdio──>  MCP server (Node.js)  ──TCP 127.0.0.1:8090──>  Revit add-in  ──>  Revit API
```

Supports Revit 2023, 2024, 2025, 2026 and 2027.

## Install

1. Close Revit.
2. Download `RevitMcpLite-<version>.msi` from the [releases page](https://github.com/TripleZeroLabs/Revit-MCP-Server-Lite/releases) and open it.
   No admin rights are needed. The installer and the add-in are code-signed by Triple Zero Labs LLC.
3. Follow the wizard. On the **Custom Setup** page, the Revit versions found on the computer are already selected;
   tick any others you want.
4. On the last page, leave **Show what was connected to Claude** ticked and click **Finish**. It opens
   **Connect to Claude.txt**, which lists the Claude apps the installer connected. It is also in the
   Start menu under **Revit MCP Lite > Connect to Claude**.
5. If Claude Desktop was open, quit it from the taskbar tray and start it again. In Claude Code, start a new session.

The installer adds the server to the settings of every Claude Desktop and Claude Code it finds for your Windows user,
so there is normally nothing to set up in Claude. See [Connect Claude](#connect-claude) for what it changes and how to
skip it.

The add-in goes in `%AppData%\Autodesk\Revit\Addins\<year>\` for each version, and one shared copy of the MCP server
(with its own `node.exe`, so Node.js does not need to be installed) in `%LocalAppData%\RevitMcpLite\`.
Opening a newer `.msi` upgrades in place. To add or remove Revit versions later, choose **Revit MCP Lite** in
Windows Settings > Apps > **Modify**.

To install silently, or for chosen versions only (`Server` is required):

```powershell
msiexec /i RevitMcpLite-1.0.0.msi /qn ADDLOCAL=Server,Revit2025,Revit2026
```

Add `CONNECTCLAUDE=0` to leave Claude's settings alone. It is not remembered: pass it again when you upgrade.

To uninstall, remove **Revit MCP Lite** in Windows Settings > Apps. That also takes the `revit-mcp-lite` entry out of
the Claude settings it was added to. Your add-in settings (`%LocalAppData%\RevitMcpLite\addin-settings.json`) are kept.

## Connect Claude

Claude does not connect to the add-in's address (`127.0.0.1:8090`) itself. It starts the MCP server, a small program
in `%LocalAppData%\RevitMcpLite\server\`, which talks to the add-in. Connecting Claude means listing that program in
Claude's settings as `revit-mcp-lite`.

### Automatically

The installer does this for every Claude it finds for your Windows user:

- **Claude Desktop**, in `claude_desktop_config.json`, for each build that has been opened at least once (standard
  installer, Microsoft Store, organization-managed).
- **Claude Code**, in `%USERPROFILE%\.claude.json` (or `CLAUDE_CONFIG_DIR`), for all your projects. The Code tab of the
  Claude desktop app reads this file too, not Claude Desktop's.

If you install Claude after the add-in, or a Claude shows as not connected: in Revit, click **MCP Server** on the
**Add-Ins** tab. The window lists each Claude and its state; **Connect Claude** connects the ones that are missing.

Only the `revit-mcp-lite` entry is added; the rest of the file is kept, and the original is saved beside it once as
`<file>.revit-mcp-lite.bak`. A settings file that is not valid JSON is left untouched, and so is a `revit-mcp-lite`
entry that runs another copy of the server (your own build). Uninstalling removes the entry again.

The same can be run by hand, and prints a JSON report:

```powershell
& "$env:LOCALAPPDATA\RevitMcpLite\server\node.exe" "$env:LOCALAPPDATA\RevitMcpLite\server\index.mjs" --client-status
```

with `--connect-clients` or `--disconnect-clients` instead to change the settings.

### By hand

The installer writes these steps, with your real paths filled in, to `%LocalAppData%\RevitMcpLite\Connect to Claude.txt`,
and the entry on its own to `%LocalAppData%\RevitMcpLite\mcp-config.json`.

#### Claude Desktop

1. Quit Claude completely: right-click its icon in the taskbar tray and choose **Quit**. Claude reads its settings only
   when it starts.
2. Open Claude's settings file in Notepad. Paste the path into the File Explorer address bar, or use
   **Settings > Developer > Edit Config** in Claude if you have it.
   **Connect to Claude.txt** names the file for the Claude found on your computer. It depends on how Claude was installed:
   - Standard installer: `%APPDATA%\Claude\claude_desktop_config.json`
   - Microsoft Store: `%LOCALAPPDATA%\Packages\Claude_pzs8sxrjxfjjc\LocalCache\Roaming\Claude\claude_desktop_config.json`
     (with this version, the file in `%APPDATA%\Claude` is not the one Claude reads)
   - Organization-managed: `%LOCALAPPDATA%\Claude-3p\claude_desktop_config.json`
3. Add this entry inside the `"mcpServers"` section (put a comma after the previous entry if there is one):

   ```json
   "revit-mcp-lite": {
     "command": "C:\\Users\\<you>\\AppData\\Local\\RevitMcpLite\\server\\node.exe",
     "args": ["C:\\Users\\<you>\\AppData\\Local\\RevitMcpLite\\server\\index.mjs"]
   }
   ```

   If the file doesn't exist yet, create it with the contents of `mcp-config.json`.
4. Save and start Claude. In a new conversation, ask Claude to call `say_hello`.

#### Claude Code

```powershell
claude mcp add --scope user revit-mcp-lite -- "$env:LOCALAPPDATA\RevitMcpLite\server\node.exe" "$env:LOCALAPPDATA\RevitMcpLite\server\index.mjs"
```

If the terminal does not know `claude` (the Code tab of the Claude desktop app does not add it), use **Connect Claude**
in Revit, or add the entry from `mcp-config.json` to `"mcpServers"` in `%USERPROFILE%\.claude.json`.

#### Other clients

Cursor, VS Code and other MCP clients: add the `revit-mcp-lite` entry from `mcp-config.json` to the client's MCP server settings.

## Use

1. Open Revit and a project. The add-in's server starts with Revit: the **MCP Server** button on the **Add-Ins** tab
   (**Revit MCP Lite** panel) shows its state.
2. In your AI client, ask it to call `say_hello`. It returns the Revit version and the active document.
3. Ask about the model in plain language, for example "list the warnings in this model" or "which doors have no tag?".
   Some tools change the model (create, modify, delete, purge) or run C# code you send (`send_code_to_revit`), so
   review what the client is about to do before approving those calls.

Click **MCP Server** to turn the server off or on for the current session. The window that opens shows which Claude
apps are connected and has a
**Start automatically when Revit opens** checkbox; clear it to start the server only by clicking the button. The setting is
per user, for every Revit version, and is kept in `%LocalAppData%\RevitMcpLite\addin-settings.json`.

The add-in listens on the first free port in 8090-8099 and records it in `mcp-port.txt` in its install folder, where the
MCP server finds it. Set the `REVIT_MCP_PORT` environment variable in the client's server entry to force a specific port.
Logs are written to `Addins\<year>\RevitMcpLite\logs\`.

## Add your own tool

A tool has a Revit side and a server side, linked by one name.

1. **Revit command** – copy `commandset/Commands/SayHelloCommand.cs` and `commandset/Services/SayHelloEventHandler.cs`.
   Set `CommandName`, and put the Revit API work in the handler's `Execute` (it runs on Revit's UI thread).
2. **Registry** – add an entry with the same `commandName` to `commandset/commandRegistry.json`.
3. **MCP tool** – copy `server/src/tools/say_hello.ts`, describe the parameters with zod, send the same command name,
   and register it in `server/src/tools/register.ts`.
4. Run `node server/scripts/list-tools.mjs > docs/TOOLS.md` after `npm run build` to update the tool list.

## Build from source

Requirements: Windows, Node.js 18+, .NET SDK 10 or later.

```powershell
.\scripts\build.ps1
```

This builds and smoke-tests the server, builds the add-in for every Revit version, and produces one file:
`dist\RevitMcpLite-<version>.msi`, a per-user Windows Installer package with the add-in, the server and a portable
`node.exe`. It is defined in `installer/Msi/Package.wxs` and built with the [WiX Toolset](https://wixtoolset.org) v5,
which `dotnet build` restores from NuGet (nothing to install). WiX v5 is pinned on purpose: v6 and later carry the
[Open Source Maintenance Fee](https://docs.firegiant.com/wix/osmf/) terms. The version comes from `server/package.json`
and must look like `1.2.3`. After installing, the MSI runs `node.exe index.mjs --write-connect-info --connect-clients`,
which adds the server to Claude's settings (`server/src/clients.ts`) and writes **Connect to Claude.txt** and
`mcp-config.json` with the user's real paths. On uninstall it runs `--disconnect-clients`.

For day-to-day development, build a `Debug R<yy>` configuration of `RevitMcpLite.sln` (for example `Debug R25`): the add-in is
copied straight into `%AppData%\Autodesk\Revit\Addins\<year>\`. To do that for every Revit version installed on your computer in one go
(with Revit closed):

```powershell
.\scripts\build-dev.ps1
```

Pass `-Years 2025,2026` to choose versions by hand. Build the server with `npm install` and `npm run build` in
`server\`, and point your client at `server\build\index.mjs` using your own Node.js.

Releases are built and signed locally: run `.\scripts\build.ps1 -Version 1.0.0 -RequireSigning`, then attach the MSI from `dist\`
to a GitHub release (`gh release create v1.0.0 dist\RevitMcpLite-1.0.0.msi --generate-notes`).

Signing uses [Azure Artifact Signing](https://learn.microsoft.com/azure/artifact-signing/). When `AZURE_TENANT_ID`,
`AZURE_CLIENT_ID`, `AZURE_CLIENT_SECRET`, `ARTIFACT_SIGNING_ENDPOINT`, `ARTIFACT_SIGNING_ACCOUNT` and
`ARTIFACT_SIGNING_PROFILE` are set as environment variables (process or user), `build.ps1` signs
our own DLLs and the MSI (this also needs `signtool.exe` from the Windows SDK). Signing is optional: without
those settings, for example in a fork, it builds unsigned with a warning. Pass `-RequireSigning` to fail instead.

## Layout

| Path | What it is |
|---|---|
| `plugin/` | Revit add-in: ribbon button, status window, socket listener, command loading |
| `commandset/` | Revit-side commands and `commandRegistry.json` |
| `server/` | MCP server (TypeScript), bundled to `index.mjs` plus `sql-wasm.wasm` |
| `docs/TOOLS.md` | Every tool the server exposes |
| `installer/Msi/` | WiX project for the MSI: wizard, Revit version features, upgrade and uninstall rules |
| `scripts/build.ps1` | Release build of everything, packaged as the MSI |
| `scripts/build-dev.ps1` | Debug build and deploy for every installed Revit version |

## Credits and license

MIT, see [LICENSE](LICENSE). The add-in and server core derive from
[LuDattilo/revit-mcp-server](https://github.com/LuDattilo/revit-mcp-server) and its upstream projects
(mcp-servers-for-revit, revit-mcp). The add-in uses the [RevitMCPSDK](https://www.nuget.org/packages/RevitMCPSDK) package,
and its windows use the [OS2 WPF theme](https://github.com/TripleZeroLabs/TripleZeroLabs.Os2).
