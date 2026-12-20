# SPDX-License-Identifier: GPL-3.0-or-later
param(
    [Parameter(Mandatory=$true)][ValidateSet('ocr','seshat')][string]$Tool,
    [Parameter(Mandatory=$true)][ValidateSet('install','remove')][string]$Operation
)
$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$jobs = Join-Path $PSScriptRoot 'optional_jobs'
# Never traverse junctions/symlinks when deleting managed runtime data.
function Assert-PlainPath([string]$path) {
    $current = $path
    while ($current) {
        if ((Test-Path -LiteralPath $current) -and ((Get-Item -LiteralPath $current -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "Refusing linked path: $current"
        }
        $parent = Split-Path -Parent $current
        if (-not $parent -or $parent -eq $current) { break }
        $current = $parent
    }
}
function Assert-PlainTree([string]$path) {
    if (-not (Test-Path -LiteralPath $path)) { return }
    $item = Get-Item -LiteralPath $path -Force
    if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Refusing linked path: $path" }
    if ($item.PSIsContainer) {
        foreach ($child in (Get-ChildItem -LiteralPath $path -Force)) { Assert-PlainTree $child.FullName }
    }
}
Assert-PlainPath $jobs
New-Item -ItemType Directory -Force -Path $jobs | Out-Null
$log = Join-Path $jobs "$Tool.log"
$status = Join-Path $jobs "$Tool.status"
$pidFile = Join-Path $jobs "$Tool.pid"
foreach ($path in @($log,$status,$pidFile)) { Assert-PlainPath $path }
# Per-installation, per-tool lock also protects against two NotLight processes.
$sha = [Security.Cryptography.SHA256]::Create()
$hash = [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($root.ToLowerInvariant()))).Replace('-','')
$sha.Dispose()
$mutex = [Threading.Mutex]::new($false, "Local\NotLightOptional-$hash-$Tool")
$locked = $false
try {
    try { $locked = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $locked = $true }
    if (-not $locked) { exit 3 }
    Set-Content -LiteralPath $pidFile -Value $PID -Encoding ascii
    Set-Content -LiteralPath $status -Value "running:$Operation" -Encoding ascii
    Set-Content -LiteralPath $log -Value "NotLight $Tool $Operation" -Encoding utf8
    $paddle = Join-Path $root 'tools\paddle_formula\windows'
    $seshat = Join-Path $root 'tools\runtimes\seshat'
    $targets = if ($Tool -eq 'ocr') {
        @('python','model','cache','installed-packages.txt','.NOTLIGHT_RUNTIME_INFO.json','.NOTLIGHT_RUNTIME_READY.json') | ForEach-Object { Join-Path $paddle $_ }
    } else { @($seshat) }
    foreach ($target in $targets) { Assert-PlainPath $target; Assert-PlainTree $target }
    if ($Operation -eq 'remove') {
        # Only explicitly enumerated provider-owned paths; never boards, settings,
        # shared Python Compute, external environment overrides or arbitrary paths.
        foreach ($target in $targets) {
            if (Test-Path -LiteralPath $target) {
                Add-Content -LiteralPath $log -Value "Removing $target"
                Remove-Item -LiteralPath $target -Recurse -Force -ErrorAction Stop
            }
        }
    } else {
        $installer = if ($Tool -eq 'ocr') { Join-Path $paddle 'INSTALL_CPU_RUNTIME.ps1' } else { Join-Path $root 'tools\seshat\ensure_windows.ps1' }
        Assert-PlainPath $installer
        if (-not (Test-Path -LiteralPath $installer -PathType Leaf)) { throw "Installer missing: $installer" }
        $arguments = @('-NoProfile','-NonInteractive','-ExecutionPolicy','Bypass','-File',$installer)
        if ($Tool -eq 'seshat') { $arguments += '-TemporaryWorkspace' }
        # Native output is streamed to disk; no game/UI thread waits for this process.
        $ErrorActionPreference = "Continue"
        & "$PSHOME\powershell.exe" @arguments 2>&1 | ForEach-Object { Add-Content -LiteralPath $log -Value ([string]$_) -Encoding utf8 }
        $installerExit = $LASTEXITCODE
        $ErrorActionPreference = "Stop"
        if ($installerExit -ne 0) { throw "Installer exit code: $installerExit" }
    }
    Set-Content -LiteralPath $status -Value 'done' -Encoding ascii
    exit 0
} catch {
    if ($locked) {
        Add-Content -LiteralPath $log -Value ($_ | Out-String) -Encoding utf8
        Set-Content -LiteralPath $status -Value 'failed' -Encoding ascii
    }
    exit 1
} finally {
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
