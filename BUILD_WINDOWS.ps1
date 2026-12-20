param(
    [string]$Godot = "",
    [switch]$DebugBuild,
    [switch]$Offline,
    [switch]$SkipDependencySetup,
    [switch]$PinnedDependencies,
    [switch]$CheckOnly,
    [switch]$SmokeOnly,
    [switch]$IncludeSeshat
)

$ErrorActionPreference = "Stop"
if ($CheckOnly -and $SmokeOnly) { throw "Choose either -CheckOnly or -SmokeOnly." }
$env:NOTLIGHT_LOCAL_BUILD = if ($PinnedDependencies) { "0" } else { "1" }
$root = Split-Path -Parent $PSScriptRoot
$logDir = Join-Path $root 'build-logs'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$logPath = Join-Path $logDir ("build-{0}-{1}.log" -f (Get-Date -Format 'yyyyMMdd-HHmmss'), $PID)
$phase = 'initialization'
Start-Transcript -LiteralPath $logPath | Out-Null
try {
Write-Host "NotLight build log: $logPath"
Write-Host "Project: $root; PowerShell $($PSVersionTable.PSVersion); Offline=$Offline; Pinned=$PinnedDependencies"
. (Join-Path $PSScriptRoot "check_application_startup_windows.ps1")
$finalDist = Join-Path $root "dist"
$dist = Join-Path $root ('.notlight-build-stage-' + [Guid]::NewGuid().ToString('N'))
$ffmpegSource = Join-Path $root "tools\ffmpeg\windows\bin"
$ffmpegDist = Join-Path $dist "tools\ffmpeg\windows\bin"
$popplerSource = Join-Path $root "tools\poppler\windows"
$popplerDist = Join-Path $dist "tools\poppler\windows"
$exportRuntimeCheck = Join-Path $root "tools\check_export_runtime_windows.ps1"
$qpdfSource = Join-Path $root "tools\qpdf\windows"
$qpdfRuntimeSource = Join-Path $qpdfSource "bin"
$qpdfDist = Join-Path $dist "tools\qpdf\windows\bin"
$qpdfCheck = Join-Path $root "tools\check_qpdf_windows.ps1"
$typstSource = Join-Path $root "tools\typst\windows"
$typstPackageRoot = Join-Path $root "tools\typst\packages"
$mitexSource = Join-Path $typstPackageRoot "local\mitex\0.2.7"
$typstDist = Join-Path $dist "tools\typst\windows"
$typstPackageDistRoot = Join-Path $dist "tools\typst\packages"
$mitexDist = Join-Path $typstPackageDistRoot "local\mitex\0.2.7"
$formulaRuntimeCheck = Join-Path $root "tools\check_formula_runtime_windows.ps1"

# Capture the intended demo catalog before export. Compare actual file bytes
# from the resulting PCK, not from the source folder.
$phase = 'demo source inventory'
$expectedDemos = @{}
$demoDir = Join-Path $root 'demo_boards'
if (Test-Path -LiteralPath $demoDir -PathType Container) {
    foreach ($demo in Get-ChildItem -LiteralPath $demoDir -File) {
        if ($demo.Extension -ine '.notlight-board') { continue }
        if ($demo.Extension -cne '.notlight-board' -or $demo.Name.StartsWith('.')) {
            throw "Use a visible filename with lowercase .notlight-board extension: $($demo.Name)"
        }
        $reader = [IO.File]::OpenRead($demo.FullName)
        try {
            $header = New-Object byte[] 8
            if ($reader.Length -lt 52 -or $reader.Read($header, 0, 8) -ne 8 -or [Text.Encoding]::ASCII.GetString($header) -ne 'NLTPKG01') {
                throw "Invalid NotLight board package header: $($demo.FullName)"
            }
        } finally { $reader.Dispose() }
        $expectedDemos[$demo.Name] = (Get-FileHash -LiteralPath $demo.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
    }
}
Write-Host "Demo boards selected: $($expectedDemos.Count)"
$phase = 'runtime dependency setup'
if (-not $SkipDependencySetup) {
    & (Join-Path $root 'tools\setup_windows_dependencies.ps1') -SkipOcr -SkipCompute -Offline:$Offline -AllowLocalPoppler:(-not $PinnedDependencies)
}
if ($IncludeSeshat) {
    & (Join-Path $root 'tools\seshat\ensure_windows.ps1') -Offline:$Offline
}
$phase = 'Godot and export template resolution'
$resolvedGodot = & (Join-Path $root 'tools\resolve_godot_windows.ps1') -Godot $Godot -Offline:$Offline -StandardOnly:$PinnedDependencies -PassThru
$godotCommand = $resolvedGodot.Executable


$phase = 'runtime preflight'
if ($PinnedDependencies) {
    if (-not (Test-NotLightEir $root) -or -not (Test-NotLightFfmpeg $root)) { throw 'Pinned media runtime verification failed.' }
    & (Join-Path $PSScriptRoot 'poppler\refresh_windows_runtime.ps1') -ProjectRoot $root -Offline
}
foreach ($name in @("ffmpeg.exe", "ffprobe.exe")) {
    $path = Join-Path $ffmpegSource $name
    if (-not (Test-Path $path)) {
        throw "Missing $path. Put the bundled FFmpeg binaries in tools/ffmpeg/windows/bin first."
    }
}

foreach ($relative in @("Library\bin\pdfinfo.exe", "Library\bin\pdftoppm.exe", "share\poppler\COPYING")) {
    $path = Join-Path $popplerSource $relative
    if (-not (Test-Path $path)) {
        throw "Missing $path. Restore the pinned Poppler runtime bundle first."
    }
}

if (-not (Test-Path $qpdfCheck)) {
    throw "Missing qpdf runtime validator: $qpdfCheck"
}
& $qpdfCheck -QpdfRoot $qpdfSource

$qpdfExe = Get-ChildItem -Path $qpdfSource -Filter "qpdf.exe" -File -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
if ($null -eq $qpdfExe) {
    throw "Missing qpdf.exe below $qpdfSource. Extract the pinned qpdf-12.4.0-msvc64.zip runtime there before release packaging."
}

if (-not (Test-Path $formulaRuntimeCheck)) {
    throw "Missing Typst/MiTeX formula runtime validator: $formulaRuntimeCheck"
}
& $formulaRuntimeCheck -TypstRoot $typstSource -PackageRoot $typstPackageRoot

if ($PinnedDependencies -and (Test-Path -LiteralPath (Join-Path $popplerSource '.notlight-local-poppler'))) { throw 'Local-only Poppler is not allowed in a pinned build. Restore pinned dependencies.' }
if ($CheckOnly) { Write-Host 'Preflight passed. No export was performed; existing dist was not changed.'; return }
New-Item -ItemType Directory -Force -Path $dist | Out-Null

try {
$preset = "Windows Desktop"
$exportFlag = if ($DebugBuild) { "--export-debug" } else { "--export-release" }
$exePath = Join-Path $dist "NotLight.exe"

function Invoke-GodotChecked(
    [string[]]$Arguments,
    [string]$Label,
    [string]$Executable = $godotCommand,
    [string]$WorkingDirectory = $root,
    [string]$SuccessMarker = ""
) {
    Write-Host "[Godot] $Label"
    $result = Invoke-NotLightNative $Executable $Arguments 600000 $WorkingDirectory
    Write-Host $result.Output
    $safeLabel = $Label -replace '[^A-Za-z0-9._-]', '_'
    [IO.File]::WriteAllText(($logPath + "." + $safeLabel + ".log"), [string]$result.Output, (New-Object System.Text.UTF8Encoding($false)))
    $fatalPattern = '(?im)^\s*(ERROR:|SCRIPT ERROR:|Parse Error:|Compile Error:|Failed to load script|Failed to compile dependent scripts)'
    $fatal = [regex]::Match([string]$result.Output, $fatalPattern + '[^\r\n]*')
    if ($result.ExitCode -ne 0 -or $fatal.Success) {
        $detail = if ($fatal.Success) { $fatal.Value.Trim() } else { 'See the Godot output above.' }
        throw "$Label failed. Godot exit code: $($result.ExitCode). $detail"
    }
    if ($SuccessMarker -and -not $result.Output.Contains($SuccessMarker)) {
        throw "$Label did not report completion: $SuccessMarker"
    }
}

$storageRootsSmokeTest = Join-Path $root "tools\storage_roots_smoke_test.gd"
if (-not (Test-Path -LiteralPath $storageRootsSmokeTest -PathType Leaf)) {
    throw "Missing storage-roots migration smoke test: $storageRootsSmokeTest"
}
Write-Host ""
$phase = 'Godot import and source smoke tests'
Write-Host "Running storage-roots migration smoke test before Windows export..."
Invoke-GodotChecked -Arguments @("--headless", "--path", $root, "--import") -Label "Godot project refresh/parser pass"
# Run independent tests even if an earlier test fails. A failed gate still
# blocks export. This avoids discovering only one error per build attempt.
$smokeCases = @(
    { Invoke-GodotChecked -Arguments @("--headless", "--path", $root, "--script", "res://tools/compact_library_menu_smoke_test.gd") -Label "Compact resource library menu smoke test" -SuccessMarker "NotLight compact library menu smoke test passed." },
    { Invoke-GodotChecked -Arguments @("--headless", "--path", $root, "--script", "res://tools/storage_roots_smoke_test.gd") -Label "Storage-roots migration smoke test" -SuccessMarker "Storage roots smoke test passed."; Write-Host "Storage-roots migration smoke test passed." },
    { Invoke-GodotChecked -Arguments @("--headless", "--path", $root, "--script", "res://tools/render_motion_smoke_test.gd") -Label "Render and ink smoke test" -SuccessMarker "NotLight v40_53 camera/ink runtime smoke test passed." },
    { Invoke-GodotChecked -Arguments @("--headless", "--path", $root, "--script", "res://tools/notlight_ai_smoke_test.gd") -Label "NotLight AI foundation smoke test" -SuccessMarker "NotLight AI foundation smoke test passed." },
    { Invoke-GodotChecked -Arguments @("--headless", "--path", $root, "--script", "res://tools/rich_content_smoke_test.gd") -Label "Rich Content smoke test" -SuccessMarker "Rich Content smoke test passed" },
    { Invoke-GodotChecked -Arguments @("--headless", "--path", $root, "--script", "res://tools/board_spaces_smoke_test.gd") -Label "Board spaces and groups smoke test" -SuccessMarker "NotLight board spaces and groups smoke test passed." },
    { Invoke-GodotChecked -Arguments @("--headless", "--path", $root, "--script", "res://tools/spatial_alignment_smoke_test.gd") -Label "Spatial alignment smoke test" -SuccessMarker "NotLight spatial alignment smoke test passed." },
    { Invoke-GodotChecked -Arguments @("--headless", "--path", $root, "--script", "res://tools/rich_image_spatial_smoke_test.gd") -Label "Rich images and spatial transformations smoke test" -SuccessMarker "NotLight rich images smoke test passed." },
    { Invoke-GodotChecked -Arguments @("--headless", "--path", $root, "--script", "res://tools/visual_objects_smoke_test.gd") -Label "Vector shapes and function graphs smoke test" -SuccessMarker "NotLight visual objects smoke test passed." },
    { Invoke-GodotChecked -Arguments @("--headless", "--path", $root, "--script", "res://tools/chart_smoke_test.gd") -Label "Native chart smoke test" -SuccessMarker "NotLight chart smoke test passed." },
    { Invoke-GodotChecked -Arguments @("--headless", "--path", $root, "--script", "res://tools/timeline_smoke_test.gd") -Label "Native timeline smoke test" -SuccessMarker "NotLight timeline smoke test passed." },
    { Invoke-GodotChecked -Arguments @("--headless", "--path", $root, "--script", "res://tools/stereometry_smoke_test.gd") -Label "Native stereometry smoke test" -SuccessMarker "NotLight stereometry smoke test passed." },
    { Invoke-GodotChecked -Arguments @("--headless", "--path", $root, "--script", "res://tools/chess_smoke_test.gd") -Label "Native chess smoke test" -SuccessMarker "NotLight chess smoke test passed." },
    { Invoke-GodotChecked -Arguments @("--headless", "--path", $root, "--script", "res://tools/portable_package_smoke_test.gd") -Label "Portable board and resource review smoke test" -SuccessMarker "NotLight portable package and blob-integrity smoke test passed." },
    { Invoke-GodotChecked -Arguments @("--headless", "--path", $root, "--script", "res://tools/v40_70_release_polish_smoke_test.gd") -Label "Release polish smoke test" -SuccessMarker "NotLight release polish smoke test passed." },
    { Invoke-GodotChecked -Arguments @("--headless", "--path", $root, "--script", "res://tools/v40_71_release_candidate_smoke_test.gd") -Label "Release candidate smoke test" -SuccessMarker "NotLight release candidate smoke test passed." }
)
$smokeFailures = @()
foreach ($smokeCase in $smokeCases) {
    try { & $smokeCase }
    catch {
        $smokeFailures += $_.Exception.Message
        Write-Host ("SMOKE FAILED: " + $_.Exception.Message) -ForegroundColor Red
    }
}
Write-Host ("Source smoke tests: {0}/{1} passed" -f ($smokeCases.Count - $smokeFailures.Count), $smokeCases.Count)
# The main scene is an additional gate, not a substitute for any of the 16 tests.
try {
    Invoke-NotLightApplicationStartup -Executable $godotCommand -WorkingDirectory $root -ProjectPath $root -LogPath ($logPath + '.source-startup.log') -Label 'Source NotLight startup'
} catch { $smokeFailures += $_.Exception.Message; Write-Host ("SMOKE FAILED: " + $_.Exception.Message) -ForegroundColor Red }
if ($smokeFailures.Count -gt 0) {
    throw ("Source smoke suite failed:`n" + ($smokeFailures -join "`n"))
}
if ($SmokeOnly) { Write-Host 'Smoke suite passed. No export was performed; existing dist was not changed.'; return }

$godotArgs = @(
    "--headless",
    "--verbose",
    "--path", $root,
    $exportFlag,
    $preset,
    $exePath
)

Write-Host ""
$phase = 'Godot Windows export'
Write-Host "Starting synchronous Godot export..."
Write-Host "Godot : $godotCommand"
Write-Host "Preset: $preset"
Write-Host "Target: $exePath"

# Wait explicitly for the GUI or console executable and inspect its output.
Invoke-GodotChecked -Arguments $godotArgs -Label "Godot Windows export"

Write-Host "Godot process finished with exit code 0."

function Ensure-CanonicalExportArtifact(
    [string]$CanonicalPath,
    [string]$Filter,
    [string]$ExcludedNamePattern = ""
) {
    if (Test-Path -LiteralPath $CanonicalPath -PathType Leaf) {
        return
    }

    $candidates = @(
        Get-ChildItem -LiteralPath $dist -Filter $Filter -File -ErrorAction SilentlyContinue |
            Where-Object {
                [string]::IsNullOrWhiteSpace($ExcludedNamePattern) -or
                $_.Name -notmatch $ExcludedNamePattern
            }
    )

    if ($candidates.Count -eq 1) {
        $source = $candidates[0].FullName
        Move-Item -LiteralPath $source -Destination $CanonicalPath -Force
        Write-Host "Normalized export artifact: $($candidates[0].Name) -> $(Split-Path -Leaf $CanonicalPath)"
        return
    }

    $found = if ($candidates.Count -eq 0) {
        "<none>"
    } else {
        ($candidates | ForEach-Object { $_.Name }) -join ", "
    }
    throw "Expected export artifact was not created: $CanonicalPath. Root-level candidates: $found"
}

Ensure-CanonicalExportArtifact -CanonicalPath $exePath -Filter "*.exe" -ExcludedNamePattern '(?i)\.console\.exe$'
$pckPath = [System.IO.Path]::ChangeExtension($exePath, ".pck")
Ensure-CanonicalExportArtifact -CanonicalPath $pckPath -Filter "*.pck"

Write-Host "Application export verified: $(Split-Path -Leaf $exePath), $(Split-Path -Leaf $pckPath)"
foreach ($artifact in @($exePath, $pckPath)) {
    if ((Get-Item -LiteralPath $artifact).Length -le 0) { throw "Empty export artifact: $artifact" }
}
$phase = 'exported demo board verification'
# The scratch project has no demo files, so only the mounted PCK can satisfy
# the catalog and SHA-256 checks. Do not mount into the source project.
$verifyDir = Join-Path ([IO.Path]::GetTempPath()) ('notlight-pack-check-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $verifyDir | Out-Null
try {
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    [IO.File]::WriteAllText((Join-Path $verifyDir 'project.godot'), "config_version=5`n[application]`nconfig/name=`"NotLightPackCheck`"`n[rendering]`nrenderer/rendering_method=`"gl_compatibility`"`n", $utf8)
    [IO.File]::WriteAllText((Join-Path $verifyDir 'expected.json'), (ConvertTo-Json -InputObject $expectedDemos -Compress), $utf8)
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'demo_pack_smoke_test.gd') -Destination (Join-Path $verifyDir 'verify.gd')
    Invoke-GodotChecked -Arguments @('--headless','--path',$verifyDir,'--script','res://verify.gd','--',$pckPath,(Join-Path $verifyDir 'expected.json')) -Label 'Exported demo pack' -WorkingDirectory $verifyDir -SuccessMarker 'NotLight exported demo pack verified:'
} finally { Remove-Item -LiteralPath $verifyDir -Recurse -Force -ErrorAction SilentlyContinue }
$phase = 'runtime packaging'

# The editor export plugin performs these copies for normal GUI exports. Repeat the
# same layout here after deleting any plugin-produced directory first, so the
# headless release path is deterministic and never creates nested windows/windows
# directories when both mechanisms are active.
foreach ($runtimePath in @($ffmpegDist, $popplerDist, $qpdfDist, $typstDist, $mitexDist)) {
    if (Test-Path $runtimePath) {
        Remove-Item $runtimePath -Recurse -Force
    }
}

New-Item -ItemType Directory -Force -Path $ffmpegDist | Out-Null
Copy-Item (Join-Path $ffmpegSource "ffmpeg.exe") $ffmpegDist
Copy-Item (Join-Path $ffmpegSource "ffprobe.exe") $ffmpegDist

New-Item -ItemType Directory -Force -Path (Join-Path $popplerDist "Library") | Out-Null
Copy-Item (Join-Path $popplerSource "Library\bin") (Join-Path $popplerDist "Library\bin") -Recurse
New-Item -ItemType Directory -Force -Path (Join-Path $popplerDist "share") | Out-Null
Copy-Item (Join-Path $popplerSource "share\poppler") (Join-Path $popplerDist "share\poppler") -Recurse

New-Item -ItemType Directory -Force -Path $qpdfDist | Out-Null
Copy-Item (Join-Path $qpdfRuntimeSource "qpdf.exe") (Join-Path $qpdfDist "qpdf.exe")
if ($PinnedDependencies) { Copy-Item (Join-Path $qpdfRuntimeSource "qpdf30.dll") (Join-Path $qpdfDist "qpdf30.dll") } else { Get-ChildItem -LiteralPath $qpdfRuntimeSource -File -Filter "*.dll" | Where-Object { $_.Name -notmatch "^(concrt140|msvcp140|vcruntime140).*\.dll$" } | Copy-Item -Destination $qpdfDist }

New-Item -ItemType Directory -Force -Path (Split-Path -Parent $typstDist) | Out-Null
Copy-Item $typstSource $typstDist -Recurse
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $mitexDist) | Out-Null
Copy-Item $mitexSource $mitexDist -Recurse

foreach ($name in @("LICENSE", "COPYRIGHT", "README.md", "THIRD_PARTY_NOTICES.md", "CORRESPONDING_SOURCE.md", "RELEASE_COMPLIANCE.md", "THIRD_PARTY_COMPONENTS.json")) {
    $source = Join-Path $root $name
    if (Test-Path $source) { Copy-Item $source $dist }
}
if (Test-Path (Join-Path $root "THIRD_PARTY_LICENSES")) {
    $licenseDist = Join-Path $dist "THIRD_PARTY_LICENSES"
    if (Test-Path $licenseDist) { Remove-Item $licenseDist -Recurse -Force }
    Copy-Item (Join-Path $root "THIRD_PARTY_LICENSES") $dist -Recurse
}
if (Test-Path (Join-Path $root "tools\ffmpeg\SOURCE_INFO.md")) {
    Copy-Item (Join-Path $root "tools\ffmpeg\SOURCE_INFO.md") (Join-Path $dist "FFMPEG_SOURCE_INFO.md")
}
if (Test-Path (Join-Path $root "addons\ffmpeg\SOURCE_INFO.md")) {
    Copy-Item (Join-Path $root "addons\ffmpeg\SOURCE_INFO.md") (Join-Path $dist "EIRTEAM_FFMPEG_SOURCE_INFO.md")
}
if (Test-Path (Join-Path $root "tools\ffmpeg\windows\GYAN_BUILD_README.txt")) {
    Copy-Item (Join-Path $root "tools\ffmpeg\windows\GYAN_BUILD_README.txt") (Join-Path $dist "FFMPEG_BUILD_README.txt")
}
if (Test-Path (Join-Path $root "tools\poppler\SOURCE_INFO.md")) {
    Copy-Item (Join-Path $root "tools\poppler\SOURCE_INFO.md") (Join-Path $dist "POPPLER_SOURCE_INFO.md")
}
if (Test-Path (Join-Path $root "tools\qpdf\SOURCE_INFO.md")) {
    Copy-Item (Join-Path $root "tools\qpdf\SOURCE_INFO.md") (Join-Path $dist "QPDF_SOURCE_INFO.md")
}
if (Test-Path (Join-Path $root "tools\typst\SOURCE_INFO.md")) {
    Copy-Item (Join-Path $root "tools\typst\SOURCE_INFO.md") (Join-Path $dist "FORMULA_RUNTIME_SOURCE_INFO.md")
}
# The export plugin normally stages these, but CI must not silently depend on
# editor plugin activation. Run the common finalizer explicitly, including the
# OCR/compute installer files and real media/formula smoke tests.
& (Join-Path $root "tools\package_export_runtime_windows.ps1") -BuildDir $dist -ExportedExe $exePath
foreach ($name in @("START_NOTLIGHT.bat", "SETUP_WINDOWS_DEPENDENCIES.ps1", "00_START_HERE.txt", "README_WINDOWS.txt", "SOURCE_CODE.txt")) {
    Copy-Item -LiteralPath (Join-Path $root "tools\release\$name") -Destination $dist -Force
}

Write-Host ""
# Verify the exported executable, not just the editor and sidecars, before replacing dist.
$phase = 'exported application startup'
$startupLog = $logPath + '.startup.log'
# Test the actual GUI executable used by end users. Its Godot log is the
# authoritative readiness signal even when a GUI subsystem has no stdout.
Invoke-NotLightApplicationStartup -Executable $exePath -WorkingDirectory $dist -LogPath $startupLog -Label 'Exported NotLight startup'
$runtimeManifestPath = Join-Path $dist 'NOTLIGHT_RUNTIME_MANIFEST.json'
$runtimeManifest = Get-Content -LiteralPath $runtimeManifestPath -Raw | ConvertFrom-Json
$runtimeManifest.build_directory = $finalDist
$runtimeManifest | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $runtimeManifestPath -Encoding UTF8
$buildInfo = [ordered]@{
    schema = 'notlight.local-build-info'; version = 1
    godot = $godotCommand
    godot_edition = $resolvedGodot.Edition
    pinned_dependencies = [bool]$PinnedDependencies
    local_poppler = [bool](Test-Path -LiteralPath (Join-Path $popplerSource '.notlight-local-poppler'))
}
$buildInfo | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $dist 'NOTLIGHT_BUILD_INFO.json') -Encoding UTF8
# Tag local-only Poppler exports before any public packaging.
if (Test-Path -LiteralPath (Join-Path $popplerSource '.notlight-local-poppler')) {
    Copy-Item -LiteralPath (Join-Path $popplerSource '.notlight-local-poppler') -Destination (Join-Path $dist '.notlight-local-poppler')
}
# Publish only after export and all runtime checks have succeeded.
$phase = 'publish validated local dist'
$backup = $null
if (Test-Path -LiteralPath $finalDist) {
    $backup = Join-Path $root ('.notlight-dist-backup-' + [Guid]::NewGuid().ToString('N'))
    Move-Item -LiteralPath $finalDist -Destination $backup
}
try { Move-Item -LiteralPath $dist -Destination $finalDist }
catch {
    if ($backup -and -not (Test-Path -LiteralPath $finalDist)) { Move-Item -LiteralPath $backup -Destination $finalDist }
    throw
}
if ($backup) { Write-Host "Previous dist preserved: $backup (remove manually when no longer needed)" }
Write-Host "Build ready: $finalDist"
Write-Host "Run: $(Join-Path $finalDist 'NotLight.exe')"
} finally {
    if (Test-Path -LiteralPath $dist) { Remove-Item -LiteralPath $dist -Recurse -Force -ErrorAction SilentlyContinue }
}
} catch {
    Write-Host "BUILD FAILED during: $phase" -ForegroundColor Red
    Write-Host ($_ | Out-String)
    Write-Host "Full log: $logPath"
    throw
} finally {
    Stop-Transcript | Out-Null
}
