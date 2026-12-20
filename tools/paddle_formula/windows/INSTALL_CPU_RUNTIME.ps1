param(
    [switch]$SkipModelDownload,
    [switch]$ForceRuntime
)

$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

if ($PSVersionTable.PSVersion.Major -lt 6) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
}

$runtimeRoot = [System.IO.Path]::GetFullPath((Split-Path -Parent $MyInvocation.MyCommand.Path))
$projectRoot = [System.IO.Path]::GetFullPath((Join-Path $runtimeRoot "..\..\.."))
$runtimeProbe = Join-Path $projectRoot "tools\paddle_formula\sidecar\notlight_formula_runtime_probe.py"
$pythonRoot = Join-Path $runtimeRoot "python"
$pythonExe = Join-Path $pythonRoot "tools\python.exe"
$modelRoot = Join-Path $runtimeRoot "model\PP-FormulaNet_plus-S"
$cacheRoot = Join-Path $runtimeRoot "cache"
$downloadRoot = Join-Path $cacheRoot "downloads"
$tempRoot = Join-Path $cacheRoot "tmp"
$pycacheRoot = Join-Path $cacheRoot "pycache"
$paddlexCacheRoot = Join-Path $cacheRoot "paddlex"
$pipCacheRoot = Join-Path $cacheRoot "pip"
$runtimeInfoPath = Join-Path $runtimeRoot ".NOTLIGHT_RUNTIME_INFO.json"
$readyMarkerPath = Join-Path $runtimeRoot ".NOTLIGHT_RUNTIME_READY.json"
$freezePath = Join-Path $runtimeRoot "installed-packages.txt"
$runtimeLockPath = Join-Path $runtimeRoot "FORMULA_RUNTIME_LOCK.txt"
$runtimeLockSha256 = if (Test-Path -LiteralPath $runtimeLockPath -PathType Leaf) { (Get-FileHash -Algorithm SHA256 -LiteralPath $runtimeLockPath).Hash.ToLowerInvariant() } else { "" }
$nativeProcessHelpers = Join-Path $runtimeRoot "NATIVE_PROCESS.ps1"
if (-not (Test-Path -LiteralPath $nativeProcessHelpers -PathType Leaf)) { throw "Missing Formula OCR native process helpers: $nativeProcessHelpers" }
. $nativeProcessHelpers

$runtimeSchema = "notlight.paddle-formula-runtime"
$runtimeVersion = 5
$runtimeBackend = "paddlex-direct-formula-predictor"

foreach ($directory in @($cacheRoot, $downloadRoot, $tempRoot, $pycacheRoot, $paddlexCacheRoot, $pipCacheRoot)) {
    New-Item -ItemType Directory -Force -Path $directory | Out-Null
}

# Keep every writable Python/Paddle path beside NotLight. A project extracted on D:
# must not silently fill the user's small C: drive with model/temp/package caches.
$env:PIP_CACHE_DIR = $pipCacheRoot
$env:PYTHONPYCACHEPREFIX = $pycacheRoot
$env:PADDLE_PDX_CACHE_HOME = $paddlexCacheRoot
$env:TEMP = $tempRoot
$env:TMP = $tempRoot
$env:PYTHONUTF8 = "1"
$env:PYTHONNOUSERSITE = "1"
$env:PIP_DISABLE_PIP_VERSION_CHECK = "1"
$env:PIP_CONFIG_FILE = "NUL"
$env:PIP_INDEX_URL = "https://pypi.org/simple"
Remove-Item Env:PYTHONHOME -ErrorAction SilentlyContinue
Remove-Item Env:PYTHONPATH -ErrorAction SilentlyContinue

$pythonVersion = "3.10.11"
$pythonNugetUrl = "https://api.nuget.org/v3-flatcontainer/python/$pythonVersion/python.$pythonVersion.nupkg"
$pythonNugetSha256 = "7c6f99b160a36a7e09492dfcff2b0a3a60bb5229ca44cdcc3ecb32871a6144d0"
$pipVersion = "25.3"
$pipWheelUrl = "https://files.pythonhosted.org/packages/44/3c/d717024885424591d5376220b5e836c2d5293ce2011523c9de23ff7bf068/pip-25.3-py3-none-any.whl"
$pipWheelSha256 = "9655943313a94722b7774661c21049070f6bbb0a1516bf02f7c8d5d9201514cd"
$paddleVersion = "3.0.0"
$paddlexVersion = "3.0.3"
$numpyVersion = "1.26.4"
$tokenizersVersion = "0.21.2"
$pypdfium2Version = "4.30.1"
$ftfyVersion = "6.3.1"

function Get-VerifiedFile {
    param(
        [Parameter(Mandatory = $true)][string]$Url,
        [Parameter(Mandatory = $true)][string]$ExpectedSha256,
        [Parameter(Mandatory = $true)][string]$Destination,
        [int]$Attempts = 3
    )
    $part = $Destination + ".part"
    for ($attempt = 1; $attempt -le $Attempts; $attempt++) {
        try {
            if (Test-Path -LiteralPath $part) { Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue }
            Write-Host "Downloading: $Url"
            Invoke-WebRequest -UseBasicParsing -Uri $Url -OutFile $part
            if (-not (Test-Path -LiteralPath $part -PathType Leaf)) {
                throw "Download completed without producing a file: $Url"
            }
            $actual = (Get-FileHash -Algorithm SHA256 -LiteralPath $part).Hash.ToLowerInvariant()
            if ($actual -ne $ExpectedSha256.ToLowerInvariant()) {
                throw "SHA-256 mismatch.`nExpected: $ExpectedSha256`nActual:   $actual"
            }
            Move-Item -Force -LiteralPath $part -Destination $Destination
            Write-Host "SHA-256 OK: $actual"
            return
        }
        catch {
            Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue
            if ($attempt -ge $Attempts) { throw }
            $delaySeconds = [Math]::Min(8, [Math]::Pow(2, $attempt))
            Write-Warning "Download attempt $attempt/$Attempts failed. Retrying in $delaySeconds seconds..."
            Start-Sleep -Seconds $delaySeconds
        }
    }
}

function Expand-ZipFile {
    param(
        [Parameter(Mandatory = $true)][string]$Archive,
        [Parameter(Mandatory = $true)][string]$Destination
    )
    $zipCopy = Join-Path $tempRoot (([System.IO.Path]::GetFileNameWithoutExtension($Archive)) + ".zip")
    if (Test-Path -LiteralPath $zipCopy) { Remove-Item -LiteralPath $zipCopy -Force }
    Copy-Item -LiteralPath $Archive -Destination $zipCopy -Force
    if (Test-Path -LiteralPath $Destination) { Remove-Item -LiteralPath $Destination -Recurse -Force }
    New-Item -ItemType Directory -Force -Path $Destination | Out-Null
    Expand-Archive -LiteralPath $zipCopy -DestinationPath $Destination -Force
    Remove-Item -LiteralPath $zipCopy -Force -ErrorAction SilentlyContinue
}

function Get-LastJsonObject {
    param([Parameter(Mandatory = $true)]$NativeResult)
    for ($index = $NativeResult.Lines.Count - 1; $index -ge 0; $index--) {
        $line = ([string]$NativeResult.Lines[$index]).Trim()
        if (-not $line.StartsWith("{")) { continue }
        try { return ($line | ConvertFrom-Json) } catch { }
    }
    return $null
}

function Assert-LocalPython {
    if (-not (Test-Path -LiteralPath $pythonExe -PathType Leaf)) {
        throw "Local CPython runtime is missing after extraction: $pythonExe"
    }
    if (-not (Test-Path -LiteralPath $runtimeProbe -PathType Leaf)) {
        throw "Formula OCR runtime probe is missing: $runtimeProbe"
    }
    $probeResult = Invoke-NotLightNativeCaptured -Executable $pythonExe -Arguments @("-E", "-s", $runtimeProbe, "python-info")
    $info = Get-LastJsonObject -NativeResult $probeResult
    if ($probeResult.ExitCode -ne 0 -or $null -eq $info) {
        throw "Local CPython runtime probe failed.`n$($probeResult.Stdout)`n$($probeResult.Stderr)"
    }
    if ([string]$info.version -ne $pythonVersion) {
        throw "Expected local CPython $pythonVersion, got: $($info.version)"
    }
    if ([int]$info.bits -ne 64) {
        throw "NotLight Formula OCR requires 64-bit CPython."
    }
    if ([System.IO.Path]::GetFullPath([string]$info.executable) -ne [System.IO.Path]::GetFullPath($pythonExe)) {
        throw "Python escaped the application-local runtime: $($info.executable)"
    }

    # Exercise the exact Windows argument marshalling path before any package install.
    # This catches spaces, embedded quotes and trailing backslashes under Windows
    # PowerShell 5.1 instead of discovering a quoting bug after a large Paddle install.
    $sentinels = @("plain", "value with spaces", 'quote"inside', "trailing slash\")
    $roundtripArguments = @("-E", "-s", $runtimeProbe, "argv-roundtrip")
    foreach ($sentinel in $sentinels) {
        $roundtripArguments += @("--value", $sentinel)
    }
    $roundtripResult = Invoke-NotLightNativeCaptured -Executable $pythonExe -Arguments $roundtripArguments
    $roundtrip = Get-LastJsonObject -NativeResult $roundtripResult
    if ($roundtripResult.ExitCode -ne 0 -or $null -eq $roundtrip -or -not [bool]$roundtrip.ok) {
        throw "Native process argument round-trip failed.`n$($roundtripResult.Stdout)`n$($roundtripResult.Stderr)"
    }
    $received = @($roundtrip.values)
    if ($received.Count -ne $sentinels.Count) {
        throw "Native process argument round-trip returned the wrong number of values."
    }
    for ($index = 0; $index -lt $sentinels.Count; $index++) {
        if ([string]$received[$index] -ne [string]$sentinels[$index]) {
            throw "Native process argument marshalling changed value #$index. Expected '$($sentinels[$index])', got '$($received[$index])'."
        }
    }
}

function Ensure-LocalPip {
    $pipProbe = Invoke-NotLightNativeCaptured -Executable $pythonExe -Arguments @("-E", "-s", "-m", "pip", "--version")
    if ($pipProbe.ExitCode -eq 0) { return }

    Write-Host "Bootstrapping pinned pip $pipVersion into the local runtime..."
    $wheel = Join-Path $downloadRoot "pip-$pipVersion-py3-none-any.whl"
    if (-not (Test-Path -LiteralPath $wheel -PathType Leaf) -or
        (Get-FileHash -Algorithm SHA256 -LiteralPath $wheel).Hash.ToLowerInvariant() -ne $pipWheelSha256) {
        Get-VerifiedFile -Url $pipWheelUrl -ExpectedSha256 $pipWheelSha256 -Destination $wheel
    }
    $sitePackages = Join-Path $pythonRoot "tools\Lib\site-packages"
    New-Item -ItemType Directory -Force -Path $sitePackages | Out-Null
    $pipExtract = Join-Path $tempRoot "pip-wheel"
    Expand-ZipFile -Archive $wheel -Destination $pipExtract
    Copy-Item -Path (Join-Path $pipExtract "*") -Destination $sitePackages -Recurse -Force
    Remove-Item -LiteralPath $pipExtract -Recurse -Force -ErrorAction SilentlyContinue

    $pipBootstrapExit = Invoke-NotLightNativePassthrough -Executable $pythonExe -Arguments @("-E", "-s", "-m", "pip", "--version")
    if ($pipBootstrapExit -ne 0) { throw "Could not bootstrap pip inside the local CPython runtime." }
}

function Test-RuntimeManifestCurrent {
    if (-not (Test-Path -LiteralPath $runtimeInfoPath -PathType Leaf)) { return $false }
    try {
        $info = Get-Content -LiteralPath $runtimeInfoPath -Raw | ConvertFrom-Json
        if ([string]$info.schema -ne $runtimeSchema) { return $false }
        if ([int]$info.version -ne $runtimeVersion) { return $false }
        if ([string]$info.backend -ne $runtimeBackend) { return $false }
        if ([string]$info.python_version -ne $pythonVersion) { return $false }
        if ([string]$info.paddlepaddle -ne $paddleVersion) { return $false }
        if ([string]$info.paddlex -ne $paddlexVersion) { return $false }
        if ([string]$info.numpy -ne $numpyVersion) { return $false }
        if ([string]$info.tokenizers -ne $tokenizersVersion) { return $false }
        if ([string]$info.pypdfium2 -ne $pypdfium2Version) { return $false }
        if ([string]$info.ftfy -ne $ftfyVersion) { return $false }
        if ([string]$info.runtime_lock_sha256 -ne $runtimeLockSha256 -or [string]::IsNullOrWhiteSpace($runtimeLockSha256)) { return $false }
        if ([bool]$info.paddleocr_installed) { return $false }
        return $true
    }
    catch {
        return $false
    }
}

function Remove-PrivatePythonRuntime {
    if (Test-Path -LiteralPath $pythonRoot) {
        Write-Host "Removing only the old private Formula OCR Python runtime..."
        Remove-Item -LiteralPath $pythonRoot -Recurse -Force
    }
    Remove-Item -LiteralPath $readyMarkerPath -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $runtimeInfoPath -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $freezePath -Force -ErrorAction SilentlyContinue
}

$manifestCurrent = Test-RuntimeManifestCurrent
if (-not $ForceRuntime -and -not $SkipModelDownload -and $manifestCurrent -and (Test-Path -LiteralPath $readyMarkerPath -PathType Leaf)) {
    try {
        & (Join-Path $runtimeRoot "CHECK_RUNTIME.ps1") -RuntimeRoot $runtimeRoot
        Write-Host "Existing Formula OCR runtime verified; no download is needed."
        return
    } catch { Write-Warning "Existing Formula OCR requires repair: $_" }
}
if ($ForceRuntime) {
    Write-Host "Forced private runtime rebuild requested."
    Remove-PrivatePythonRuntime
}
elseif ((Test-Path -LiteralPath $pythonExe -PathType Leaf) -and -not $manifestCurrent) {
    Write-Host "Migrating Formula OCR runtime to the v40.4 dependency contract (runtime schema $runtimeVersion)."
    Write-Host "The already-downloaded PP-FormulaNet model and download cache are preserved."
    Remove-PrivatePythonRuntime
}
elseif (-not (Test-Path -LiteralPath $pythonExe -PathType Leaf) -and (Test-Path -LiteralPath $runtimeInfoPath)) {
    Remove-Item -LiteralPath $runtimeInfoPath -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $readyMarkerPath -Force -ErrorAction SilentlyContinue
}

if (-not (Test-Path -LiteralPath $pythonExe -PathType Leaf)) {
    Write-Host "Installing application-local CPython $pythonVersion x64..."
    $pythonPackage = Join-Path $downloadRoot "python.$pythonVersion.nupkg"
    if (-not (Test-Path -LiteralPath $pythonPackage -PathType Leaf) -or
        (Get-FileHash -Algorithm SHA256 -LiteralPath $pythonPackage).Hash.ToLowerInvariant() -ne $pythonNugetSha256) {
        Get-VerifiedFile -Url $pythonNugetUrl -ExpectedSha256 $pythonNugetSha256 -Destination $pythonPackage
    }
    Expand-ZipFile -Archive $pythonPackage -Destination $pythonRoot
}

Assert-LocalPython
Ensure-LocalPip

Write-Host "Pinning NumPy $numpyVersion before PaddlePaddle (Paddle 3.0.0 is not treated as NumPy-2-safe in this runtime)..."
$numpyInstallExit = Invoke-NotLightNativePassthrough -Executable $pythonExe -Arguments @("-E", "-s", "-m", "pip", "install", "--no-input", "--no-warn-script-location", "--only-binary=:all:", "numpy==$numpyVersion")
if ($numpyInstallExit -ne 0) { throw "Failed to install numpy==$numpyVersion." }

Write-Host "Installing PaddlePaddle $paddleVersion CPU into the application-local runtime..."
$paddleInstallExit = Invoke-NotLightNativePassthrough -Executable $pythonExe -Arguments @("-E", "-s", "-m", "pip", "install", "--no-input", "--no-warn-script-location", "--only-binary=:all:", "paddlepaddle==$paddleVersion", "--index-url", "https://www.paddlepaddle.org.cn/packages/stable/cpu/")
if ($paddleInstallExit -ne 0) { throw "Failed to install paddlepaddle==$paddleVersion." }

if (-not (Test-Path -LiteralPath $runtimeLockPath -PathType Leaf)) {
    throw "Formula OCR runtime lock file is missing: $runtimeLockPath"
}
Write-Host "Installing the locked PaddleX $paddlexVersion Formula OCR dependency set (no PaddleOCR/IE/multimodal)..."
$runtimeInstallExit = Invoke-NotLightNativePassthrough -Executable $pythonExe -Arguments @("-E", "-s", "-m", "pip", "install", "--no-input", "--no-warn-script-location", "--only-binary=:all:", "-r", $runtimeLockPath)
if ($runtimeInstallExit -ne 0) { throw "Failed to install the locked PaddleX Formula OCR dependency set." }

# This is a private purpose-built runtime. Inspect it through a real Python file,
# never through inline Python source: Windows PowerShell 5.1 can alter embedded quotes in
# native command arguments and turn quoted package names into Python identifiers.
$inspectResult = Invoke-NotLightNativeCaptured -Executable $pythonExe -Arguments @(
    "-E", "-s", $runtimeProbe, "inspect-packages",
    "--lock", $runtimeLockPath,
    "--expected-paddle", $paddleVersion,
    "--expected-paddlex", $paddlexVersion
)
$inspection = Get-LastJsonObject -NativeResult $inspectResult
if ($inspectResult.ExitCode -ne 0 -or $null -eq $inspection) {
    throw "Could not inspect the private Formula OCR dependency graph.`n$($inspectResult.Stdout)`n$($inspectResult.Stderr)"
}
foreach ($forbiddenPackage in @($inspection.forbidden_installed)) {
    $packageName = ([string]$forbiddenPackage).Trim()
    if ([string]::IsNullOrWhiteSpace($packageName)) { continue }
    Write-Host "Removing obsolete/unrelated package: $packageName"
    $uninstallExit = Invoke-NotLightNativePassthrough -Executable $pythonExe -Arguments @("-E", "-s", "-m", "pip", "uninstall", "-y", $packageName)
    if ($uninstallExit -ne 0) {
        throw "Could not remove forbidden package from the private Formula OCR runtime: $packageName"
    }
}

Write-Host "Checking Python package dependency consistency..."
$pipCheckResult = Invoke-NotLightNativeCaptured -Executable $pythonExe -Arguments @("-E", "-s", "-m", "pip", "check")
if ($pipCheckResult.ExitCode -ne 0) {
    throw "pip check reported a broken Formula OCR dependency graph. The runtime will not be marked ready.`n$($pipCheckResult.Text)"
}
if (-not [string]::IsNullOrWhiteSpace($pipCheckResult.Stdout)) { Write-Host $pipCheckResult.Stdout }

$contractResult = Invoke-NotLightNativeCaptured -Executable $pythonExe -Arguments @(
    "-E", "-s", $runtimeProbe, "verify-packages",
    "--lock", $runtimeLockPath,
    "--expected-paddle", $paddleVersion,
    "--expected-paddlex", $paddlexVersion
)
$contract = Get-LastJsonObject -NativeResult $contractResult
if ($contractResult.ExitCode -ne 0 -or $null -eq $contract -or -not [bool]$contract.ok) {
    throw "Formula OCR package contract verification failed.`n$($contractResult.Stdout)`n$($contractResult.Stderr)"
}

if (-not $SkipModelDownload) {
    & (Join-Path $runtimeRoot "DOWNLOAD_MODEL.ps1") -RuntimeRoot $runtimeRoot
}
elseif (-not (Test-Path -LiteralPath $modelRoot -PathType Container)) {
    throw "-SkipModelDownload was used, but the local model directory is missing: $modelRoot"
}

$freezeResult = Invoke-NotLightNativeCaptured -Executable $pythonExe -Arguments @("-E", "-s", "-m", "pip", "freeze")
if ($freezeResult.ExitCode -ne 0) { throw "Could not capture the installed Formula OCR package manifest.`n$($freezeResult.Text)" }
Set-Content -LiteralPath $freezePath -Encoding UTF8 -Value $freezeResult.Stdout

$runtimeInfo = [ordered]@{
    schema = $runtimeSchema
    version = $runtimeVersion
    backend = $runtimeBackend
    python_distribution = "CPython NuGet"
    python_version = $pythonVersion
    python_nuget_sha256 = $pythonNugetSha256
    paddlepaddle = $paddleVersion
    paddlex = $paddlexVersion
    numpy = $numpyVersion
    tokenizers = $tokenizersVersion
    pypdfium2 = $pypdfium2Version
    ftfy = $ftfyVersion
    runtime_lock_sha256 = $runtimeLockSha256
    paddleocr_installed = $false
    model = "PP-FormulaNet_plus-S"
    model_revision = "3d46f557e3a1752f4bf81202395af3b5ecfadfd2"
    model_weights_sha256 = "e464f94412feaa98f8791eacc84684f887b3569e30e80c52b8112e9cf7d4069b"
    runtime_root = $runtimeRoot
    created_utc = [DateTime]::UtcNow.ToString("o")
}
$runtimeInfo | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $runtimeInfoPath -Encoding UTF8

Write-Host "Runtime installed locally inside: $runtimeRoot"
Write-Host "No system Python installation or PATH modification was used."
Write-Host "Running the full offline Paddle model startup + inference check..."
& (Join-Path $runtimeRoot "CHECK_RUNTIME.ps1") -RuntimeRoot $runtimeRoot

Write-Host "Formula OCR application-local runtime installation is complete."
