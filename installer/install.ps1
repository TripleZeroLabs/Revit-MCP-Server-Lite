<#
.SYNOPSIS
    Installs or removes Revit MCP Lite for the current user. No admin rights needed.

.DESCRIPTION
    Run from the extracted release folder (double-click install.cmd, which calls this script).

    Installs:
      %AppData%\Autodesk\Revit\Addins\<year>\RevitMcpLite.addin + RevitMcpLite\   (one per Revit version)
      %LocalAppData%\RevitMcpLite\server\                                        (MCP server + bundled node.exe)
      %LocalAppData%\RevitMcpLite\mcp-config.json                                (config snippet for any MCP client)
    adds the server to Claude Desktop's configuration, and registers an entry in
    Settings > Apps so it can be uninstalled from there.

    Running it again upgrades or repairs the installation.

.PARAMETER Years
    Revit versions to install for, e.g. -Years 2025,2026. Default: the versions found on this computer.

.PARAMETER NoClaudeDesktop
    Do not add the server to Claude Desktop's configuration.

.PARAMETER Uninstall
    Remove the add-in from every Revit version, the server, the Claude Desktop entry and the Settings > Apps entry.

.PARAMETER Pause
    Wait for Enter before exiting, so the window stays open when double-clicked.

.EXAMPLE
    .\install.ps1
.EXAMPLE
    .\install.ps1 -Years 2025,2026 -NoClaudeDesktop
.EXAMPLE
    .\install.ps1 -Uninstall
#>
param(
    [string[]]$Years,
    [switch]$NoClaudeDesktop,
    [switch]$Uninstall,
    [switch]$Pause
)

$ErrorActionPreference = 'Stop'
$AppName = 'Revit MCP Lite'
$SupportedYears = @('2023', '2024', '2025', '2026', '2027')
$InstallDir = Join-Path $env:LOCALAPPDATA 'RevitMcpLite'
$AddinsRoot = Join-Path $env:APPDATA 'Autodesk\Revit\Addins'
$UninstallKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\RevitMcpLite'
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

function Invoke-ConfigureClient([string]$Script, [hashtable]$Switches) {
    if (-not (Test-Path $Script)) { return }
    $global:LASTEXITCODE = 0
    & $Script -InstallDir $InstallDir @Switches
    if ($LASTEXITCODE -ne 0) { Write-Warning 'Claude Desktop could not be configured; see the message above.' }
}

function Install-RevitMcpLite {
    Assert-RevitClosed
    $fullSource = [System.IO.Path]::GetFullPath($Source).TrimEnd('\')
    $fullInstall = [System.IO.Path]::GetFullPath($InstallDir).TrimEnd('\')
    if ($fullSource -eq $fullInstall -or
        -not (Test-Path (Join-Path $Source 'server\index.mjs')) -or
        -not (Test-Path (Join-Path $Source 'addin'))) {
        throw ("No addin\ and server\ folders found in $Source. " +
               'Run install.cmd from an extracted release zip, not from the repository''s installer\ folder. ' +
               'To make one from source, run scripts\build.ps1 and use dist\RevitMcpLite-<version>\install.cmd.')
    }

    if ($Years) {
        # Arguments from install.cmd arrive as one string ("2025,2026"), so split them here.
        $Years = @($Years -split '[,\s]+' | Where-Object { $_ })
        foreach ($year in $Years) {
            if ($SupportedYears -notcontains $year) { throw "Revit $year is not supported. Supported: $($SupportedYears -join ', ')." }
        }
    } else {
        $Years = @($SupportedYears | Where-Object { Test-RevitInstalled $_ })
        if ($Years.Count -eq 0) {
            throw "No Revit version found. Name the versions to install for, e.g.: install.cmd -Years 2025,2026"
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
        $oldFolder = Join-Path $target 'RevitMcpLite'
        if (Test-Path $oldFolder) { Remove-Item $oldFolder -Recurse -Force }
        Copy-Item -Path (Join-Path $Source "addin\$year\*") -Destination $target -Recurse -Force
        Get-ChildItem -Path $oldFolder -Recurse -File | Unblock-File
        Unblock-File (Join-Path $target 'RevitMcpLite.addin')
        Write-Host "  Revit $year add-in -> $target"
    }

    # Shared MCP server, plus the scripts needed to reconfigure or uninstall later.
    New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
    $serverTarget = Join-Path $InstallDir 'server'
    if (Test-Path $serverTarget) { Remove-Item $serverTarget -Recurse -Force }
    Copy-Item -Path (Join-Path $Source 'server') -Destination $serverTarget -Recurse -Force
    foreach ($file in @('install.ps1', 'configure-client.ps1', 'version.txt')) {
        $path = Join-Path $Source $file
        if (Test-Path $path) { Copy-Item -Path $path -Destination $InstallDir -Force }
    }
    # Files extracted from a downloaded zip carry the "downloaded from the internet" mark; clear it.
    Get-ChildItem -Path $InstallDir -Recurse -File | Unblock-File
    Write-Host "  MCP server -> $serverTarget"

    # MCP client configuration.
    Invoke-ConfigureClient (Join-Path $InstallDir 'configure-client.ps1') @{ ClaudeDesktop = (-not $NoClaudeDesktop) }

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
    Write-Host "Config snippet for other MCP clients: $InstallDir\mcp-config.json"
    if (-not $NoClaudeDesktop) { Write-Host 'Restart Claude Desktop to load the server.' }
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

    # Use the installed copy of configure-client.ps1, or the one next to this script.
    $configure = Join-Path $InstallDir 'configure-client.ps1'
    if (-not (Test-Path $configure)) { $configure = Join-Path $Source 'configure-client.ps1' }
    Invoke-ConfigureClient $configure @{ Remove = $true }

    # This script may be running from $InstallDir; PowerShell has already read it, so it can be deleted.
    if (Test-Path $InstallDir) { Remove-Item $InstallDir -Recurse -Force; Write-Host "  Removed $InstallDir" }
    if (Test-Path $UninstallKey) { Remove-Item $UninstallKey -Recurse -Force }

    Write-Host ''
    Write-Host "$AppName is uninstalled." -ForegroundColor Green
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
