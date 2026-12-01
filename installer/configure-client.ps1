<#
.SYNOPSIS
    Connects AI clients to the installed Revit MCP Lite server.

.DESCRIPTION
    Always writes <InstallDir>\mcp-config.json, a standard "mcpServers" snippet
    that can be pasted into any MCP client's configuration.

    -ClaudeDesktop  also merges the entry into Claude Desktop's
                    claude_desktop_config.json (other servers are preserved and
                    the previous file is backed up next to it).
    -Remove         removes the entry from Claude Desktop's configuration.

    Run by the installer; safe to run again by hand at any time.

.EXAMPLE
    .\configure-client.ps1 -InstallDir "$env:LOCALAPPDATA\RevitMcpLite" -ClaudeDesktop
#>
param(
    [Parameter(Mandatory = $true)][string]$InstallDir,
    [switch]$ClaudeDesktop,
    [switch]$Remove
)

$ErrorActionPreference = 'Stop'
$ServerName = 'revit-mcp-lite'
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Get-ServerEntry {
    $serverJs = Join-Path $InstallDir 'server\index.mjs'
    $node = Join-Path $InstallDir 'server\node.exe'
    if (-not (Test-Path $node)) {
        # No bundled runtime (developer build): fall back to Node.js on PATH.
        $onPath = Get-Command node.exe -ErrorAction SilentlyContinue
        if ($onPath) { $node = $onPath.Source } else { $node = 'node' }
    }
    return [ordered]@{ command = $node; args = @($serverJs) }
}

function Get-ClaudeDesktopConfigPaths {
    $dirs = @()
    $standard = Join-Path $env:APPDATA 'Claude'
    if (Test-Path $standard) { $dirs += $standard }

    # Microsoft Store (MSIX) install keeps its config in a package folder.
    $packages = Join-Path $env:LOCALAPPDATA 'Packages'
    if (Test-Path $packages) {
        Get-ChildItem -Path $packages -Directory -Filter 'Claude_*' -ErrorAction SilentlyContinue | ForEach-Object {
            $msix = Join-Path $_.FullName 'LocalCache\Roaming\Claude'
            if (Test-Path $msix) { $dirs += $msix }
        }
    }

    # Not installed yet: use the standard location so it is ready when it is.
    if ($dirs.Count -eq 0 -and -not $Remove) { $dirs += $standard }

    return @($dirs | ForEach-Object { Join-Path $_ 'claude_desktop_config.json' })
}

function Read-Config([string]$Path) {
    if (-not (Test-Path $Path)) { return [pscustomobject]@{} }
    $text = [System.IO.File]::ReadAllText($Path)
    if ([string]::IsNullOrWhiteSpace($text)) { return [pscustomobject]@{} }
    # Throws on invalid JSON: we never overwrite a file we could not parse.
    $parsed = $text | ConvertFrom-Json
    if ($parsed -isnot [pscustomobject]) { throw "Unexpected content in $Path" }
    return $parsed
}

function Save-Config([string]$Path, $Config) {
    $dir = Split-Path -Parent $Path
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    if (Test-Path $Path) {
        $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
        Copy-Item -Path $Path -Destination "$Path.$stamp.bak" -Force
    }
    $json = $Config | ConvertTo-Json -Depth 32
    [System.IO.File]::WriteAllText($Path, $json, $Utf8NoBom)
}

if ($Remove) {
    foreach ($path in Get-ClaudeDesktopConfigPaths) {
        if (-not (Test-Path $path)) { continue }
        try {
            $config = Read-Config $path
            $servers = $config.PSObject.Properties['mcpServers']
            if ($servers -and $servers.Value -and $servers.Value.PSObject.Properties[$ServerName]) {
                $servers.Value.PSObject.Properties.Remove($ServerName)
                Save-Config $path $config
                Write-Host "Removed $ServerName from $path"
            }
        } catch {
            Write-Warning "Could not update ${path}: $($_.Exception.Message)"
        }
    }
    exit 0
}

$entry = Get-ServerEntry

# Generic snippet for any MCP client.
$snippetPath = Join-Path $InstallDir 'mcp-config.json'
$snippet = [ordered]@{ mcpServers = [ordered]@{ $ServerName = $entry } }
[System.IO.File]::WriteAllText($snippetPath, ($snippet | ConvertTo-Json -Depth 8), $Utf8NoBom)
Write-Host "Wrote $snippetPath"

if ($ClaudeDesktop) {
    $failed = $false
    foreach ($path in Get-ClaudeDesktopConfigPaths) {
        try {
            $config = Read-Config $path
            $servers = $config.PSObject.Properties['mcpServers']
            if (-not $servers -or $servers.Value -isnot [pscustomobject]) {
                $config | Add-Member -NotePropertyName 'mcpServers' -NotePropertyValue ([pscustomobject]@{}) -Force
            }
            $config.mcpServers | Add-Member -NotePropertyName $ServerName -NotePropertyValue ([pscustomobject]$entry) -Force
            Save-Config $path $config
            Write-Host "Configured Claude Desktop: $path (restart Claude Desktop to load it)"
        } catch {
            $failed = $true
            Write-Warning "Could not update ${path}: $($_.Exception.Message)"
        }
    }
    if ($failed) { exit 1 }
}
