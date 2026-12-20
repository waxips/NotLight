param([string]$Godot = "")
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'windows_runtime_reuse.ps1')
$checks = [ordered]@{
 'tools\ffmpeg\windows\bin\ffmpeg.exe' = '-version'
 'tools\ffmpeg\windows\bin\ffprobe.exe' = '-version'
 'tools\poppler\windows\Library\bin\pdfinfo.exe' = '-v'
 'tools\poppler\windows\Library\bin\pdftoppm.exe' = '-v'
 'tools\qpdf\windows\bin\qpdf.exe' = '--version'
 'tools\typst\windows\typst.exe' = '--version'
}
$failed = 0
foreach ($relative in $checks.Keys) {
 $exe = Join-Path $root $relative
 if (-not (Test-NotLightVersion $exe $checks[$relative] '\S')) { Write-Host "FAIL: $relative"; $failed++ } else { Write-Host "OK: $relative" }
}
foreach ($script in @('check_qpdf_windows.ps1','check_formula_runtime_windows.ps1')) {
 $env:NOTLIGHT_LOCAL_BUILD = '1'
 try { & (Join-Path $PSScriptRoot $script) } catch { Write-Host "FAIL: $script : $_"; $failed++ }
}
try {
 $fixture = Join-Path $root 'tools\fixtures\export_runtime_smoke.pdf'
 $bin = Join-Path $root 'tools\poppler\windows\Library\bin'
 $probe = Invoke-NotLightNative (Join-Path $bin 'pdfinfo.exe') @($fixture)
 if ($probe.ExitCode -ne 0 -or $probe.Output -notmatch '(?im)^Pages:\s+1\s*$') { throw "PDF smoke failed: $($probe.Output)" }
 $prefix = Join-Path ([IO.Path]::GetTempPath()) ('notlight-diagnostic-' + [Guid]::NewGuid().ToString('N'))
 try {
  $probe = Invoke-NotLightNative (Join-Path $bin 'pdftoppm.exe') @('-q','-f','1','-l','1','-singlefile','-png','-scale-to','256',$fixture,$prefix)
  if ($probe.ExitCode -ne 0 -or -not (Test-Path -LiteralPath "$prefix.png")) { throw "PNG smoke failed: $($probe.Output)" }
  if ([BitConverter]::ToString([IO.File]::ReadAllBytes("$prefix.png")[0..7]) -ne '89-50-4E-47-0D-0A-1A-0A') { throw 'Invalid PNG' }
 } finally { Remove-Item -LiteralPath "$prefix.png" -Force -ErrorAction SilentlyContinue }
 Write-Host 'OK: Poppler PDF and PNG smoke'
} catch { Write-Host "FAIL: Poppler smoke : $_"; $failed++ }
try { & (Join-Path $PSScriptRoot 'resolve_godot_windows.ps1') -Godot $Godot -Offline -PassThru | Out-Host } catch { Write-Host "FAIL: Godot : $_"; $failed++ }
Write-Host "Diagnostic failures: $failed"
if ($failed) { exit 1 }
