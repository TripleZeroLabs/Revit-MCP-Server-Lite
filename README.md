# Revit MCP Server Lite

A minimal bridge between Autodesk Revit and AI clients that speak the
[Model Context Protocol](https://modelcontextprotocol.io) (Claude Desktop, Claude Code, Cursor and others).

It contains only what is needed to **install the add-in** and **connect an AI client to Revit**,
plus one sample tool (`say_hello`) that proves the connection works and serves as the template for your own tools.

```
AI client  ──stdio──>  MCP server (Node.js)  ──TCP 127.0.0.1:8090──>  Revit add-in  ──>  Revit API
```

Supports Revit 2023, 2024, 2025, 2026 and 2027.

## Install

1. Close Revit.
2. Download `RevitMcpLite-Setup-<version>.exe` from the [releases page](https://github.com/TripleZeroLabs/Revit-MCP-Server-Lite/releases) and run it.
   No admin rights are needed. The file isn't code-signed yet, so Windows may show "Windows protected your PC":
   click **More info**, then **Run anyway**.
3. When it finishes, it opens **Connect to Claude.txt** in Notepad. Follow it to add the server to Claude
   (the steps are also below).

Setup installs the add-in for every Revit version found on the computer. To choose versions, run it from a terminal
with `-Years 2025,2026` (this also works for versions not installed yet).

The add-in goes in `%AppData%\Autodesk\Revit\Addins\<year>\` for each version, and one shared copy of the MCP server
(with its own `node.exe`, so Node.js does not need to be installed) in `%LocalAppData%\RevitMcpLite\`.
Running a newer setup upgrades in place.

To uninstall, remove **Revit MCP Lite** in Windows Settings > Apps (or run setup with `-Uninstall`), then remove the
`revit-mcp-lite` entry from Claude's settings file.

## Connect Claude

Setup writes these steps, with your real paths filled in, to `%LocalAppData%\RevitMcpLite\Connect to Claude.txt`,
and the entry on its own to `%LocalAppData%\RevitMcpLite\mcp-config.json`.

### Claude Desktop

1. Quit Claude completely: right-click its icon in the taskbar tray and choose **Quit**. Claude reads its settings only
   when it starts.
2. Open Claude's settings file in Notepad. Paste the path into the File Explorer address bar, or use
   **Settings > Developer > Edit Config** in Claude if you have it.
   - Standard Claude Desktop: `%APPDATA%\Claude\claude_desktop_config.json`
   - Organization-managed Claude Desktop: `%LOCALAPPDATA%\Claude-3p\claude_desktop_config.json`
3. Add this entry inside the `"mcpServers"` section (put a comma after the previous entry if there is one):

   ```json
   "revit-mcp-lite": {
     "command": "C:\\Users\\<you>\\AppData\\Local\\RevitMcpLite\\server\\node.exe",
     "args": ["C:\\Users\\<you>\\AppData\\Local\\RevitMcpLite\\server\\index.mjs"]
   }
   ```

   If the file doesn't exist yet, create it with the contents of `mcp-config.json`.
4. Save and start Claude. In a new conversation, ask Claude to call `say_hello`.

### Claude Code

```powershell
claude mcp add revit-mcp-lite -- "$env:LOCALAPPDATA\RevitMcpLite\server\node.exe" "$env:LOCALAPPDATA\RevitMcpLite\server\index.mjs"
```

### Other clients

Cursor, VS Code and other MCP clients: add the `revit-mcp-lite` entry from `mcp-config.json` to the client's MCP server settings.

## Use

1. Open Revit and a project. The add-in's server starts with Revit: the **MCP Server** button on the **Add-Ins** tab
   (**Revit MCP Lite** panel) shows its state.
2. In your AI client, ask it to call `say_hello`. It returns the Revit version and the active document.

Click **MCP Server** to turn the server off or on for the current session. The window that opens has a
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

## Build from source

Requirements: Windows, Node.js 18+, .NET SDK 8 and 10.

```powershell
.\scripts\build.ps1
```

This builds and smoke-tests the server, builds the add-in for every Revit version, and produces one file:
`dist\RevitMcpLite-Setup-<version>.exe`. It is a small .NET Framework console program (`installer/Setup`) with the add-in,
the server, a portable `node.exe` and `installer/install.ps1` embedded; it unpacks them to a temp folder and runs
`install.ps1`. The version comes from `server/package.json`.

For day-to-day development, build a `Debug R<yy>` configuration of `RevitMcpLite.sln` (for example `Debug R25`): the add-in is
copied straight into `%AppData%\Autodesk\Revit\Addins\<year>\`. To do that for every Revit version installed on your computer in one go
(with Revit closed):

```powershell
.\scripts\build-dev.ps1
```

Pass `-Years 2025,2026` to choose versions by hand. Build the server with `npm install` and `npm run build` in
`server\`, and point your client at `server\build\index.mjs` using your own Node.js.

Pushing a tag such as `v1.0.0` runs `.github/workflows/release.yml`, which builds the installer and attaches it to a GitHub release.

## Layout

| Path | What it is |
|---|---|
| `plugin/` | Revit add-in: ribbon button, status window, socket listener, command loading |
| `commandset/` | Revit-side commands (the sample tool) and `commandRegistry.json` |
| `server/` | MCP server (TypeScript), bundled to a single `index.mjs` |
| `installer/install.ps1` | Install, upgrade and uninstall; writes the Claude instructions |
| `installer/Setup/` | `RevitMcpLite-Setup.exe`: unpacks the embedded files and runs `install.ps1` |
| `scripts/build.ps1` | Release build of everything, packaged as the setup exe |
| `scripts/build-dev.ps1` | Debug build and deploy for every installed Revit version |

## Credits and license

MIT, see [LICENSE](LICENSE). The add-in and server core derive from
[LuDattilo/revit-mcp-server](https://github.com/LuDattilo/revit-mcp-server) and its upstream projects
(mcp-servers-for-revit, revit-mcp). The add-in uses the [RevitMCPSDK](https://www.nuget.org/packages/RevitMCPSDK) package,
and its windows use the [OS2 WPF theme](https://github.com/TripleZeroLabs/TripleZeroLabs.Os2).
