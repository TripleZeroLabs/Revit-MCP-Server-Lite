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
2. Download `RevitMcpLite-<version>.zip` from the [releases page](https://github.com/TripleZeroLabs/Revit-MCP-Server-Lite/releases) and extract it.
3. Double-click `install.cmd`. No admin rights are needed.

It installs the add-in for every Revit version found on the computer and adds the server to Claude Desktop's configuration.
Options (run from a terminal in the extracted folder):

- `install.cmd -Years 2025,2026` installs for these Revit versions only (also works for versions not installed yet).
- `install.cmd -NoClaudeDesktop` leaves Claude Desktop's configuration alone.

The add-in goes in `%AppData%\Autodesk\Revit\Addins\<year>\` for each version, and one shared copy of the MCP server
(with its own `node.exe`, so Node.js does not need to be installed) in `%LocalAppData%\RevitMcpLite\`.
Running `install.cmd` from a newer zip upgrades in place.

To uninstall, remove **Revit MCP Lite** in Settings > Apps, or run `install.cmd -Uninstall`.

## Connect an AI client

The installer writes a ready-to-paste snippet to `%LocalAppData%\RevitMcpLite\mcp-config.json`:

```json
{
  "mcpServers": {
    "revit-mcp-lite": {
      "command": "C:\\Users\\<you>\\AppData\\Local\\RevitMcpLite\\server\\node.exe",
      "args": ["C:\\Users\\<you>\\AppData\\Local\\RevitMcpLite\\server\\index.mjs"]
    }
  }
}
```

- **Claude Desktop**: done by `install.cmd` unless you passed `-NoClaudeDesktop`. Restart Claude Desktop. To do it later, run:

  ```powershell
  & "$env:LOCALAPPDATA\RevitMcpLite\configure-client.ps1" -InstallDir "$env:LOCALAPPDATA\RevitMcpLite" -ClaudeDesktop
  ```

- **Claude Code**:

  ```powershell
  claude mcp add revit-mcp-lite -- "$env:LOCALAPPDATA\RevitMcpLite\server\node.exe" "$env:LOCALAPPDATA\RevitMcpLite\server\index.mjs"
  ```

- **Other clients** (Cursor, VS Code, ...): paste the `revit-mcp-lite` entry from `mcp-config.json` into the client's MCP server settings.

## Use

1. Open Revit and a project.
2. On the **Add-Ins** tab, in the **Revit MCP Lite** panel, click **MCP Server**. This has to be done once per Revit session.
   A window confirms the server is on and shows its address; the button's icon shows the current state.
3. In your AI client, ask it to call `say_hello`. It returns the Revit version and the active document.

Click **MCP Server** again to turn it off.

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

This builds and smoke-tests the server, builds the add-in for every Revit version, and stages the release folder and zips it to `dist\RevitMcpLite-<version>.zip`.
Pass `-SkipZip` to stop after staging `dist\RevitMcpLite-<version>\` (run its `install.cmd` to test an install).

For day-to-day development, build a `Debug R<yy>` configuration of `RevitMcpLite.sln` (for example `Debug R25`): the add-in is
copied straight into `%AppData%\Autodesk\Revit\Addins\<year>\`. To do that for every Revit version installed on your computer in one go
(with Revit closed):

```powershell
.\scripts\build-dev.ps1
```

Pass `-Years 2025,2026` to choose versions by hand. Build the server with `npm install` and `npm run build` in
`server\`, and point your client at `server\build\index.mjs` using your own Node.js.

Pushing a tag such as `v1.0.0` runs `.github/workflows/release.yml`, which builds the zip and attaches it to a GitHub release.

## Layout

| Path | What it is |
|---|---|
| `plugin/` | Revit add-in: ribbon button, status window, socket listener, command loading |
| `commandset/` | Revit-side commands (the sample tool) and `commandRegistry.json` |
| `server/` | MCP server (TypeScript), bundled to a single `index.mjs` |
| `installer/` | `install.cmd` / `install.ps1` (install, upgrade, uninstall) and the client configuration script |
| `scripts/build.ps1` | Release build of everything, packaged as the release zip |
| `scripts/build-dev.ps1` | Debug build and deploy for every installed Revit version |

## Credits and license

MIT, see [LICENSE](LICENSE). The add-in and server core derive from
[LuDattilo/revit-mcp-server](https://github.com/LuDattilo/revit-mcp-server) and its upstream projects
(mcp-servers-for-revit, revit-mcp). The add-in uses the [RevitMCPSDK](https://www.nuget.org/packages/RevitMCPSDK) package,
and its windows use the [OS2 WPF theme](https://github.com/TripleZeroLabs/TripleZeroLabs.Os2).
