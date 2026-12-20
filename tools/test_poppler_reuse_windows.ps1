# Windows integration test. Run only after the pinned source runtime is installed.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$testRoot = Join-Path ([IO.Path]::GetTempPath()) ('NotLight Poppler reuse ' + [Guid]::NewGuid().ToString('N'))
try {
    New-Item -ItemType Directory -Force -Path (Join-Path $testRoot 'tools\poppler'),(Join-Path $testRoot 'tools\fixtures') | Out-Null
    Copy-Item -LiteralPath (Join-Path $root 'tools\windows_runtime_reuse.ps1') -Destination (Join-Path $testRoot 'tools')
    Copy-Item -LiteralPath (Join-Path $root 'tools\poppler\refresh_windows_runtime.ps1'),(Join-Path $root 'tools\poppler\RUNTIME_SHA256SUMS.txt') -Destination (Join-Path $testRoot 'tools\poppler')
    Copy-Item -LiteralPath (Join-Path $root 'tools\fixtures\export_runtime_smoke.pdf') -Destination (Join-Path $testRoot 'tools\fixtures')
    Copy-Item -LiteralPath (Join-Path $root 'THIRD_PARTY_LICENSES') -Destination (Join-Path $testRoot 'THIRD_PARTY_LICENSES') -Recurse
    $nested = Join-Path $testRoot 'tools\poppler\extracted\poppler-26.02.0'
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $nested) | Out-Null
    Copy-Item -LiteralPath (Join-Path $root 'tools\poppler\windows') -Destination $nested -Recurse
    $script = Join-Path $testRoot 'tools\poppler\refresh_windows_runtime.ps1'
    $canonical = Join-Path $testRoot 'tools\poppler\windows'
    & $script -ProjectRoot $testRoot -Offline
    $exe = Join-Path $canonical 'Library\bin\pdfinfo.exe'
    if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) { throw 'Nested Poppler was not adopted' }
    $stamp = (Get-Item -LiteralPath $exe).LastWriteTimeUtc
    Remove-Item -LiteralPath (Join-Path $canonical 'share\poppler\COPYING.gpl3')
    & $script -ProjectRoot $testRoot -Offline
    if (-not (Test-Path -LiteralPath (Join-Path $canonical 'share\poppler\COPYING.gpl3'))) { throw 'Missing license was not repaired' }
    if ((Get-Item -LiteralPath $exe).LastWriteTimeUtc -ne $stamp) { throw 'Verified Poppler was unnecessarily replaced' }
    # No pristine alternate remains. A changed non-executable license must not force a local download.
    Remove-Item -LiteralPath $nested -Recurse -Force
    Add-Content -LiteralPath (Join-Path $canonical 'share\poppler\COPYING.gpl3') -Value 'Local test marker'
    & $script -ProjectRoot $testRoot -Offline -AllowLocalPoppler
    if (-not (Test-Path -LiteralPath (Join-Path $canonical '.notlight-local-poppler'))) { throw 'Local-only fallback was not marked' }
    if ((Get-Item -LiteralPath $exe).LastWriteTimeUtc -ne $stamp) { throw 'Working local Poppler was unnecessarily replaced' }
    $refused = $false
    try { & $script -ProjectRoot $testRoot -Offline } catch { $refused = $_.Exception.Message -like 'Offline:*' }
    if (-not $refused) { throw 'Pinned offline mode did not reject modified local runtime' }
    Write-Host 'Poppler nested adoption, license recovery, local reuse and strict refusal passed.'
} finally { Remove-Item -LiteralPath $testRoot -Recurse -Force -ErrorAction SilentlyContinue }
