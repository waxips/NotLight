# SPDX-License-Identifier: GPL-3.0-or-later
# Shared gate for the actual source main scene, local EXE and public ZIP.
# Dot-source from the build or the CI checkout; no dependency installation here.
. (Join-Path $PSScriptRoot 'windows_runtime_reuse.ps1')

function Invoke-NotLightApplicationStartup {
    param(
        [Parameter(Mandatory = $true)][string]$Executable,
        [Parameter(Mandatory = $true)][string]$WorkingDirectory,
        [Parameter(Mandatory = $true)][string]$LogPath,
        [string]$ProjectPath = '',
        [string]$Label = 'NotLight application startup'
    )
    $ErrorActionPreference = 'Stop'
    $Executable = (Resolve-Path -LiteralPath $Executable).Path
    $WorkingDirectory = (Resolve-Path -LiteralPath $WorkingDirectory).Path
    $LogPath = [IO.Path]::GetFullPath($LogPath)
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $LogPath) | Out-Null
    # Unique profile per process, never edit global APPDATA or the actual user data.
    $profileRoot = Join-Path ([IO.Path]::GetTempPath()) ('notlight-startup-' + [Guid]::NewGuid().ToString('N'))
    $roaming = Join-Path $profileRoot 'Roaming'
    $local = Join-Path $profileRoot 'Local'
    New-Item -ItemType Directory -Force -Path $roaming,$local | Out-Null
    try {
        if (Test-Path -LiteralPath $LogPath) { Remove-Item -LiteralPath $LogPath -Force }
        $arguments = @('--headless')
        if ($ProjectPath) { $arguments += @('--path', (Resolve-Path -LiteralPath $ProjectPath).Path) }
        $arguments += @('--log-file', $LogPath, '--', '--notlight-startup-smoke')
        Write-Host "[Godot] $Label"
        $envOverrides = @{ APPDATA = $roaming; LOCALAPPDATA = $local; NOTLIGHT_SMOKE_PROFILE = $profileRoot }
        # The same headless source check can also run on a Linux host.
        if ([Environment]::OSVersion.Platform -eq [PlatformID]::Unix) {
            $envOverrides['XDG_DATA_HOME'] = $roaming
        }
        $result = Invoke-NotLightNative $Executable $arguments 120000 $WorkingDirectory $envOverrides
        $nativeText = [string]$result.Output
        [IO.File]::WriteAllText(($LogPath + '.process.log'), $nativeText, (New-Object System.Text.UTF8Encoding($false)))
        Write-Host $nativeText
        if (-not (Test-Path -LiteralPath $LogPath -PathType Leaf)) { throw "$Label did not create its Godot log (exit $($result.ExitCode))." }
        $godotText = Get-Content -LiteralPath $LogPath -Raw -Encoding UTF8
        $text = $nativeText + "`n" + $godotText
        $fatalPattern = '(?im)^\s*(ERROR:|SCRIPT ERROR:|Parse Error:|Compile Error:|Failed to load script|Failed to compile dependent scripts)'
        $fatal = [regex]::Match($text, $fatalPattern + '[^\r\n]*')
        if ($result.ExitCode -ne 0 -or $fatal.Success) {
            $detail = if ($fatal.Success) { $fatal.Value.Trim() } else { 'See startup logs.' }
            throw "$Label failed (exit $($result.ExitCode)): $detail"
        }
        if ($godotText -notmatch '(?m)^NotLight application startup smoke passed\.\s*$') { throw "$Label did not reach the application readiness marker." }
        Write-Host "$Label verified. Log: $LogPath"
    } finally {
        Remove-Item -LiteralPath $profileRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}
