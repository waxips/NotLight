$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

$WindowsRoot = $PSScriptRoot
$ComputeRoot = (Resolve-Path (Join-Path $WindowsRoot "..")).Path
$PythonExe = Join-Path $WindowsRoot "python\python.exe"
$MarkerPath = Join-Path $WindowsRoot ".NOTLIGHT_COMPUTE_RUNTIME_READY.json"
$LockPath = Join-Path $WindowsRoot "COMPUTE_RUNTIME_LOCK.json"
$Sidecar = Join-Path $ComputeRoot "sidecar\notlight_math_compute_sidecar.py"

if (-not (Test-Path -LiteralPath $LockPath -PathType Leaf)) { throw "Compute runtime lock is missing." }
$Lock = Get-Content -LiteralPath $LockPath -Raw | ConvertFrom-Json
if ([string]$Lock.schema -ne "notlight.python-compute-runtime-lock" -or [int]$Lock.version -ne 1) { throw "Compute runtime lock is invalid." }
$SymPy = @($Lock.packages | Where-Object { [string]$_.name -eq "sympy" })
$Mpmath = @($Lock.packages | Where-Object { [string]$_.name -eq "mpmath" })
if ($SymPy.Count -ne 1 -or $Mpmath.Count -ne 1) { throw "Compute runtime lock package set is invalid." }

if (-not (Test-Path -LiteralPath $PythonExe -PathType Leaf)) { throw "Private Compute Python is missing." }
if (-not (Test-Path -LiteralPath $MarkerPath -PathType Leaf)) { throw "Compute runtime readiness marker is missing." }
if (-not (Test-Path -LiteralPath $Sidecar -PathType Leaf)) { throw "Compute sidecar is missing." }

$Marker = Get-Content -LiteralPath $MarkerPath -Raw | ConvertFrom-Json
if ([string]$Marker.schema -ne "notlight.python-compute-runtime-ready" -or [int]$Marker.version -ne 1) { throw "Compute readiness marker is invalid." }
if (
    [string]$Marker.python -ne [string]$Lock.python.version -or
    [string]$Marker.sympy -ne [string]$SymPy[0].version -or
    [string]$Marker.mpmath -ne [string]$Mpmath[0].version -or
    [int]$Marker.protocol_version -ne [int]$Lock.protocol_version -or
    [int]$Marker.math_contract_version -ne [int]$Lock.math_contract_version
) { throw "Compute runtime versions do not match the runtime lock." }
$ExpectedLockHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $LockPath).Hash.ToLowerInvariant()
if ([string]$Marker.lock_sha256 -ne $ExpectedLockHash) { throw "Compute runtime was installed from a different runtime lock. Re-run INSTALL_PYTHON_COMPUTE_WINDOWS.bat." }

$Output = & $PythonExe -E -s $Sidecar --self-test --protocol-version ([int]$Lock.protocol_version) 2>&1
if ($LASTEXITCODE -ne 0) { throw "Compute runtime self-test failed: $($Output -join [Environment]::NewLine)" }
$Smoke = (($Output -join "").Trim()) | ConvertFrom-Json
if (-not [bool]$Smoke.ok) { throw "Compute runtime self-test returned failure." }
if (
    [string]$Smoke.runtime.python -ne [string]$Lock.python.version -or
    [string]$Smoke.runtime.sympy -ne [string]$SymPy[0].version -or
    [string]$Smoke.runtime.mpmath -ne [string]$Mpmath[0].version
) { throw "Compute runtime self-test version mismatch." }
Write-Host "Compute runtime OK: CPython $($Smoke.runtime.python), SymPy $($Smoke.runtime.sympy), mpmath $($Smoke.runtime.mpmath), protocol $($Smoke.protocol_version)."
