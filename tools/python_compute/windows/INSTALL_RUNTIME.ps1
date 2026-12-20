param([switch]$Force)



$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

if ($PSVersionTable.PSVersion.Major -lt 6) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
}

$WindowsRoot = $PSScriptRoot
$ComputeRoot = (Resolve-Path (Join-Path $WindowsRoot "..")).Path
$Sidecar = Join-Path $ComputeRoot "sidecar\notlight_math_compute_sidecar.py"
$LockPath = Join-Path $WindowsRoot "COMPUTE_RUNTIME_LOCK.json"
$PythonDir = Join-Path $WindowsRoot "python"
$ReadyMarker = Join-Path $WindowsRoot ".NOTLIGHT_COMPUTE_RUNTIME_READY.json"
$CheckerPath = Join-Path $WindowsRoot "CHECK_RUNTIME.ps1"
$TransactionId = [Guid]::NewGuid().ToString("N")
# Leave space for deep SymPy wheel paths on Windows PowerShell 5.1.
$Temp = Join-Path $WindowsRoot (".setup-temp-" + $TransactionId.Substring(0, 16))
$StagePythonDir = Join-Path $Temp "python"
$BackupPythonDir = Join-Path $WindowsRoot (".python-backup-" + $TransactionId)
$BackupMarker = Join-Path $Temp "ready-marker.backup.json"
$AllowedDownloadHosts = @("www.python.org", "files.pythonhosted.org")
$OldProgressPreference = $ProgressPreference
$ProgressPreference = "SilentlyContinue"

function Read-RuntimeLock([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Python Compute runtime lock is missing: $Path"
    }
    $Parsed = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json
    if ([string]$Parsed.schema -ne "notlight.python-compute-runtime-lock" -or [int]$Parsed.version -ne 1) {
        throw "Python Compute runtime lock has an unsupported schema/version."
    }
    if ($null -eq $Parsed.python -or $null -eq $Parsed.packages) {
        throw "Python Compute runtime lock is incomplete."
    }
    return $Parsed
}

function Get-LockedPackage($Lock, [string]$Name) {
    $Matches = @($Lock.packages | Where-Object { [string]$_.name -eq $Name })
    if ($Matches.Count -ne 1) {
        throw "Python Compute runtime lock must contain exactly one '$Name' package."
    }
    return $Matches[0]
}

function Assert-DownloadUrl([string]$Url) {
    try {
        $Uri = [Uri]$Url
    }
    catch {
        throw "Invalid download URL in Python Compute runtime lock: $Url"
    }
    if ($Uri.Scheme -ne "https") {
        throw "Python Compute downloads must use HTTPS: $Url"
    }
    $HostName = $Uri.DnsSafeHost.ToLowerInvariant()
    if ($HostName -notin $AllowedDownloadHosts) {
        throw "Python Compute download host is not allowed: $HostName"
    }
}

function Get-VerifiedFile(
    [string]$Url,
    [string]$ExpectedSha256,
    [string]$Destination,
    [long]$ExpectedSize = 0
) {
    Assert-DownloadUrl $Url
    if ($ExpectedSha256 -notmatch '^[0-9a-fA-F]{64}$') {
        throw "Invalid SHA-256 value in Python Compute runtime lock for $Url"
    }

    $PartPath = $Destination + ".part"
    Remove-Item -LiteralPath $PartPath -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $Destination -Force -ErrorAction SilentlyContinue

    $LastError = $null
    for ($Attempt = 1; $Attempt -le 3; $Attempt++) {
        try {
            Write-Host "Downloading ($Attempt/3): $Url"
            $Request = @{
                Uri = $Url
                OutFile = $PartPath
                TimeoutSec = 300
                UserAgent = "NotLight-PythonComputeInstaller/1"
            }
            if ($PSVersionTable.PSVersion.Major -lt 6) {
                $Request["UseBasicParsing"] = $true
            }
            Invoke-WebRequest @Request

            if (-not (Test-Path -LiteralPath $PartPath -PathType Leaf)) {
                throw "Download completed without creating a file."
            }
            $ActualSize = (Get-Item -LiteralPath $PartPath).Length
            if ($ActualSize -le 0) {
                throw "Downloaded file is empty."
            }
            if ($ExpectedSize -gt 0 -and $ActualSize -ne $ExpectedSize) {
                throw "Size mismatch. Expected: $ExpectedSize bytes; Actual: $ActualSize bytes."
            }

            $Actual = (Get-FileHash -Algorithm SHA256 -LiteralPath $PartPath).Hash.ToLowerInvariant()
            if ($Actual -ne $ExpectedSha256.ToLowerInvariant()) {
                throw "SHA-256 mismatch. Expected: $ExpectedSha256; Actual: $Actual"
            }

            Move-Item -LiteralPath $PartPath -Destination $Destination -Force
            Write-Host "Verified: $([IO.Path]::GetFileName($Destination)) ($ActualSize bytes, SHA-256 $Actual)"
            return
        }
        catch {
            $LastError = $_
            Remove-Item -LiteralPath $PartPath -Force -ErrorAction SilentlyContinue
            if ($Attempt -lt 3) {
                Write-Warning "Download/verification attempt $Attempt failed: $($_.Exception.Message)"
                Start-Sleep -Seconds (2 * $Attempt)
            }
        }
    }
    throw "Failed to download and verify $Url after 3 attempts.`n$($LastError.Exception.Message)"
}

function Expand-Wheel([string]$WheelPath, [string]$Destination) {
    $ZipPath = [IO.Path]::ChangeExtension($WheelPath, ".zip")
    Copy-Item -LiteralPath $WheelPath -Destination $ZipPath -Force
    try {
        Expand-Archive -LiteralPath $ZipPath -DestinationPath $Destination -Force
    }
    finally {
        Remove-Item -LiteralPath $ZipPath -Force -ErrorAction SilentlyContinue
    }
}

try {
    if (-not (Test-Path -LiteralPath $Sidecar -PathType Leaf)) {
        throw "NotLight Math Compute sidecar is missing: $Sidecar"
    }
    if (-not (Test-Path -LiteralPath $CheckerPath -PathType Leaf)) {
        throw "Python Compute runtime checker is missing: $CheckerPath"
    }

    if (-not $Force -and (Test-Path -LiteralPath $PythonDir -PathType Container) -and (Test-Path -LiteralPath $ReadyMarker -PathType Leaf)) {
        try {
            & $CheckerPath
            Write-Host "Existing Python Compute Runtime already matches the pinned lock; no download is needed."
            return
        }
        catch {
            Write-Host "Existing Python Compute Runtime needs repair: $($_.Exception.Message)"
        }
    }

    $Lock = Read-RuntimeLock $LockPath
    $PythonSpec = $Lock.python
    $SymPySpec = Get-LockedPackage $Lock "sympy"
    $MpmathSpec = Get-LockedPackage $Lock "mpmath"

    $PythonVersion = [string]$PythonSpec.version
    $SymPyVersion = [string]$SymPySpec.version
    $MpmathVersion = [string]$MpmathSpec.version
    $ProtocolVersion = [int]$Lock.protocol_version
    $MathContractVersion = [int]$Lock.math_contract_version

    if (
        $PythonVersion -ne "3.13.15" -or
        $SymPyVersion -ne "1.14.0" -or
        $MpmathVersion -ne "1.3.0" -or
        $ProtocolVersion -ne 1 -or
        $MathContractVersion -ne 1
    ) {
        throw "Python Compute runtime lock does not match the runtime contract expected by this NotLight build."
    }

    New-Item -ItemType Directory -Force -Path $Temp | Out-Null

    # Download and verify every immutable artifact before touching an existing
    # verified runtime. The CPython URL is the exact artifact linked by the
    # official Python 3.13.15 release page: *-embed-amd64.zip.
    $PythonZip = Join-Path $Temp ([string]$PythonSpec.filename)
    $SymPyWheel = Join-Path $Temp ([string]$SymPySpec.filename)
    $MpmathWheel = Join-Path $Temp ([string]$MpmathSpec.filename)
    Get-VerifiedFile ([string]$PythonSpec.url) ([string]$PythonSpec.sha256) $PythonZip ([long]$PythonSpec.size_bytes)
    Get-VerifiedFile ([string]$SymPySpec.url) ([string]$SymPySpec.sha256) $SymPyWheel
    Get-VerifiedFile ([string]$MpmathSpec.url) ([string]$MpmathSpec.sha256) $MpmathWheel

    # Build a complete candidate runtime in staging. The live private runtime
    # is not replaced until the candidate passes the real NotLight sidecar test.
    New-Item -ItemType Directory -Force -Path $StagePythonDir | Out-Null
    Expand-Archive -LiteralPath $PythonZip -DestinationPath $StagePythonDir -Force

    $SitePackages = Join-Path $StagePythonDir "Lib\site-packages"
    New-Item -ItemType Directory -Force -Path $SitePackages | Out-Null
    Expand-Wheel $SymPyWheel $SitePackages
    Expand-Wheel $MpmathWheel $SitePackages

    # Embeddable CPython intentionally starts isolated. Keep `import site`
    # disabled and add only NotLight's private site-packages directory.
    $Pth = Join-Path $StagePythonDir ([string]$PythonSpec.pth_file)
    if (-not (Test-Path -LiteralPath $Pth -PathType Leaf)) {
        throw "CPython embeddable package is missing $([string]$PythonSpec.pth_file)."
    }
    $Lines = [Collections.Generic.List[string]]::new()
    Get-Content -LiteralPath $Pth | ForEach-Object {
        $Trimmed = $_.Trim()
        if ($Trimmed -ne "Lib/site-packages" -and $Trimmed -ne "Lib\site-packages") {
            $Lines.Add($_)
        }
    }
    $Lines.Add("Lib/site-packages")
    Set-Content -LiteralPath $Pth -Value $Lines -Encoding ASCII

    $StagePythonExe = Join-Path $StagePythonDir "python.exe"
    if (-not (Test-Path -LiteralPath $StagePythonExe -PathType Leaf)) {
        throw "CPython embeddable package did not contain python.exe."
    }

    $OldPythonHome = $env:PYTHONHOME
    $OldPythonPath = $env:PYTHONPATH
    $OldPythonNoUserSite = $env:PYTHONNOUSERSITE
    $OldPythonDontWriteBytecode = $env:PYTHONDONTWRITEBYTECODE
    try {
        Remove-Item Env:PYTHONHOME -ErrorAction SilentlyContinue
        Remove-Item Env:PYTHONPATH -ErrorAction SilentlyContinue
        $env:PYTHONNOUSERSITE = "1"
        $env:PYTHONDONTWRITEBYTECODE = "1"
        $SmokeOutput = & $StagePythonExe -E -s $Sidecar --self-test --protocol-version $ProtocolVersion 2>&1
        if ($LASTEXITCODE -ne 0) {
            throw "Math Compute sidecar self-test failed: $($SmokeOutput -join [Environment]::NewLine)"
        }
        $SmokeText = ($SmokeOutput -join "").Trim()
        $Smoke = $SmokeText | ConvertFrom-Json
        if (-not [bool]$Smoke.ok -or [int]$Smoke.protocol_version -ne $ProtocolVersion) {
            throw "Math Compute sidecar returned an invalid self-test result: $SmokeText"
        }
        if (
            [string]$Smoke.runtime.python -ne $PythonVersion -or
            [string]$Smoke.runtime.sympy -ne $SymPyVersion -or
            [string]$Smoke.runtime.mpmath -ne $MpmathVersion
        ) {
            throw "Math Compute runtime version mismatch: $SmokeText"
        }
    }
    finally {
        if ($null -eq $OldPythonHome) { Remove-Item Env:PYTHONHOME -ErrorAction SilentlyContinue } else { $env:PYTHONHOME = $OldPythonHome }
        if ($null -eq $OldPythonPath) { Remove-Item Env:PYTHONPATH -ErrorAction SilentlyContinue } else { $env:PYTHONPATH = $OldPythonPath }
        if ($null -eq $OldPythonNoUserSite) { Remove-Item Env:PYTHONNOUSERSITE -ErrorAction SilentlyContinue } else { $env:PYTHONNOUSERSITE = $OldPythonNoUserSite }
        if ($null -eq $OldPythonDontWriteBytecode) { Remove-Item Env:PYTHONDONTWRITEBYTECODE -ErrorAction SilentlyContinue } else { $env:PYTHONDONTWRITEBYTECODE = $OldPythonDontWriteBytecode }
    }

    $Marker = [ordered]@{
        schema = "notlight.python-compute-runtime-ready"
        version = 1
        backend = "sympy"
        python = $PythonVersion
        sympy = $SymPyVersion
        mpmath = $MpmathVersion
        protocol_version = $ProtocolVersion
        math_contract_version = $MathContractVersion
        network = "blocked"
        isolation = "embeddable-no-site-no-system-python"
        smoke = "solve:2*x+5=17->x=6;system:2x2"
        lock_sha256 = (Get-FileHash -Algorithm SHA256 -LiteralPath $LockPath).Hash.ToLowerInvariant()
    }
    $MarkerJson = $Marker | ConvertTo-Json -Depth 4

    # Commit only a fully verified candidate. On any commit failure restore the
    # previous runtime and marker so the checkout is never left half-installed.
    $HadPython = Test-Path -LiteralPath $PythonDir -PathType Container
    $HadMarker = Test-Path -LiteralPath $ReadyMarker -PathType Leaf
    if ($HadMarker) {
        Copy-Item -LiteralPath $ReadyMarker -Destination $BackupMarker -Force
    }
    $OldPythonMoved = $false
    $NewPythonCommitted = $false
    try {
        if ($HadPython) {
            Move-Item -LiteralPath $PythonDir -Destination $BackupPythonDir
            $OldPythonMoved = $true
        }
        Move-Item -LiteralPath $StagePythonDir -Destination $PythonDir
        $NewPythonCommitted = $true
        $Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        [IO.File]::WriteAllText($ReadyMarker, $MarkerJson + [Environment]::NewLine, $Utf8NoBom)

        # Validate the runtime once more from its final installed location. If
        # relocation, marker serialization or lock binding is wrong, this throws
        # while the previous runtime is still available for rollback.
        & $CheckerPath
    }
    catch {
        # Roll back only steps that actually completed. In particular, if the
        # old live runtime could not be moved (for example because NotLight is
        # still using python.exe), never delete that still-live runtime.
        if ($NewPythonCommitted -and (Test-Path -LiteralPath $PythonDir)) {
            Remove-Item -LiteralPath $PythonDir -Recurse -Force -ErrorAction SilentlyContinue
        }
        if ($OldPythonMoved -and (Test-Path -LiteralPath $BackupPythonDir -PathType Container)) {
            Move-Item -LiteralPath $BackupPythonDir -Destination $PythonDir -Force
        }
        if ($HadMarker -and (Test-Path -LiteralPath $BackupMarker -PathType Leaf)) {
            Copy-Item -LiteralPath $BackupMarker -Destination $ReadyMarker -Force
        }
        elseif (Test-Path -LiteralPath $ReadyMarker) {
            Remove-Item -LiteralPath $ReadyMarker -Force -ErrorAction SilentlyContinue
        }
        throw
    }

    if ($OldPythonMoved -and (Test-Path -LiteralPath $BackupPythonDir)) {
        Remove-Item -LiteralPath $BackupPythonDir -Recurse -Force -ErrorAction SilentlyContinue
    }
    Write-Host "NotLight Python Compute Runtime is ready: CPython $PythonVersion + SymPy $SymPyVersion + mpmath $MpmathVersion"
}
finally {
    $ProgressPreference = $OldProgressPreference
    if (Test-Path -LiteralPath $Temp) {
        Remove-Item -LiteralPath $Temp -Recurse -Force -ErrorAction SilentlyContinue
    }
}
