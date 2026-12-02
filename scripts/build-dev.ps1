<#
.SYNOPSIS
    Builds the add-in for every Revit version installed on this computer and
    deploys each build to that version's add-ins folder, ready to debug.

.DESCRIPTION
    For each installed Revit version (2023-2027) this builds the matching
    "Debug R<yy>" configuration of RevitMcpLite.sln. Debug builds copy the
    add-in into %AppData%\Autodesk\Revit\Addins\<year>\ as part of the build.

    Close Revit first: it locks the add-in DLLs while it is running.

    Requirements: .NET SDK 8 or later (Revit 2023-2026), .NET SDK 10 (Revit 2027).

.PARAMETER Years
    Build for these versions instead of the detected ones, for example -Years 2025,2026.

.EXAMPLE
    .\scripts\build-dev.ps1
.EXAMPLE
    .\scripts\build-dev.ps1 -Years 2025,2026
#>
param(
    [string[]]$Years
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$sln = Join-Path $root 'RevitMcpLite.sln'
$supported = @('2023', '2024', '2025', '2026', '2027')

function Test-RevitInstalled([string]$Year) {
    # Default install location, or the machine-wide Addins folder Revit creates
    # (covers installs on another drive).
    return (Test-Path (Join-Path $env:ProgramFiles "Autodesk\Revit $Year\Revit.exe")) -or
           (Test-Path (Join-Path $env:ProgramData "Autodesk\Revit\Addins\$Year"))
}

# --- Which versions ----------------------------------------------------------
if ($Years) {
    $Years = @($Years | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    $unknown = @($Years | Where-Object { $supported -notcontains $_ })
    if ($unknown.Count -gt 0) { throw "Unsupported Revit version(s): $($unknown -join ', '). Supported: $($supported -join ', ')." }
} else {
    $Years = @($supported | Where-Object { Test-RevitInstalled $_ })
    if ($Years.Count -eq 0) { throw "No installed Revit version found ($($supported -join ', ')). Use -Years to choose versions by hand." }
}
Write-Host "Building for Revit $($Years -join ', ')" -ForegroundColor Cyan

# --- Preconditions -----------------------------------------------------------
if (Get-Process -Name 'Revit' -ErrorAction SilentlyContinue) {
    throw 'Revit is running and has the add-in files locked. Close Revit and run this again.'
}

if (-not (Get-Command dotnet -ErrorAction SilentlyContinue)) { throw 'The .NET SDK (dotnet) was not found on PATH.' }
$sdkMajors = @(& dotnet --list-sdks | ForEach-Object { [int]($_ -split '\.')[0] })
$maxSdk = ($sdkMajors | Measure-Object -Maximum).Maximum
if (-not $maxSdk -or $maxSdk -lt 8) { throw '.NET SDK 8 or later is required.' }

$msbuild = Get-Command msbuild.exe -ErrorAction SilentlyContinue

# --- Build each version ------------------------------------------------------
$results = @()
foreach ($year in $Years) {
    $config = "Debug R$($year.Substring(2))"
    $target = Join-Path $env:APPDATA "Autodesk\Revit\Addins\$year"

    if ($year -eq '2027' -and $maxSdk -lt 10) {
        Write-Warning 'Revit 2027 needs the .NET 10 SDK, which is not installed. Skipping.'
        $results += [pscustomobject]@{ Revit = $year; Result = 'Skipped (.NET 10 SDK missing)'; DeployedTo = '' }
        continue
    }

    Write-Host "==> Revit $year ($config)" -ForegroundColor Cyan
    # Revit 2023/2024 target .NET Framework 4.8: prefer full MSBuild when it is available.
    if ($msbuild -and [int]$year -le 2024) {
        & msbuild $sln "-p:Configuration=$config" -restore -v:minimal -nologo
    } else {
        & dotnet build $sln -c $config -v:minimal -nologo
    }

    if ($LASTEXITCODE -eq 0) {
        $results += [pscustomobject]@{ Revit = $year; Result = 'OK'; DeployedTo = $target }
    } else {
        $results += [pscustomobject]@{ Revit = $year; Result = 'FAILED'; DeployedTo = '' }
    }
}

# --- Summary -----------------------------------------------------------------
Write-Host ''
$results | Format-Table -AutoSize | Out-String | Write-Host
if (@($results | Where-Object { $_.Result -ne 'OK' }).Count -gt 0) { exit 1 }
