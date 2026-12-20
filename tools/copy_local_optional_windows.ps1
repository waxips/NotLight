param([switch]$IncludeSeshat)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$dist = Join-Path $root 'dist'
if (-not (Test-Path -LiteralPath (Join-Path $dist 'NotLight.exe') -PathType Leaf)) { throw 'Run BUILD_WINDOWS.bat first.' }
function Copy-Local([string]$Relative) {
    $source = Join-Path $root $Relative; $destination = Join-Path $dist $Relative
    if (-not (Test-Path -LiteralPath $source)) { throw "Missing local runtime file: $source" }
    foreach ($path in @($source,$destination)) {
        if ((Test-Path -LiteralPath $path) -and ((Get-Item -LiteralPath $path -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "Refusing runtime junction: $path" }
    }
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $destination) | Out-Null
    if (Test-Path -LiteralPath $destination) { Remove-Item -LiteralPath $destination -Recurse -Force }
    Copy-Item -LiteralPath $source -Destination $destination -Recurse -Force
}
foreach ($provider in @('paddle_formula','python_compute')) {
    $base = "tools\$provider\windows"
    $checker = Join-Path $root "$base\CHECK_RUNTIME.ps1"
    $python = if ($provider -eq 'paddle_formula') { "$base\python\tools\python.exe" } else { "$base\python\python.exe" }
    if (-not (Test-Path -LiteralPath (Join-Path $root $python) -PathType Leaf)) { Write-Warning "Skipping absent $provider; install in source first if needed."; continue }
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $checker
    if ($LASTEXITCODE -ne 0) { throw "Source $provider check failed." }
    Copy-Local "$base\python"
    if ($provider -eq 'paddle_formula') {
        foreach ($name in @('model','.NOTLIGHT_RUNTIME_INFO.json','.NOTLIGHT_RUNTIME_READY.json','installed-packages.txt')) { Copy-Local "$base\$name" }
    } else { Copy-Local "$base\.NOTLIGHT_COMPUTE_RUNTIME_READY.json" }
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $dist "$base\CHECK_RUNTIME.ps1")
    if ($LASTEXITCODE -ne 0) { throw "Copied $provider runtime check failed." }
}
if ($IncludeSeshat) { Copy-Local 'tools\runtimes\seshat' }
Write-Host 'Local optional runtimes copied. Run dist\NotLight.exe directly. Do not distribute dist.'
