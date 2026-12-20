# SPDX-License-Identifier: GPL-3.0-or-later
param([Parameter(Mandatory=$true)][string]$RuntimeRoot, [Parameter(Mandatory=$true)][string]$InputPath)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'runtime_windows.ps1')
try {
    $result = Invoke-NotLightSeshatRecognition $RuntimeRoot $InputPath
    try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch { }
    [Console]::Out.Write($result.Stdout)
    [Console]::Error.Write($result.Stderr)
    exit $result.ExitCode
} catch { [Console]::Error.WriteLine($_.Exception.Message); exit 1 }
