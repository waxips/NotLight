# SPDX-License-Identifier: GPL-3.0-or-later
param([string]$Root = '')
$ErrorActionPreference = 'Stop'
if (-not $Root) { $Root = Split-Path -Parent $PSScriptRoot }
$Root = (Resolve-Path -LiteralPath $Root).Path
function Get-Bytes([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return [long]0 }
    $item = Get-Item -LiteralPath $Path -Force
    if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { return [long]0 }
    if (-not $item.PSIsContainer) { return [long]$item.Length }
    $total = [long]0
    $pending = New-Object 'System.Collections.Generic.Stack[string]'
    $pending.Push($item.FullName)
    while ($pending.Count -gt 0) {
        $current = $pending.Pop()
        foreach ($child in Get-ChildItem -LiteralPath $current -Force) {
            if ($child.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
            if ($child.PSIsContainer) { $pending.Push($child.FullName) } else { $total += $child.Length }
        }
    }
    return $total
}
$groups = [ordered]@{
    'FFmpeg CLI' = @('tools\ffmpeg\windows'); 'EIRTeam FFmpeg' = @('addons\ffmpeg\win64');
    'Poppler' = @('tools\poppler\windows'); 'qpdf' = @('tools\qpdf\windows');
    'Typst' = @('tools\typst\windows'); 'MiTeX' = @('tools\typst\packages\local');
    'Paddle OCR Python and packages' = @('tools\paddle_formula\windows\python');
    'Paddle OCR model' = @('tools\paddle_formula\windows\model');
    'Python Compute' = @('tools\python_compute\windows\python'); 'Seshat' = @('tools\runtimes\seshat')
}
$rows = @(); $total = [long]0
foreach ($name in $groups.Keys) {
    $bytes = [long]0
    foreach ($rel in $groups[$name]) { $bytes += Get-Bytes (Join-Path $Root $rel) }
    if ($name -eq 'EIRTeam FFmpeg' -and (Test-Path -LiteralPath (Join-Path $Root 'NotLight.exe'))) {
        foreach ($file in Get-ChildItem -LiteralPath $Root -File -Filter '*.dll') { $bytes += $file.Length }
    }
    $total += $bytes
    $rows += [pscustomobject]@{ Component=$name; MB=[math]::Round($bytes/1e6,1); GiB=[math]::Round($bytes/1GB,3); Bytes=$bytes }
}
Write-Host "Runtime size report: $Root (logical file bytes; no junction traversal)"
$rows | Format-Table -AutoSize
Write-Host ('TOOLS TOTAL: {0:N3} GB / {1:N3} GiB' -f ($total/1e9),($total/1GB))
$cache = (Get-Bytes (Join-Path $Root 'tools\paddle_formula\windows\cache')) + (Get-Bytes (Join-Path $Root 'tools\downloads')) + (Get-Bytes (Join-Path $Root '.notlight-downloads'))
$compiler = Get-Bytes (Join-Path $Root 'tools\toolchains')
$app = (Get-Bytes (Join-Path $Root 'NotLight.exe')) + (Get-Bytes (Join-Path $Root 'NotLight.pck'))
Write-Host ('Known caches: {0:N3} GB; temporary toolchains: {1:N3} GB; EXE/PCK: {2:N3} GB' -f ($cache/1e9),($compiler/1e9),($app/1e9))
Write-Host 'Zero means not present at this location; source and dist are separate copies.'
