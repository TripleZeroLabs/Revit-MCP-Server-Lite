<#
.SYNOPSIS
    Installs or removes Revit MCP Lite for the current user. No admin rights needed.

.DESCRIPTION
    Run by RevitMcpLite-Setup-<version>.exe, which unpacks the release next to this script.

    Installs:
      %AppData%\Autodesk\Revit\Addins\<year>\RevitMcpLite.addin + RevitMcpLite\   (one per Revit version)
      %LocalAppData%\RevitMcpLite\server\                                        (MCP server + bundled node.exe)
      %LocalAppData%\RevitMcpLite\Connect to Claude.txt                          (how to add the server to Claude)
      %LocalAppData%\RevitMcpLite\mcp-config.json                                (the same entry as plain JSON)
    registers an entry in Settings > Apps so it can be uninstalled from there, and opens
    "Connect to Claude.txt". It never edits Claude's own settings.

    Running it again upgrades or repairs the installation.

.PARAMETER Years
    Revit versions to install for, e.g. -Years 2025,2026. Default: the versions found on this computer.

.PARAMETER Uninstall
    Remove the add-in from every Revit version, the server and the Settings > Apps entry.

.PARAMETER Pause
    Wait for Enter before exiting, so the window stays open when double-clicked.

.EXAMPLE
    RevitMcpLite-Setup-1.0.0.exe -Years 2025,2026
.EXAMPLE
    RevitMcpLite-Setup-1.0.0.exe -Uninstall
#>
param(
    [string[]]$Years,
    [switch]$Uninstall,
    [switch]$Pause
)

$ErrorActionPreference = 'Stop'
$AppName = 'Revit MCP Lite'
$ServerName = 'revit-mcp-lite'
$SupportedYears = @('2023', '2024', '2025', '2026', '2027')
$InstallDir = Join-Path $env:LOCALAPPDATA 'RevitMcpLite'
$AddinsRoot = Join-Path $env:APPDATA 'Autodesk\Revit\Addins'
$UninstallKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\RevitMcpLite'
$InstructionsFile = Join-Path $InstallDir 'Connect to Claude.txt'
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$Source = $PSScriptRoot

function Test-RevitInstalled([string]$Year) {
    # Default install location, or the machine-wide Addins folder Revit creates (covers installs on another drive).
    $programFiles = if ($env:ProgramW6432) { $env:ProgramW6432 } else { $env:ProgramFiles }
    return (Test-Path (Join-Path $programFiles "Autodesk\Revit $Year\Revit.exe")) -or
           (Test-Path (Join-Path $env:ProgramData "Autodesk\Revit\Addins\$Year"))
}

function Assert-RevitClosed {
    if (Get-Process -Name 'Revit' -ErrorAction SilentlyContinue) {
        throw 'Revit is running. Close every Revit window and run this again.'
    }
}

function ConvertTo-JsonString([string]$Value) {
    return '"' + $Value.Replace('\', '\\').Replace('"', '\"') + '"'
}

# Writes mcp-config.json and "Connect to Claude.txt", both with this user's real paths.
function Write-ClientInstructions {
    $node = ConvertTo-JsonString (Join-Path $InstallDir 'server\node.exe')
    $serverJs = ConvertTo-JsonString (Join-Path $InstallDir 'server\index.mjs')

    $entry = @"
    "$ServerName": {
      "command": $node,
      "args": [$serverJs]
    }
"@
    $json = "{`r`n  `"mcpServers`": {`r`n$entry`r`n  }`r`n}`r`n"
    [System.IO.File]::WriteAllText((Join-Path $InstallDir 'mcp-config.json'), $json, $Utf8NoBom)

    $claudeCode = "claude mcp add $ServerName -- `"$InstallDir\server\node.exe`" `"$InstallDir\server\index.mjs`""
    $text = @"
Connect Claude to Revit MCP Lite
================================

CLAUDE DESKTOP

1. Quit Claude completely: right-click its icon in the taskbar tray and choose Quit.
   (Claude reads its settings only when it starts.)

2. Open Claude's settings file in Notepad. It is one of these:
     Standard Claude Desktop:              %APPDATA%\Claude\claude_desktop_config.json
     Organization-managed Claude Desktop:  %LOCALAPPDATA%\Claude-3p\claude_desktop_config.json
   Tip: paste the path into the File Explorer address bar, or in Claude use
   Settings > Developer > Edit Config if you have it.
   If the file doesn't exist yet, create it with exactly the JSON at the end of this file.

3. Find the "mcpServers" section and add this entry between its { and }:

$entry

   If "mcpServers" already lists other servers, put a comma after the previous entry's closing }.
   If the file has no "mcpServers" section, add one:  "mcpServers": { ...the entry... },

4. Save the file and start Claude. In a new conversation, ask Claude to "call say_hello".
   It should answer with your Revit version.

CLAUDE CODE

Run this in a terminal:

  $claudeCode

OTHER MCP CLIENTS (Cursor, VS Code, ...)

Add the entry below to the client's MCP server settings.

COMPLETE JSON (also saved as $InstallDir\mcp-config.json)

$json
IN REVIT

The add-in's server starts when Revit opens. The "MCP Server" button on the Add-Ins tab
shows whether it is on, and turns it off or on.
"@
    [System.IO.File]::WriteAllText($InstructionsFile, $text, $Utf8NoBom)
}

function Install-RevitMcpLite {
    Assert-RevitClosed
    $fullSource = [System.IO.Path]::GetFullPath($Source).TrimEnd('\')
    $fullInstall = [System.IO.Path]::GetFullPath($InstallDir).TrimEnd('\')
    if ($fullSource -eq $fullInstall -or
        -not (Test-Path (Join-Path $Source 'server\index.mjs')) -or
        -not (Test-Path (Join-Path $Source 'addin'))) {
        throw ("No addin\ and server\ folders found in $Source. " +
               'Run RevitMcpLite-Setup-<version>.exe instead; to make it from source, run scripts\build.ps1.')
    }

    if ($Years) {
        # Arguments may arrive as one string ("2025,2026"), so split them here.
        $Years = @($Years -split '[,\s]+' | Where-Object { $_ })
        foreach ($year in $Years) {
            if ($SupportedYears -notcontains $year) { throw "Revit $year is not supported. Supported: $($SupportedYears -join ', ')." }
        }
    } else {
        $Years = @($SupportedYears | Where-Object { Test-RevitInstalled $_ })
        if ($Years.Count -eq 0) {
            throw 'No Revit version found. Name the versions to install for, e.g.: RevitMcpLite-Setup.exe -Years 2025,2026'
        }
    }

    $version = 'unknown'
    $versionFile = Join-Path $Source 'version.txt'
    if (Test-Path $versionFile) { $version = (Get-Content $versionFile -Raw).Trim() }
    Write-Host "Installing $AppName $version"

    # Add-in, one copy per Revit version. Replace the folder so files from older versions don't linger.
    foreach ($year in $Years) {
        $target = Join-Path $AddinsRoot $year
        New-Item -ItemType Directory -Force -Path $target | Out-Null
        $addinFolder = Join-Path $target 'RevitMcpLite'
        if (Test-Path $addinFolder) { Remove-Item $addinFolder -Recurse -Force }
        Copy-Item -Path (Join-Path $Source "addin\$year\*") -Destination $target -Recurse -Force
        Get-ChildItem -Path $addinFolder -Recurse -File | Unblock-File
        Unblock-File (Join-Path $target 'RevitMcpLite.addin')
        Write-Host "  Revit $year add-in -> $target"
    }

    # Shared MCP server, plus this script so Settings > Apps can uninstall later.
    New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
    $serverTarget = Join-Path $InstallDir 'server'
    if (Test-Path $serverTarget) { Remove-Item $serverTarget -Recurse -Force }
    Copy-Item -Path (Join-Path $Source 'server') -Destination $serverTarget -Recurse -Force
    foreach ($file in @('install.ps1', 'version.txt')) {
        $path = Join-Path $Source $file
        if (Test-Path $path) { Copy-Item -Path $path -Destination $InstallDir -Force }
    }
    Get-ChildItem -Path $InstallDir -Recurse -File | Unblock-File
    Write-Host "  MCP server -> $serverTarget"

    Write-ClientInstructions

    # Settings > Apps entry.
    $sizeKb = [int]((Get-ChildItem -Path $InstallDir -Recurse -File | Measure-Object -Property Length -Sum).Sum / 1KB)
    New-Item -Path $UninstallKey -Force | Out-Null
    $strings = [ordered]@{
        DisplayName     = $AppName
        DisplayVersion  = $version
        Publisher       = 'TripleZeroLabs'
        URLInfoAbout    = 'https://github.com/TripleZeroLabs/Revit-MCP-Server-Lite'
        InstallLocation = $InstallDir
        UninstallString = "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$InstallDir\install.ps1`" -Uninstall -Pause"
    }
    foreach ($name in $strings.Keys) { New-ItemProperty -Path $UninstallKey -Name $name -Value $strings[$name] -PropertyType String -Force | Out-Null }
    foreach ($name in @('NoModify', 'NoRepair')) { New-ItemProperty -Path $UninstallKey -Name $name -Value 1 -PropertyType DWord -Force | Out-Null }
    New-ItemProperty -Path $UninstallKey -Name 'EstimatedSize' -Value $sizeKb -PropertyType DWord -Force | Out-Null

    Write-Host ''
    Write-Host "$AppName $version is installed." -ForegroundColor Green
    Write-Host 'Last step: add it to Claude. The instructions are opening in Notepad:'
    Write-Host "  $InstructionsFile"
    if (-not [Console]::IsInputRedirected) {
        Start-Process -FilePath 'notepad.exe' -ArgumentList "`"$InstructionsFile`""
    }
}

function Uninstall-RevitMcpLite {
    Assert-RevitClosed
    Write-Host "Removing $AppName"

    foreach ($year in $SupportedYears) {
        $dir = Join-Path $AddinsRoot $year
        $removed = $false
        foreach ($item in @('RevitMcpLite.addin', 'RevitMcpLite')) {
            $path = Join-Path $dir $item
            if (Test-Path $path) { Remove-Item $path -Recurse -Force; $removed = $true }
        }
        if ($removed) { Write-Host "  Removed Revit $year add-in" }
    }

    # This script may be running from $InstallDir; PowerShell has already read it, so it can be deleted.
    if (Test-Path $InstallDir) { Remove-Item $InstallDir -Recurse -Force; Write-Host "  Removed $InstallDir" }
    if (Test-Path $UninstallKey) { Remove-Item $UninstallKey -Recurse -Force }

    Write-Host ''
    Write-Host "$AppName is uninstalled." -ForegroundColor Green
    Write-Host "If you added `"$ServerName`" to Claude's settings file, remove that entry too."
}

$exitCode = 0
try {
    if ($Uninstall) { Uninstall-RevitMcpLite } else { Install-RevitMcpLite }
} catch {
    Write-Host ''
    Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
    $exitCode = 1
}
if ($Pause) { Read-Host 'Press Enter to close' | Out-Null }
exit $exitCode
