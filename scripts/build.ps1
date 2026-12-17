<#
.SYNOPSIS
    Builds everything and produces the release zip.

.DESCRIPTION
    1. Builds and smoke-tests the MCP server (server\build\index.mjs).
    2. Builds the add-in for every supported Revit version.
    3. Stages dist\RevitMcpLite-<version>\: install.cmd, install.ps1, configure-client.ps1,
       addin\<year>\ and server\ (with a portable node.exe).
    4. Zips it to dist\RevitMcpLite-<version>.zip.

    Requirements: Windows, Node.js 18+, .NET SDK 8 and 10.

.EXAMPLE
    .\scripts\build.ps1
.EXAMPLE
    .\scripts\build.ps1 -Version 1.2.0 -SkipZip
#>
param(
    [string]$Version,
    [switch]$SkipZip
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$dist = Join-Path $root 'dist'
$years = @('2023', '2024', '2025', '2026', '2027')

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

# --- 3. Stage dist -----------------------------------------------------------
if (Test-Path $dist) { Remove-Item $dist -Recurse -Force }
$packageName = "RevitMcpLite-$Version"
$stage = Join-Path $dist $packageName

foreach ($year in $years) {
    $source = Join-Path $root "plugin\bin\AddIn $year Release R$($year.Substring(2))"
    foreach ($required in @('RevitMcpLite.addin', 'RevitMcpLite\RevitMcpLite.dll', 'RevitMcpLite\Commands\commandRegistry.json')) {
        if (-not (Test-Path (Join-Path $source $required))) { throw "Missing build output: $source\$required" }
    }
    $target = Join-Path $stage "addin\$year"
    New-Item -ItemType Directory -Force -Path $target | Out-Null
    Copy-Item -Path (Join-Path $source '*') -Destination $target -Recurse -Force
}

$serverDist = Join-Path $stage 'server'
New-Item -ItemType Directory -Force -Path $serverDist | Out-Null
Copy-Item (Join-Path $root 'server\build\index.mjs') $serverDist

# Bundle a portable Node.js runtime so users need nothing pre-installed.
$nodeVersion = (& node --version).Trim()
$nodeUrl = "https://nodejs.org/dist/$nodeVersion/win-x64/node.exe"
Write-Host "==> Download portable Node.js $nodeVersion" -ForegroundColor Cyan
Invoke-WebRequest -Uri $nodeUrl -OutFile (Join-Path $serverDist 'node.exe') -UseBasicParsing

foreach ($file in @('install.cmd', 'install.ps1', 'configure-client.ps1')) {
    Copy-Item (Join-Path $root "installer\$file") $stage
}
[System.IO.File]::WriteAllText((Join-Path $stage 'version.txt'), $Version)

Write-Host "Staged $stage"

# --- 4. Zip ------------------------------------------------------------------
if ($SkipZip) { return }

$zip = Join-Path $dist "$packageName.zip"
Write-Host "==> Zip $packageName" -ForegroundColor Cyan
Add-Type -AssemblyName System.IO.Compression.FileSystem
# includeBaseDirectory = true, so the zip extracts to one RevitMcpLite-<version> folder.
[System.IO.Compression.ZipFile]::CreateFromDirectory($stage, $zip, [System.IO.Compression.CompressionLevel]::Optimal, $true)
Write-Host "Release zip: $zip" -ForegroundColor Green
