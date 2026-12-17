<#
.SYNOPSIS
    Builds everything into one installer: dist\RevitMcpLite-Setup-<version>.exe.

.DESCRIPTION
    1. Builds and smoke-tests the MCP server (server\build\index.mjs).
    2. Builds the add-in for every supported Revit version.
    3. Stages the installer's contents: install.ps1, addin\<year>\ and server\ (with a portable node.exe).
    4. Builds installer\Setup with those contents embedded, as dist\RevitMcpLite-Setup-<version>.exe.

    Requirements: Windows, Node.js 18+, .NET SDK 8 and 10.

.EXAMPLE
    .\scripts\build.ps1
.EXAMPLE
    .\scripts\build.ps1 -Version 1.2.0
#>
param(
    [string]$Version
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$dist = Join-Path $root 'dist'
$years = @('2023', '2024', '2025', '2026', '2027')

Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem

# Zips a folder's contents, with forward-slash entry names as the zip format expects.
function New-ZipFromDirectory([string]$Directory, [string]$ZipPath) {
    if (Test-Path $ZipPath) { Remove-Item $ZipPath -Force }
    $full = (Resolve-Path $Directory).Path.TrimEnd('\')
    $archive = [System.IO.Compression.ZipFile]::Open($ZipPath, [System.IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($file in Get-ChildItem -Path $full -Recurse -File) {
            $name = $file.FullName.Substring($full.Length + 1).Replace('\', '/')
            [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
                $archive, $file.FullName, $name, [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
        }
    } finally {
        $archive.Dispose()
    }
}

function Invoke-Checked([string]$What, [scriptblock]$Command) {
    Write-Host "==> $What" -ForegroundColor Cyan
    & $Command
    if ($LASTEXITCODE -ne 0) { throw "$What failed (exit code $LASTEXITCODE)" }
}

# --- 0. Check the tools are there before spending minutes on a partial build --
# Each missing item maps to the winget package that provides it.
$missing = [ordered]@{}
if (-not (Get-Command node -ErrorAction SilentlyContinue) -or -not (Get-Command npm -ErrorAction SilentlyContinue)) {
    $missing['Node.js (node, npm)'] = 'OpenJS.NodeJS.LTS'
}
$sdks = ''
if (Get-Command dotnet -ErrorAction SilentlyContinue) { $sdks = (& dotnet --list-sdks 2>$null) -join "`n" }
foreach ($major in @('8', '10')) {
    if ($sdks -notmatch "(?m)^$major\.") { $missing[".NET SDK $major"] = "Microsoft.DotNet.SDK.$major" }
}
if ($missing.Count -gt 0) {
    Write-Host "Missing: $($missing.Keys -join ', '). Install with:" -ForegroundColor Red
    foreach ($package in $missing.Values) { Write-Host "  winget install $package" }
    Write-Host 'then open a new terminal so PATH is refreshed, and run this again.'
    exit 1
}

# Clear dist\ now, so a locked file (a setup exe still running) fails fast, not after a full build.
if (Test-Path $dist) {
    try {
        Remove-Item $dist -Recurse -Force
    } catch {
        Write-Host "Could not clear $dist`: $($_.Exception.Message)" -ForegroundColor Red
        Write-Host 'A file in it is in use. Close any RevitMcpLite-Setup window still open (or run:'
        Write-Host '  Get-Process RevitMcpLite-Setup -ErrorAction SilentlyContinue | Stop-Process'
        Write-Host ') and close File Explorer windows showing dist\, then run this again.'
        exit 1
    }
}

if (-not $Version) {
    $Version = (Get-Content (Join-Path $root 'server\package.json') -Raw | ConvertFrom-Json).version
}
Write-Host "Building Revit MCP Lite $Version"

# --- 1. MCP server ----------------------------------------------------------
Push-Location (Join-Path $root 'server')
try {
    Invoke-Checked 'npm ci' { npm ci }
    Invoke-Checked 'Build and smoke-test MCP server' { npm test }
} finally {
    Pop-Location
}

# --- 2. Revit add-in, one build per Revit version ----------------------------
$sln = Join-Path $root 'RevitMcpLite.sln'
$msbuild = Get-Command msbuild.exe -ErrorAction SilentlyContinue
foreach ($year in $years) {
    $config = "Release R$($year.Substring(2))"
    # Revit 2023/2024 target .NET Framework 4.8: prefer full MSBuild when it is available.
    if ($msbuild -and [int]$year -le 2024) {
        Invoke-Checked "Build add-in for Revit $year" { msbuild $sln "-p:Configuration=$config" -restore -v:minimal -nologo }
    } else {
        Invoke-Checked "Build add-in for Revit $year" { dotnet build $sln -c $config -v:minimal -nologo }
    }
}

# --- 3. Stage the installer's contents --------------------------------------
$stage = Join-Path $dist 'payload'

foreach ($year in $years) {
    $source = Join-Path $root "plugin\bin\AddIn $year Release R$($year.Substring(2))"
    foreach ($required in @('RevitMcpLite.addin', 'RevitMcpLite\RevitMcpLite.dll', 'RevitMcpLite\Commands\commandRegistry.json')) {
        if (-not (Test-Path (Join-Path $source $required))) { throw "Missing build output: $source\$required" }
    }
    $target = Join-Path $stage "addin\$year"
    New-Item -ItemType Directory -Force -Path $target | Out-Null
    Copy-Item -Path (Join-Path $source '*') -Destination $target -Recurse -Force
}

# The server, with a portable Node.js runtime so users need nothing pre-installed.
$serverDist = Join-Path $stage 'server'
New-Item -ItemType Directory -Force -Path $serverDist | Out-Null
Copy-Item (Join-Path $root 'server\build\index.mjs') $serverDist

$nodeVersion = (& node --version).Trim()
$nodeUrl = "https://nodejs.org/dist/$nodeVersion/win-x64/node.exe"
Write-Host "==> Download portable Node.js $nodeVersion" -ForegroundColor Cyan
Invoke-WebRequest -Uri $nodeUrl -OutFile (Join-Path $serverDist 'node.exe') -UseBasicParsing

Copy-Item (Join-Path $root 'installer\install.ps1') $stage
[System.IO.File]::WriteAllText((Join-Path $stage 'version.txt'), $Version)

# --- 4. Setup exe ------------------------------------------------------------
$payload = Join-Path $dist 'payload.zip'
New-ZipFromDirectory $stage $payload
$setupOut = Join-Path $dist 'setup-build'
$setupProject = Join-Path $root 'installer\Setup\RevitMcpLite.Setup.csproj'
Invoke-Checked 'Build setup exe' {
    dotnet build $setupProject -c Release -v:minimal -nologo -o $setupOut "-p:PayloadZip=$payload" "-p:Version=$Version"
}
$setupExe = Join-Path $dist "RevitMcpLite-Setup-$Version.exe"
Copy-Item (Join-Path $setupOut 'RevitMcpLite-Setup.exe') $setupExe
Remove-Item $stage, $setupOut, $payload -Recurse -Force

Write-Host "Installer: $setupExe" -ForegroundColor Green
