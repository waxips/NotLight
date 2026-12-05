param(
    [string]$RuntimeRoot = "",
    [string]$ProjectRoot = ""
)

$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

if ([string]::IsNullOrWhiteSpace($RuntimeRoot)) { $RuntimeRoot = Split-Path -Parent $MyInvocation.MyCommand.Path }
$runtimeRoot = [System.IO.Path]::GetFullPath($RuntimeRoot)
if ([string]::IsNullOrWhiteSpace($ProjectRoot)) { $ProjectRoot = Join-Path $runtimeRoot "..\..\.." }
$projectRoot = [System.IO.Path]::GetFullPath($ProjectRoot)
$python = Join-Path $runtimeRoot "python\tools\python.exe"
$model = Join-Path $runtimeRoot "model\PP-FormulaNet_plus-S"
$sidecar = Join-Path $projectRoot "tools\paddle_formula\sidecar\notlight_formula_ocr_sidecar.py"
$runtimeProbe = Join-Path $projectRoot "tools\paddle_formula\sidecar\notlight_formula_runtime_probe.py"
$runtimeInfoPath = Join-Path $runtimeRoot ".NOTLIGHT_RUNTIME_INFO.json"
$readyMarker = Join-Path $runtimeRoot ".NOTLIGHT_RUNTIME_READY.json"
$runtimeLockPath = Join-Path $runtimeRoot "FORMULA_RUNTIME_LOCK.txt"
$cacheRoot = Join-Path $runtimeRoot "cache"
$tempRoot = Join-Path $cacheRoot "tmp"
$diagnosticLog = Join-Path $cacheRoot "runtime-check-last.log"
$nativeProcessHelpers = Join-Path $runtimeRoot "NATIVE_PROCESS.ps1"
if (-not (Test-Path -LiteralPath $nativeProcessHelpers -PathType Leaf)) { throw "Missing Formula OCR native process helpers: $nativeProcessHelpers" }
. $nativeProcessHelpers
New-Item -ItemType Directory -Force -Path $tempRoot | Out-Null
Set-Content -LiteralPath $diagnosticLog -Encoding UTF8 -Value @(
    "NotLight Formula OCR runtime check",
    ("UTC: " + [DateTime]::UtcNow.ToString("o")),
    ("Runtime: " + $runtimeRoot),
    ""
)
$env:PIP_CACHE_DIR = Join-Path $cacheRoot "pip"
$env:PYTHONPYCACHEPREFIX = Join-Path $cacheRoot "pycache"
$env:PADDLE_PDX_CACHE_HOME = Join-Path $cacheRoot "paddlex"
$env:TEMP = $tempRoot
$env:TMP = $tempRoot
$env:PYTHONUTF8 = "1"
$env:PYTHONNOUSERSITE = "1"
$env:HF_HUB_OFFLINE = "1"
$env:TRANSFORMERS_OFFLINE = "1"

function Write-NativeDiagnostic {
    param(
        [Parameter(Mandatory = $true)][string]$Title,
        [Parameter(Mandatory = $true)]$NativeResult
    )
    Add-Content -LiteralPath $diagnosticLog -Encoding UTF8 -Value @(
        ("===== " + $Title + " ====="),
        ("ExitCode: " + [string]$NativeResult.ExitCode),
        "--- stdout ---",
        [string]$NativeResult.Stdout,
        "--- stderr ---",
        [string]$NativeResult.Stderr,
        ""
    )
}

function Get-DiagnosticTail {
    param([int]$Lines = 30)
    if (-not (Test-Path -LiteralPath $diagnosticLog -PathType Leaf)) { return "" }
    return ((Get-Content -LiteralPath $diagnosticLog -Tail $Lines -Encoding UTF8 | Out-String).Trim())
}

function Get-LastJsonObject {
    param([Parameter(Mandatory = $true)]$NativeResult)
    for ($index = $NativeResult.Lines.Count - 1; $index -ge 0; $index--) {
        $text = ([string]$NativeResult.Lines[$index]).Trim()
        if (-not $text.StartsWith("{")) { continue }
        try { return ($text | ConvertFrom-Json) } catch { }
    }
    return $null
}

function Get-ReadyProtocolObject {
    param([Parameter(Mandatory = $true)]$NativeResult)
    foreach ($line in $NativeResult.Lines) {
        $text = ([string]$line).Trim()
        if ($text.StartsWith('{"type":"ready"')) {
            try { return ($text | ConvertFrom-Json) } catch { }
        }
    }
    return $null
}

if (-not (Test-Path -LiteralPath $python -PathType Leaf)) { throw "Missing application-local Python runtime: $python" }
if (-not (Test-Path -LiteralPath $model -PathType Container)) { throw "Missing model directory: $model" }
if (-not (Test-Path -LiteralPath $sidecar -PathType Leaf)) { throw "Missing NotLight OCR sidecar: $sidecar" }
if (-not (Test-Path -LiteralPath $runtimeProbe -PathType Leaf)) { throw "Missing Formula OCR runtime probe: $runtimeProbe" }
if (-not (Test-Path -LiteralPath $runtimeInfoPath -PathType Leaf)) {
    throw "Missing current Formula OCR runtime manifest. Run INSTALL_FORMULA_OCR.bat so the old runtime can be migrated safely."
}
if (-not (Test-Path -LiteralPath $runtimeLockPath -PathType Leaf)) {
    throw "Missing Formula OCR runtime lock file: $runtimeLockPath"
}
$runtimeLockSha256 = (Get-FileHash -Algorithm SHA256 -LiteralPath $runtimeLockPath).Hash.ToLowerInvariant()

$runtimeInfo = Get-Content -LiteralPath $runtimeInfoPath -Raw | ConvertFrom-Json
if ([string]$runtimeInfo.schema -ne "notlight.paddle-formula-runtime" -or [int]$runtimeInfo.version -ne 5) {
    throw "Formula OCR runtime manifest is obsolete. Run INSTALL_FORMULA_OCR.bat to rebuild only the private Python runtime."
}
if ([string]$runtimeInfo.backend -ne "paddlex-direct-formula-predictor") {
    throw "Unexpected Formula OCR runtime backend: $($runtimeInfo.backend)"
}

$expectedManifestFields = [ordered]@{
    python_version = "3.10.11"
    paddlepaddle = "3.0.0"
    paddlex = "3.0.3"
    numpy = "1.26.4"
    tokenizers = "0.21.2"
    pypdfium2 = "4.30.1"
    ftfy = "6.3.1"
}
foreach ($entry in $expectedManifestFields.GetEnumerator()) {
    $property = $runtimeInfo.PSObject.Properties[$entry.Key]
    if ($null -eq $property -or [string]$property.Value -ne [string]$entry.Value) {
        throw "Formula OCR runtime manifest field '$($entry.Key)' is stale or missing. Run INSTALL_FORMULA_OCR.bat to rebuild the private runtime."
    }
}
if ([string]$runtimeInfo.runtime_lock_sha256 -ne $runtimeLockSha256) {
    throw "Formula OCR dependency lock changed since this runtime was built. Run INSTALL_FORMULA_OCR.bat to rebuild only the private Python runtime."
}
if ([bool]$runtimeInfo.paddleocr_installed) {
    throw "Formula OCR runtime manifest reports obsolete PaddleOCR installation. Run INSTALL_FORMULA_OCR.bat."
}

$probeSelfTest = Invoke-NotLightNativeCaptured -Executable $python -Arguments @("-E", "-s", $runtimeProbe, "self-test")
Write-NativeDiagnostic -Title "Runtime probe self-test" -NativeResult $probeSelfTest
$probeSelfTestObject = Get-LastJsonObject -NativeResult $probeSelfTest
if ($probeSelfTest.ExitCode -ne 0 -or $null -eq $probeSelfTestObject -or -not [bool]$probeSelfTestObject.ok) {
    throw "Formula OCR runtime probe self-test failed.`n$($probeSelfTest.Text)"
}

$pythonInfoResult = Invoke-NotLightNativeCaptured -Executable $python -Arguments @("-E", "-s", $runtimeProbe, "python-info")
Write-NativeDiagnostic -Title "CPython probe" -NativeResult $pythonInfoResult
$pythonInfo = Get-LastJsonObject -NativeResult $pythonInfoResult
if ($pythonInfoResult.ExitCode -ne 0 -or $null -eq $pythonInfo) {
    throw "Local CPython did not start correctly.`n$($pythonInfoResult.Text)"
}
if ([string]$pythonInfo.version -ne "3.10.11") { throw "Expected CPython 3.10.11, got $($pythonInfo.version)" }
if ([int]$pythonInfo.bits -ne 64) { throw "Expected 64-bit CPython runtime." }
$resolvedExe = [System.IO.Path]::GetFullPath([string]$pythonInfo.executable)
if ($resolvedExe -ne [System.IO.Path]::GetFullPath($python)) { throw "Python escaped the application-local runtime: $resolvedExe" }

$packagesResult = Invoke-NotLightNativeCaptured -Executable $python -Arguments @(
    "-E", "-s", $runtimeProbe, "verify-packages",
    "--lock", $runtimeLockPath,
    "--expected-paddle", "3.0.0",
    "--expected-paddlex", "3.0.3"
)
Write-NativeDiagnostic -Title "Package contract probe" -NativeResult $packagesResult
$packages = Get-LastJsonObject -NativeResult $packagesResult
if ($packagesResult.ExitCode -ne 0 -or $null -eq $packages -or -not [bool]$packages.ok) {
    throw "Formula OCR package contract is broken.`n$($packagesResult.Text)"
}

$pipCheck = Invoke-NotLightNativeCaptured -Executable $python -Arguments @("-E", "-s", "-m", "pip", "check")
Write-NativeDiagnostic -Title "pip check" -NativeResult $pipCheck
if ($pipCheck.ExitCode -ne 0) {
    throw "pip check reported a broken Formula OCR dependency graph.`n$($pipCheck.Text)"
}

$weightsPath = Join-Path $model "inference.pdiparams"
if (-not (Test-Path -LiteralPath $weightsPath -PathType Leaf)) { throw "Formula model weights are missing." }
$weights = (Get-FileHash -Algorithm SHA256 -LiteralPath $weightsPath).Hash.ToLowerInvariant()
$expectedWeights = "e464f94412feaa98f8791eacc84684f887b3569e30e80c52b8112e9cf7d4069b"
if ($weights -ne $expectedWeights) { throw "Formula weights hash mismatch." }

$protocol = Invoke-NotLightNativeCaptured -Executable $python -Arguments @("-E", "-s", $sidecar, "--protocol-self-test")
Write-NativeDiagnostic -Title "Sidecar protocol self-test" -NativeResult $protocol
$protocolReady = Get-ReadyProtocolObject -NativeResult $protocol
if ($protocol.ExitCode -ne 0 -or $null -eq $protocolReady) {
    throw "NotLight OCR sidecar protocol self-test failed.`n$($protocol.Text)"
}

# Clear PaddleX's auxiliary cache before the startup test. This deliberately removes
# any fonts downloaded by a failed v40/v40.1 run, proving v40.4 succeeds from the
# explicit local font/model contract rather than from accidental cached assets.
$paddlexAuxCache = Join-Path $cacheRoot "paddlex"
if (Test-Path -LiteralPath $paddlexAuxCache) {
    Remove-Item -LiteralPath $paddlexAuxCache -Recurse -Force
}
New-Item -ItemType Directory -Force -Path $paddlexAuxCache | Out-Null

Write-Host "Loading PP-FormulaNet_plus-S and running one real offline inference smoke-test..."
$startup = Invoke-NotLightNativeCaptured -Executable $python -Arguments @(
    "-E", "-s", $sidecar,
    "--startup-self-test",
    "--model-dir", $model,
    "--model-name", "PP-FormulaNet_plus-S",
    "--expected-paddle", "3.0.0",
    "--expected-paddlex", "3.0.3",
    "--weights-sha256", $expectedWeights,
    "--protocol-version", "2"
)
Write-NativeDiagnostic -Title "Real offline model startup + inference" -NativeResult $startup

# A first-run verifier must never silently fetch fonts/models or other assets. v40.4
# preloads a Windows system font and the sidecar blocks outbound sockets before PaddleX
# is imported. Keep textual checks as a second regression guard for third-party changes.
$unexpectedNetworkPattern = '(?i)(Connecting\s+to\s+https?://|Downloading\s+[^\r\n]*\.ttf|bcebos\.com|huggingface\.co|modelscope\.cn)'
if ($startup.Text -match $unexpectedNetworkPattern) {
    throw "Formula OCR startup attempted an unexpected network download. This violates NotLight local-first runtime policy.`nDiagnostic log: $diagnosticLog`n$(Get-DiagnosticTail)"
}

$startupReady = Get-ReadyProtocolObject -NativeResult $startup
if ($startup.ExitCode -ne 0 -or $null -eq $startupReady) {
    throw "Paddle Formula model startup/inference self-test failed.`nDiagnostic log: $diagnosticLog`n$(Get-DiagnosticTail)"
}
if ([string]$startupReady.backend -ne "paddlex-direct-formula-predictor") {
    throw "Unexpected startup backend: $($startupReady.backend)"
}
if ([string]$startupReady.network -ne "blocked") { throw "Formula OCR sidecar did not report offline network enforcement." }
if ([string]::IsNullOrWhiteSpace([string]$startupReady.smoke_formula)) {
    throw "Paddle predictor loaded but returned no formula during the real inference smoke-test."
}

$marker = [ordered]@{
    schema = "notlight.paddle-formula-runtime-ready"
    version = 5
    checked_utc = [DateTime]::UtcNow.ToString("o")
    backend = "paddlex-direct-formula-predictor"
    python = "3.10.11"
    paddlepaddle = "3.0.0"
    paddlex = "3.0.3"
    numpy = "1.26.4"
    tokenizers = "0.21.2"
    pypdfium2 = "4.30.1"
    ftfy = "6.3.1"
    runtime_lock_sha256 = $runtimeLockSha256
    model = "PP-FormulaNet_plus-S"
    weights_sha256 = $expectedWeights
    network = "blocked"
    smoke_formula = [string]$startupReady.smoke_formula
    smoke_elapsed_msec = [int]$startupReady.smoke_elapsed_msec
}
$marker | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $readyMarker -Encoding UTF8

Write-Host "SUCCESS: Paddle Formula OCR runtime is ready and completed an offline inference."
Write-Host "Python : $python"
Write-Host "Model  : $model"
Write-Host "Smoke  : $($startupReady.smoke_formula)"
Write-Host "All mutable caches stay under: $cacheRoot"
Write-Host "Diagnostic log: $diagnosticLog"
