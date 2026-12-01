<#
.SYNOPSIS
    Builds everything and produces the installer.

.DESCRIPTION
    1. Builds and smoke-tests the MCP server (server\build\index.mjs).
    2. Builds the add-in for every supported Revit version.
    3. Stages dist\addin\<year>\ and dist\server\ (with a portable node.exe).
    4. Compiles installer\RevitMcpLite.iss into dist\installer\ (needs Inno Setup 6).

    Requirements: Windows, Node.js 18+, .NET SDK 8 and 10, Inno Setup 6.

.EXAMPLE
    .\scripts\build.ps1
.EXAMPLE
    .\scripts\build.ps1 -Version 1.2.0 -SkipInstaller
#>
param(
    [string]$Version,
    [switch]$SkipInstaller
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
foreach ($year in $years) {
    $source = Join-Path $root "plugin\bin\AddIn $year Release R$($year.Substring(2))"
    foreach ($required in @('RevitMcpLite.addin', 'RevitMcpLite\RevitMcpLite.dll', 'RevitMcpLite\Commands\commandRegistry.json')) {
        if (-not (Test-Path (Join-Path $source $required))) { throw "Missing build output: $source\$required" }
    }
    $target = Join-Path $dist "addin\$year"
    New-Item -ItemType Directory -Force -Path $target | Out-Null
    Copy-Item -Path (Join-Path $source '*') -Destination $target -Recurse -Force
}

$serverDist = Join-Path $dist 'server'
New-Item -ItemType Directory -Force -Path $serverDist | Out-Null
Copy-Item (Join-Path $root 'server\build\index.mjs') $serverDist

# Bundle a portable Node.js runtime so users need nothing pre-installed.
$nodeVersion = (& node --version).Trim()
$nodeUrl = "https://nodejs.org/dist/$nodeVersion/win-x64/node.exe"
Write-Host "==> Download portable Node.js $nodeVersion" -ForegroundColor Cyan
Invoke-WebRequest -Uri $nodeUrl -OutFile (Join-Path $serverDist 'node.exe') -UseBasicParsing

Write-Host "Staged $dist"

# --- 4. Installer ------------------------------------------------------------
if ($SkipInstaller) { return }

$iscc = Get-Command iscc.exe -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source
if (-not $iscc) {
    $candidate = Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6\ISCC.exe'
    if (Test-Path $candidate) { $iscc = $candidate }
}
if (-not $iscc) { throw 'Inno Setup 6 (ISCC.exe) not found. Install it from https://jrsoftware.org/isdl.php or pass -SkipInstaller.' }

Invoke-Checked 'Compile installer' { & $iscc "/DAppVersion=$Version" (Join-Path $root 'installer\RevitMcpLite.iss') }
Get-ChildItem (Join-Path $dist 'installer') | ForEach-Object { Write-Host "Installer: $($_.FullName)" -ForegroundColor Green }
