# Changelog

All notable changes to Revit MCP Server Lite are listed here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/).

## [0.2.1] - 2026-12-20

### Added

- The installer connects Claude by itself: it adds the `revit-mcp-lite` server to the settings of every
  Claude Desktop (standard, Microsoft Store, organization-managed) and Claude Code found for the user.
  Before, both had to be set up by hand, and the Code tab of the Claude desktop app was easy to miss:
  it reads `%USERPROFILE%\.claude.json`, not Claude Desktop's settings file.
  `CONNECTCLAUDE=0` on the `msiexec` command line skips this.
- **Connect Claude** in the add-in's MCP Server window: it lists each Claude found and whether it is
  connected, and connects the ones that are not, for example a Claude installed after the add-in.
- `node.exe index.mjs --client-status`, `--connect-clients` and `--disconnect-clients`, which report
  and change the same settings from a terminal.

### Changed

- Uninstalling removes the `revit-mcp-lite` entry from the Claude settings it was added to.
- **Connect to Claude.txt** starts with what is connected on the computer; the manual steps follow.
- The MCP Server window calls the address the add-in's internal address and says that nothing has to be
  entered in Claude.
- The manual Claude Code command uses `--scope user`, so the server is available in every project.

## [0.2.0] - 2026-12-20

### Added

- About 140 tools for querying, editing and documenting Revit models, ported from
  [LuDattilo/revit-mcp-server](https://github.com/LuDattilo/revit-mcp-server): elements and parameters,
  views and sheets, schedules, materials, worksets and phases, warnings and model health, rooms,
  Excel import/export, and `send_code_to_revit`. See [docs/TOOLS.md](docs/TOOLS.md).
- Local stored-data tools (`store_project_data`, `store_room_data`, `query_stored_data`), backed by
  SQLite in `~/.mcp-revit/revit-data.db`.
- Windows Installer package, `RevitMcpLite-<version>.msi`:
  - per-user, no admin rights needed;
  - a wizard to choose Revit versions, with the installed ones preselected;
  - add or remove Revit versions later from Settings > Apps > Modify;
  - silent installs: `msiexec /i RevitMcpLite-<version>.msi /qn ADDLOCAL=Server,Revit2025`.
- After installing, the MSI writes `Connect to Claude.txt` and `mcp-config.json` with the user's own
  paths, and adds a Start menu shortcut, Revit MCP Lite > Connect to Claude.
  The instructions name the settings file of the Claude Desktop found on the computer, whether it came
  from the standard installer, the Microsoft Store or an organization.
- Triple Zero Labs branding in the installer wizard and in Settings > Apps.
- The MSI and the add-in DLLs are code-signed by Triple Zero Labs LLC (Azure Artifact Signing).

### Changed

- The MSI replaces the console `RevitMcpLite-Setup.exe` and `install.ps1`. Installing it over an
  install made with those removes their leftover files and their Settings > Apps entry.
- Upgrades happen in place, and installing an older version over a newer one is refused. Uninstalling
  also removes the files the add-in creates (`mcp-port.txt`, logs) but keeps `addin-settings.json`.
- The add-in DLLs carry the release version instead of always 0.1.0.

### Fixed

- Installing or repairing over add-in DLLs left by `build-dev.ps1` or the old installer now replaces
  them. Before, Windows Installer kept any existing DLL of the same version.

## [0.1.0] - 2026-12-17

Internal baseline, not published as a release.

### Added

- Revit add-in for Revit 2023 to 2027: an MCP Server ribbon button with on/off icons, a status window
  with an auto-start setting, and a TCP listener on the first free port in 8090-8099.
- Node.js MCP server bundled into a single `index.mjs`, with the `say_hello` connection check.
- Script-based installer that bundles a portable `node.exe`.
- `build-dev.ps1`, which builds the add-in and deploys it to every installed Revit version.

[0.2.1]: https://github.com/TripleZeroLabs/Revit-MCP-Server-Lite/releases/tag/v0.2.1
[0.2.0]: https://github.com/TripleZeroLabs/Revit-MCP-Server-Lite/releases/tag/v0.2.0
[0.1.0]: https://github.com/TripleZeroLabs/Revit-MCP-Server-Lite/commit/338f1be
