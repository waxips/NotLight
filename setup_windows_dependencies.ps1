param([switch]$SkipOcr, [switch]$IncludeOcr, [switch]$SkipCompute, [switch]$IncludeSeshat, [switch]$Force, [switch]$Offline, [switch]$AllowLocalPoppler)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
if ($Force -and $Offline) { throw "Choose -Force or -Offline, not both." }
Set-StrictMode -Version Latest

if ($PSVersionTable.PSVersion.Major -lt 6) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
}

$Root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
. (Join-Path $PSScriptRoot "windows_runtime_reuse.ps1")

function Get-VerifiedArchive([string]$Url, [string]$ExpectedSha256, [string]$Destination) {
    $local = Find-NotLightArchive $Root (Split-Path -Leaf $Destination) $ExpectedSha256
    if ($local) { Copy-Item -LiteralPath $local -Destination $Destination; Write-Host "Reusing verified archive: $local"; return }
    if ($Offline) { throw "Offline: missing verified archive $(Split-Path -Leaf $Destination)" }
    Write-Host "Downloading: $Url"
    Invoke-WebRequest -UseBasicParsing -Uri $Url -OutFile $Destination
    $Actual = (Get-FileHash -Algorithm SHA256 -LiteralPath $Destination).Hash.ToLowerInvariant()
    if ($Actual -ne $ExpectedSha256.ToLowerInvariant()) {
        throw "SHA-256 mismatch for $Url`nExpected: $ExpectedSha256`nActual:   $Actual"
    }
    Write-Host "SHA-256 OK: $Actual"
    $cache = Join-Path $Root 'tools\downloads'
    New-Item -ItemType Directory -Force -Path $cache | Out-Null
    Copy-Item -LiteralPath $Destination -Destination (Join-Path $cache (Split-Path -Leaf $Destination)) -Force
}

function Find-LocalTool([string]$Name,[string]$Scope) {
    foreach ($folder in @((Join-Path $Root "tools\$Scope"),(Join-Path $Root "dist\tools\$Scope"),(Join-Path $Root "tools\runtimes\$Scope"))) {
        if (Test-Path -LiteralPath $folder -PathType Container) { Get-ChildItem -LiteralPath $folder -File -Recurse -Filter $Name }
    }
}

function Replace-Directory([string]$Source, [string]$Destination) {
    if (-not (Test-Path -LiteralPath $Source -PathType Container)) {
        throw "Required extracted directory is missing: $Source"
    }
    if (Test-Path -LiteralPath $Destination) {
        Remove-Item -LiteralPath $Destination -Recurse -Force
    }
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Destination) | Out-Null
    Copy-Item -LiteralPath $Source -Destination $Destination -Recurse -Force
}

$Temp = Join-Path $Root (".notlight-setup-temp-" + [Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $Temp | Out-Null

try {
    # EIRTeam.FFmpeg v1.1.4. The project keeps its trimmed ffmpeg.gdextension;
    # only the verified runtime directories are restored.
    if (-not $Force -and (Test-NotLightEir $Root)) {
        Write-Host "Reusing EIRTeam.FFmpeg (SHA-256 verified)."
    } else {
        $EirUrl = "https://github.com/EIRTeam/EIRTeam.FFmpeg/releases/download/autobuild-2025-11-12-13-44/eirteam-ffmpeg-1.1.4.zip"
        $EirSha = "1a8dbc4d7524172ca72517dac4ffb24965025c2f19067882be35376b75bc107c"
        $EirZip = Join-Path $Temp "eirteam-ffmpeg-1.1.4.zip"
        $EirExtract = Join-Path $Temp "eirteam"
        Get-VerifiedArchive $EirUrl $EirSha $EirZip
        Expand-Archive -LiteralPath $EirZip -DestinationPath $EirExtract -Force
        if ($Force -or -not (Test-NotLightEir $Root -Platform win64)) { Replace-Directory (Join-Path $EirExtract "addons\ffmpeg\win64") (Join-Path $Root "addons\ffmpeg\win64") }
        if ($Force -or -not (Test-NotLightEir $Root -Platform linux64)) { Replace-Directory (Join-Path $EirExtract "addons\ffmpeg\linux64") (Join-Path $Root "addons\ffmpeg\linux64") }
        Write-Host "EIRTeam.FFmpeg v1.1.4 runtime restored."
    }

    if (-not (Test-NotLightEir $Root)) { throw 'EIRTeam DLL verification failed.' }

    # Gyan.dev FFmpeg 8.1.2 Essentials CLI.
    if (-not $Force -and -not (Test-NotLightFfmpeg $Root)) {
        foreach ($candidate in @(Find-LocalTool 'ffmpeg.exe' 'ffmpeg')) {
            $probe = Join-Path $candidate.DirectoryName 'ffprobe.exe'
            if ($env:NOTLIGHT_LOCAL_BUILD -ne '1' -and (-not (Test-NotLightPinnedFile $candidate.FullName) -or -not (Test-NotLightPinnedFile $probe))) { continue }
            if ((Test-NotLightVersion $candidate.FullName '-version' '(?m)^ffmpeg version 8\.1\.2(?:\D|$)') -and (Test-NotLightVersion $probe '-version' '(?m)^ffprobe version 8\.1\.2(?:\D|$)')) {
                $target = Join-Path $Root 'tools\ffmpeg\windows\bin'
                New-Item -ItemType Directory -Force -Path $target | Out-Null
                if ($candidate.DirectoryName -ne $target) { Copy-Item -LiteralPath $candidate.FullName,$probe -Destination $target -Force }
                Write-Host "Adopted existing FFmpeg CLI: $($candidate.DirectoryName)"
                break
            }
        }
    }
    if (-not $Force -and (Test-NotLightFfmpeg $Root)) {
        Write-Host "Reusing FFmpeg CLI."
    } else {
        $FfmpegUrl = "https://github.com/GyanD/codexffmpeg/releases/download/8.1.2/ffmpeg-8.1.2-essentials_build.zip"
        $FfmpegSha = "db580001caa24ac104c8cb856cd113a87b0a443f7bdf47d8c12b1d740584a2ec"
        $FfmpegZip = Join-Path $Temp "ffmpeg-8.1.2-essentials_build.zip"
        $FfmpegExtract = Join-Path $Temp "ffmpeg-cli"
        Get-VerifiedArchive $FfmpegUrl $FfmpegSha $FfmpegZip
        Expand-Archive -LiteralPath $FfmpegZip -DestinationPath $FfmpegExtract -Force
        $FfmpegExe = Get-ChildItem -LiteralPath $FfmpegExtract -Filter "ffmpeg.exe" -File -Recurse | Select-Object -First 1
        $FfprobeExe = Get-ChildItem -LiteralPath $FfmpegExtract -Filter "ffprobe.exe" -File -Recurse | Select-Object -First 1
        if ($null -eq $FfmpegExe -or $null -eq $FfprobeExe) {
            throw "Pinned FFmpeg archive did not contain ffmpeg.exe and ffprobe.exe."
        }
        $FfmpegBin = Join-Path $Root "tools\ffmpeg\windows\bin"
        New-Item -ItemType Directory -Force -Path $FfmpegBin | Out-Null
        Copy-Item -LiteralPath $FfmpegExe.FullName -Destination (Join-Path $FfmpegBin "ffmpeg.exe") -Force
        Copy-Item -LiteralPath $FfprobeExe.FullName -Destination (Join-Path $FfmpegBin "ffprobe.exe") -Force
        Write-Host "FFmpeg 8.1.2 CLI restored."
    }

    # Poppler has its own pinned downloader + dependency-closure reducer.
    & (Join-Path $Root "tools\poppler\refresh_windows_runtime.ps1") -ProjectRoot $Root -Force:$Force -Offline:$Offline -AllowLocalPoppler:$AllowLocalPoppler

    # Typst 0.15.1 Windows compiler; MiTeX is restored below if absent.
    if (-not $Force -and -not (Test-NotLightTypst $Root)) {
        foreach ($candidate in @(Find-LocalTool 'typst.exe' 'typst')) {
            if ($env:NOTLIGHT_LOCAL_BUILD -ne '1' -and -not (Test-NotLightPinnedFile $candidate.FullName)) { continue }
            if (Test-NotLightVersion $candidate.FullName '--version' '(?m)^typst 0\.15\.1\b') {
                $target = Join-Path $Root 'tools\typst\windows\typst.exe'
                New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
                if ($candidate.FullName -ne $target) { Copy-Item -LiteralPath $candidate.FullName -Destination $target -Force }
                Write-Host "Adopted existing Typst: $($candidate.FullName)"
                break
            }
        }
    }
    if (-not $Force -and (Test-NotLightTypst $Root)) {
        Write-Host "Reusing Typst."
    } else {
        $TypstUrl = "https://github.com/typst/typst/releases/download/v0.15.1/typst-x86_64-pc-windows-msvc.zip"
        $TypstSha = "19ce3551153c2fe7ee9fa2f95208310c8f4d3209fedb699e0333faf8913f6736"
        $TypstZip = Join-Path $Temp "typst-x86_64-pc-windows-msvc.zip"
        $TypstExtract = Join-Path $Temp "typst"
        Get-VerifiedArchive $TypstUrl $TypstSha $TypstZip
        Expand-Archive -LiteralPath $TypstZip -DestinationPath $TypstExtract -Force
        $TypstExe = Get-ChildItem -LiteralPath $TypstExtract -Filter "typst.exe" -File -Recurse | Select-Object -First 1
        if ($null -eq $TypstExe) { throw "Pinned Typst archive did not contain typst.exe." }
        $TypstTarget = Join-Path $Root "tools\typst\windows\typst.exe"
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $TypstTarget) | Out-Null
        Copy-Item -LiteralPath $TypstExe.FullName -Destination $TypstTarget -Force
        Write-Host "Typst 0.15.1 restored."
    }

    # qpdf is absent from source-only archives; verify the pinned official package.
    $qpdfBin = Join-Path $Root 'tools\qpdf\windows\bin'
    $qpdfPresent = if ($env:NOTLIGHT_LOCAL_BUILD -eq '1') {
        (Test-NotLightFiles $qpdfBin @('qpdf.exe','qpdf30.dll')) -and (Test-NotLightVersion (Join-Path $qpdfBin 'qpdf.exe') '--version' '(?m)^qpdf version 12\.4\.0\b')
    } else {
        (Test-NotLightPinnedFile (Join-Path $qpdfBin 'qpdf.exe')) -and (Test-NotLightPinnedFile (Join-Path $qpdfBin 'qpdf30.dll'))
    }
    if (-not $Force -and -not $qpdfPresent) {
        foreach ($candidate in @(Find-LocalTool 'qpdf.exe' 'qpdf')) {
            $dll = Join-Path $candidate.DirectoryName 'qpdf30.dll'
            if ($env:NOTLIGHT_LOCAL_BUILD -ne '1' -and (-not (Test-NotLightPinnedFile $candidate.FullName) -or -not (Test-NotLightPinnedFile $dll))) { continue }
            if ((Test-Path -LiteralPath $dll -PathType Leaf) -and (Test-NotLightVersion $candidate.FullName '--version' '(?m)^qpdf version 12\.4\.0\b')) {
                $target = Join-Path $Root 'tools\qpdf\windows\bin'
                New-Item -ItemType Directory -Force -Path $target | Out-Null
                if ($candidate.DirectoryName -ne $target) { Copy-Item -LiteralPath $candidate.FullName,$dll -Destination $target -Force }
                Write-Host "Adopted existing qpdf: $($candidate.DirectoryName)"
                break
            }
        }
    }
    $qpdfReady = $false
    if (-not $Force -and (($env:NOTLIGHT_LOCAL_BUILD -eq '1' -and (Test-NotLightFiles (Join-Path $Root 'tools\qpdf\windows\bin') @('qpdf.exe'))) -or (Test-NotLightFiles (Join-Path $Root 'tools\qpdf\windows\bin') @('qpdf.exe','qpdf30.dll')))) {
        try { & (Join-Path $Root 'tools\check_qpdf_windows.ps1'); $qpdfReady = $true } catch { Write-Warning $_ }
    }
    if ($qpdfReady) {
        Write-Host "Reusing qpdf."
    } else {
        $QpdfZip = Join-Path $Temp "qpdf-12.4.0-msvc64.zip"
        $QpdfExtract = Join-Path $Temp "qpdf"
        Get-VerifiedArchive "https://github.com/qpdf/qpdf/releases/download/v12.4.0/qpdf-12.4.0-msvc64.zip" "5bcb25353f7e6df92b5625dbcfe52a5c34a2a5fba2d1a8b98b8a6a0972c3ff72" $QpdfZip
        Expand-Archive -LiteralPath $QpdfZip -DestinationPath $QpdfExtract -Force
        $QpdfBin = Join-Path $Root "tools\qpdf\windows\bin"
        New-Item -ItemType Directory -Force -Path $QpdfBin | Out-Null
        foreach ($Name in @("qpdf.exe", "qpdf30.dll")) {
            $File = Get-ChildItem -LiteralPath $QpdfExtract -Filter $Name -File -Recurse | Select-Object -First 1
            if ($null -eq $File) { throw "Pinned qpdf archive missing $Name" }
            Copy-Item -LiteralPath $File.FullName -Destination (Join-Path $QpdfBin $Name) -Force
        }
        & (Join-Path $Root "tools\check_qpdf_windows.ps1") -ArchivePath $QpdfZip
    }

    # MiTeX archive registry metadata can vary: existing audited preparation
    # validates the layout and writes a deterministic content digest.
    $formulaReady = $false
    if (-not $Force) {
        try { & (Join-Path $Root "tools\check_formula_runtime_windows.ps1"); $formulaReady = $true } catch { Write-Warning $_ }
    }
    if (-not $formulaReady -and -not $Force) {
        $packageRoot = Join-Path $Root 'tools\typst\packages'
        $targetPackage = Join-Path $packageRoot 'local\mitex\0.2.7'
        $oldPackageRoot = Join-Path $Root 'dist\tools\typst\packages'
        $oldPackage = Join-Path $oldPackageRoot 'local\mitex\0.2.7'
        if (-not (Test-Path -LiteralPath $targetPackage) -and (Test-Path -LiteralPath $oldPackage -PathType Container)) {
            try {
                & (Join-Path $Root 'tools\check_formula_runtime_windows.ps1') -PackageRoot $oldPackageRoot
                New-Item -ItemType Directory -Force -Path (Split-Path -Parent $targetPackage) | Out-Null
                Copy-Item -LiteralPath $oldPackage -Destination $targetPackage -Recurse
                $formulaReady = $true
                Write-Host 'Adopted existing validated MiTeX package from dist.'
            } catch { Write-Warning $_ }
        }
    }
    if (-not $formulaReady) {
        $MitexArchive = Join-Path $Temp "mitex-0.2.7.tar.gz"
        $localMitex = $null
        foreach ($folder in @($Root,(Join-Path $Root 'tools\downloads'),(Join-Path $Root '.notlight-downloads'),(Join-Path $Root 'tools\typst'))) {
            $path = Join-Path $folder 'mitex-0.2.7.tar.gz'
            if (Test-Path -LiteralPath $path -PathType Leaf) { $localMitex = $path; break }
        }
        if ($localMitex) { Copy-Item -LiteralPath $localMitex -Destination $MitexArchive; Write-Host "Preparing local MiTeX archive: $localMitex" }
        elseif ($Offline) { throw "Offline: MiTeX package/archive missing or invalid." }
        else { Invoke-WebRequest -UseBasicParsing -Uri "https://packages.typst.org/preview/mitex-0.2.7.tar.gz" -OutFile $MitexArchive }
        & (Join-Path $Root "tools\prepare_mitex_windows.ps1") -ArchivePath $MitexArchive -Force
        & (Join-Path $Root "tools\check_formula_runtime_windows.ps1")
    } else { Write-Host "Reusing validated Typst/MiTeX package." }

    # Paddle Formula OCR. This installer provisions its own application-local
    # CPython runtime; a system Python installation is intentionally not required.
    $PaddleInstaller = Join-Path $Root "tools\paddle_formula\windows\INSTALL_CPU_RUNTIME.ps1"
    if (-not (Test-Path -LiteralPath $PaddleInstaller -PathType Leaf)) {
        throw "Paddle Formula OCR installer is missing: $PaddleInstaller"
    }
    if ($IncludeOcr -and -not $SkipOcr) {
        if ($Offline) { & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path (Split-Path -Parent $PaddleInstaller) 'CHECK_RUNTIME.ps1') }
        elseif ($Force) { & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $PaddleInstaller -ForceRuntime }
        else { & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $PaddleInstaller }
        if ($LASTEXITCODE -ne 0) { throw "Paddle Formula OCR setup failed." }
        Write-Host "Paddle Formula OCR runtime restored."
    }

    # Structured Math Compute. This is a separate private CPython capability;
    # it never reuses Paddle Formula OCR's Python and never falls back to PATH.
    $ComputeInstaller = Join-Path $Root "tools\python_compute\windows\INSTALL_RUNTIME.ps1"
    if (-not (Test-Path -LiteralPath $ComputeInstaller -PathType Leaf)) {
        throw "Python Compute Runtime installer is missing: $ComputeInstaller"
    }
    # Separate native PowerShell processes isolate installer environment changes;
    # LASTEXITCODE belongs to the immediately preceding child process.
    if (-not $SkipCompute) {
        if ($Offline) { & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path (Split-Path -Parent $ComputeInstaller) 'CHECK_RUNTIME.ps1') }
        elseif ($Force) { & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $ComputeInstaller -Force }
        else { & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $ComputeInstaller }
        if ($LASTEXITCODE -ne 0) { throw "Python Compute Runtime setup failed." }
        Write-Host "Python Compute Runtime restored."
    }
    if ($IncludeSeshat) {
        $seshatArgs = @()
        if ($Offline) { $seshatArgs += '-Offline' }
        if ($Force) { $seshatArgs += '-Force' }
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Root "tools\seshat\ensure_windows.ps1") @seshatArgs
        if ($LASTEXITCODE -ne 0) { throw "Seshat setup failed." }
    }

    Write-Host ""
    Write-Host "NotLight required/requested dependencies are ready (reused or restored)."
    Write-Host "The downloaded runtime files are intentionally ignored by Git."
    Write-Host "You can now open project.godot in Godot 4.4.1."
}
finally {
    if (Test-Path -LiteralPath $Temp) {
        Remove-Item -LiteralPath $Temp -Recurse -Force -ErrorAction SilentlyContinue
    }
}
