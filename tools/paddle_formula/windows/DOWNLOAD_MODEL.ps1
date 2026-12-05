param(
    [string]$RuntimeRoot = ""
)

$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

if ($PSVersionTable.PSVersion.Major -lt 6) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
}

$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
if ([string]::IsNullOrWhiteSpace($RuntimeRoot)) { $RuntimeRoot = $scriptRoot }
$RuntimeRoot = [System.IO.Path]::GetFullPath($RuntimeRoot)
$modelName = "PP-FormulaNet_plus-S"
$revision = "3d46f557e3a1752f4bf81202395af3b5ecfadfd2"
$expectedWeights = "e464f94412feaa98f8791eacc84684f887b3569e30e80c52b8112e9cf7d4069b"
$modelDir = Join-Path $RuntimeRoot "model\$modelName"
New-Item -ItemType Directory -Force -Path $modelDir | Out-Null

$files = @("config.json", "inference.json", "inference.pdiparams", "inference.yml")
$markerPath = Join-Path $modelDir ".NOTLIGHT_MODEL_INFO.json"

function Test-ExistingModelReady {
    foreach ($name in $files) {
        if (-not (Test-Path -LiteralPath (Join-Path $modelDir $name) -PathType Leaf)) { return $false }
    }
    if (-not (Test-Path -LiteralPath $markerPath -PathType Leaf)) { return $false }
    try {
        $info = Get-Content -LiteralPath $markerPath -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($info.schema -ne "notlight.paddle-formula-model") { return $false }
        if ($info.model -ne $modelName -or $info.revision -ne $revision) { return $false }
        if ($info.weights_sha256 -ne $expectedWeights) { return $false }
    }
    catch { return $false }
    $actual = (Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $modelDir "inference.pdiparams")).Hash.ToLowerInvariant()
    return $actual -eq $expectedWeights
}

function Invoke-VerifiedDownload {
    param(
        [Parameter(Mandatory = $true)][string]$Uri,
        [Parameter(Mandatory = $true)][string]$Destination,
        [int]$Attempts = 3
    )

    $part = $Destination + ".part"
    for ($attempt = 1; $attempt -le $Attempts; $attempt++) {
        try {
            if (Test-Path -LiteralPath $part) {
                Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue
            }
            Invoke-WebRequest -UseBasicParsing -Uri $Uri -OutFile $part
            if (-not (Test-Path -LiteralPath $part -PathType Leaf)) {
                throw "Download completed without producing a file: $Uri"
            }
            Move-Item -Force -LiteralPath $part -Destination $Destination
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

if (Test-ExistingModelReady) {
    Write-Host "Pinned model is already present and verified: $modelDir"
    exit 0
}

foreach ($name in $files) {
    $target = Join-Path $modelDir $name
    # Do not place an unbraced filename variable immediately before the query suffix:
    # '?' is a legal PowerShell variable-name character. The format operator keeps the boundary
    # explicit under Windows PowerShell 5.1 + StrictMode.
    $url = "https://huggingface.co/PaddlePaddle/{0}/resolve/{1}/{2}?download=true" -f $modelName, $revision, $name
    Write-Host "Downloading $name ..."
    Invoke-VerifiedDownload -Uri $url -Destination $target
}

$actual = (Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $modelDir "inference.pdiparams")).Hash.ToLowerInvariant()
if ($actual -ne $expectedWeights) {
    throw "Model weights SHA-256 mismatch. Expected $expectedWeights, got $actual"
}

$marker = [ordered]@{
    schema = "notlight.paddle-formula-model"
    version = 1
    model = $modelName
    revision = $revision
    weights_sha256 = $expectedWeights
    verified_at_utc = [DateTime]::UtcNow.ToString("o")
}
$marker | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $markerPath -Encoding UTF8
Write-Host "Model ready: $modelDir"
