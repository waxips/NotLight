param(
    [Parameter(Mandatory = $true)][string]$Version,
    [string]$BuildDir = "",
    [string]$OutputRoot = ""
)

$ErrorActionPreference = "Stop"
$env:NOTLIGHT_LOCAL_BUILD = "0"
Set-StrictMode -Version Latest

$Root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path

if ([string]::IsNullOrWhiteSpace($BuildDir)) {
    $BuildDir = Join-Path $Root "dist"
}
if ([string]::IsNullOrWhiteSpace($OutputRoot)) {
    $OutputRoot = Join-Path $Root "release_out"
}

$BuildDir = (Resolve-Path -LiteralPath $BuildDir).Path
if (-not [IO.Path]::IsPathRooted($OutputRoot)) { $OutputRoot = Join-Path (Get-Location).Path $OutputRoot }
$OutputRoot = [IO.Path]::GetFullPath($OutputRoot)
if (Test-Path -LiteralPath (Join-Path $BuildDir '.notlight-local-poppler')) { throw 'This build used unpinned local Poppler. Run BUILD_WINDOWS.bat -PinnedDependencies before public packaging.' }
$buildInfoPath = Join-Path $BuildDir 'NOTLIGHT_BUILD_INFO.json'
if (-not (Test-Path -LiteralPath $buildInfoPath -PathType Leaf)) {
    throw 'Missing NOTLIGHT_BUILD_INFO.json. Run BUILD_WINDOWS.bat -PinnedDependencies before public packaging.'
}
$buildInfo = Get-Content -LiteralPath $buildInfoPath -Raw | ConvertFrom-Json
if ($buildInfo.schema -ne 'notlight.local-build-info' -or $buildInfo.version -ne 1 -or $buildInfo.pinned_dependencies -isnot [bool] -or $buildInfo.local_poppler -isnot [bool] -or $buildInfo.pinned_dependencies -ne $true -or $buildInfo.local_poppler -ne $false) {
    throw 'Public packaging requires a pinned build with validated release dependencies.'
}
if ($buildInfo.godot_edition -ne 'standard') { throw 'Public releases use standard Godot 4.4.1. Run BUILD_WINDOWS.bat -PinnedDependencies (or use GitHub Actions).' }
New-Item -ItemType Directory -Force -Path $OutputRoot | Out-Null

if ($Version -notmatch '^[0-9A-Za-z][0-9A-Za-z._-]{0,63}$') { throw "Invalid release version label." }
$SafeVersion = $Version
$PackageName = "NotLight-$SafeVersion-windows-x86_64"
$PackageDir = Join-Path $OutputRoot $PackageName
$ZipPath = Join-Path $OutputRoot ($PackageName + ".zip")

foreach ($Name in @("NotLight.exe", "NotLight.pck")) {
    if (-not (Test-Path -LiteralPath (Join-Path $BuildDir $Name) -PathType Leaf)) {
        throw "Build directory does not contain $Name`: $BuildDir"
    }
}

if (-not (Test-Path -LiteralPath (Join-Path $BuildDir 'libgdffmpeg.windows.template_release.x86_64.dll') -PathType Leaf)) {
    throw 'Public bootstrap requires a release build, not a debug export. Run BUILD_WINDOWS.bat without -DebugBuild.'
}

# A local output path must not delete or recursively copy the input tree.
$src = $BuildDir.TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar
$dst = $PackageDir.TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar
if ($src.StartsWith($dst,[StringComparison]::OrdinalIgnoreCase) -or $dst.StartsWith($src,[StringComparison]::OrdinalIgnoreCase)) { throw 'Input and staging directories overlap.' }
foreach ($path in @($BuildDir,$OutputRoot,$PackageDir,$ZipPath)) {
    if ((Test-Path -LiteralPath $path) -and ((Get-Item -Force -LiteralPath $path).Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "Linked packaging path: $path" }
}
foreach ($tree in @($BuildDir,$PackageDir)) {
    if (Test-Path -LiteralPath $tree) {
        foreach ($entry in Get-ChildItem -LiteralPath $tree -Force -Recurse) {
            if ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Linked packaging entry: $($entry.FullName)" }
        }
    }
}

if (Test-Path -LiteralPath $PackageDir) {
    Remove-Item -LiteralPath $PackageDir -Recurse -Force
}
if (Test-Path -LiteralPath $ZipPath) {
    Remove-Item -LiteralPath $ZipPath -Force
}

Copy-Item -LiteralPath $BuildDir -Destination $PackageDir -Recurse -Force

# The full local build is smoke-tested with all runtime providers installed.
# The public bootstrap ZIP then removes the components that are downloaded from
# their pinned upstream providers during the recipient's first launch.
$RemovePaths = @(
    "tools\optional_jobs",
    "tools\runtimes\seshat",
    "tools\toolchains",
    "tools\.notlight-setup-temp",
    "tools\seshat\install-latest.log",
    "addons\ffmpeg\win64",
    "addons\ffmpeg\linux64",
    "tools\ffmpeg\windows",
    "tools\poppler\windows",
    "tools\typst\windows",
    "tools\paddle_formula\windows\python",
    "tools\paddle_formula\windows\model",
    "tools\paddle_formula\windows\cache",
    "tools\paddle_formula\windows\installed-packages.txt",
    "tools\paddle_formula\windows\.NOTLIGHT_RUNTIME_INFO.json",
    "tools\paddle_formula\windows\.NOTLIGHT_RUNTIME_READY.json",
    "tools\python_compute\windows\python",
    "tools\python_compute\windows\.NOTLIGHT_COMPUTE_RUNTIME_READY.json",
    ".notlight-runtime-v6.json",
    ".notlight-runtime-v7.json",
    ".notlight-runtime-v8.json",
    "NOTLIGHT_BUILD_INFO.json"
)

foreach ($Relative in $RemovePaths) {
    $Path = Join-Path $PackageDir $Relative
    if (Test-Path -LiteralPath $Path) {
        Remove-Item -LiteralPath $Path -Recurse -Force
    }
}

# Godot exports the EIRTeam GDExtension DLL and declared dependency DLLs beside
# the executable. Strip those from the public bootstrap package as well. The
# first-run setup restores the pinned release copies to the same location.
$ExportedEirRuntimeFiles = @(
    "libgdffmpeg.windows.template_debug.x86_64.dll",
    "libgdffmpeg.windows.template_release.x86_64.dll",
    "avcodec-60.dll",
    "avfilter-9.dll",
    "avformat-60.dll",
    "avutil-58.dll",
    "swresample-4.dll",
    "swscale-7.dll"
)

foreach ($Name in $ExportedEirRuntimeFiles) {
    $Path = Join-Path $PackageDir $Name
    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        Remove-Item -LiteralPath $Path -Force
        Write-Host "Removed first-run EIRTeam runtime from public ZIP staging: $Name"
    }
}

# An optional Godot console wrapper is not part of the end-user package.
$ConsoleExe = Join-Path $PackageDir "NotLight.console.exe"
if (Test-Path -LiteralPath $ConsoleExe -PathType Leaf) {
    Remove-Item -LiteralPath $ConsoleExe -Force
}

# The full-runtime manifest describes the private smoke-test build and is not
# truthful after the public package has been stripped.
$OldManifest = Join-Path $PackageDir "NOTLIGHT_RUNTIME_MANIFEST.json"
if (Test-Path -LiteralPath $OldManifest -PathType Leaf) {
    Remove-Item -LiteralPath $OldManifest -Force
}

foreach ($Name in @(
    "00_START_HERE.txt",
    "START_NOTLIGHT.bat",
    "SETUP_WINDOWS_DEPENDENCIES.ps1",
    "README_WINDOWS.txt",
    "SOURCE_CODE.txt"
)) {
    $Source = Join-Path $Root "tools\release\$Name"
    if (-not (Test-Path -LiteralPath $Source -PathType Leaf)) {
        throw "Release support file is missing: $Source"
    }
    Copy-Item -LiteralPath $Source -Destination (Join-Path $PackageDir $Name) -Force
}

Copy-Item -LiteralPath (Join-Path $Root 'tools\poppler\RUNTIME_SHA256SUMS.txt') -Destination (Join-Path $PackageDir 'POPPLER_SHA256SUMS.txt') -Force

$ReleaseManifest = [ordered]@{
    schema = "notlight.public-windows-bootstrap"
    schema_version = 8
    version = $Version
    source_commit = if ($env:GITHUB_SHA) { $env:GITHUB_SHA } else { "local-source-checkout" }
    application = "NotLight.exe"
    starter = "START_NOTLIGHT.bat"
    downloaded_on_first_run = @(
        "EIRTeam.FFmpeg v1.1.4 Windows runtime",
        "Gyan FFmpeg 8.1.2 Essentials CLI (verified GitHub release mirror)",
        "Poppler Windows v26.02.0-0 audited runtime closure",
        "Typst 0.15.1 Windows executable",
        "CPython 3.13.15 x64 embeddable Compute Runtime",
        "SymPy 1.14.0 + mpmath 1.3.0"
    )
    optional_on_demand = @(
        "Paddle Formula OCR (private CPython, Paddle/PaddleX and PP-FormulaNet_plus-S)",
        "Seshat pinned 84c677cf3b916646ea122003236b5ca96039ff2a source + Boost 1.54.0 + temporary MSYS2 UCRT64 (local build)"
    )
    included_runtime = @(
        "qpdf 12.4.0 qpdf.exe/qpdf30.dll",
        "MiTeX 0.2.7 local Typst package"
    )
}

$ReleaseManifest |
    ConvertTo-Json -Depth 8 |
    Set-Content -LiteralPath (Join-Path $PackageDir "NOTLIGHT_RELEASE_MANIFEST.json") -Encoding UTF8

python (Join-Path $Root "tools\validate_windows_bootstrap_release.py") $PackageDir
if ($LASTEXITCODE -ne 0) {
    throw "Public Windows package validation failed."
}

# Unlike Compress-Archive, ZipFile includes hidden provenance files too.
Add-Type -AssemblyName System.IO.Compression.FileSystem
[System.IO.Compression.ZipFile]::CreateFromDirectory($PackageDir, $ZipPath, [System.IO.Compression.CompressionLevel]::Optimal, $true)

$ZipHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $ZipPath).Hash.ToLowerInvariant()
$ShaLine = "$ZipHash  $($PackageName).zip`n"
[System.IO.File]::WriteAllText(
    (Join-Path $OutputRoot "SHA256SUMS.txt"),
    $ShaLine,
    [System.Text.UTF8Encoding]::new($false)
)

Write-Host "Public Windows package ready: $ZipPath"
Write-Host "SHA-256: $ZipHash"
