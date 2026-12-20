# SPDX-License-Identifier: GPL-3.0-or-later
# Direct entry point for PowerShell, independent of CMD/BAT file associations.
param(
    [string]$Godot = "",
    [switch]$DebugBuild,
    [switch]$Offline,
    [switch]$SkipDependencySetup,
    [switch]$PinnedDependencies,
    [switch]$CheckOnly,
    [switch]$SmokeOnly,
    [switch]$IncludeSeshat,
    [switch]$LauncherCheck
)
$ErrorActionPreference = 'Stop'
$builder = Join-Path $PSScriptRoot 'tools\build_windows.ps1'
if (-not (Test-Path -LiteralPath $builder -PathType Leaf)) { throw "Build script missing: $builder" }
if ($LauncherCheck) {
    Write-Host 'NotLight build launcher OK (no build performed).'
    return
}
[void]$PSBoundParameters.Remove('LauncherCheck')
& $builder @PSBoundParameters
