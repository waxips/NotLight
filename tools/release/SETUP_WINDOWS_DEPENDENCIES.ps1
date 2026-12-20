param(
    [switch]$QuietIfReady
)

$ErrorActionPreference = "Stop"
$env:NOTLIGHT_LOCAL_BUILD = "0"
Set-StrictMode -Version Latest

if ($PSVersionTable.PSVersion.Major -lt 6) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
}

# Windows PowerShell can inherit incompatible module paths through cmd.exe.
# Keep the installer and its child process on the host's built-in modules.
if ($PSVersionTable.PSEdition -eq 'Desktop') {
    $env:PSModulePath = "$PSHOME\Modules"
}
foreach ($command in @('Get-FileHash','Expand-Archive','Invoke-WebRequest','ConvertFrom-Json','ConvertTo-Json')) {
    if (-not (Get-Command -Name $command -CommandType Cmdlet,Function -ErrorAction SilentlyContinue)) {
        throw "Missing PowerShell command $command. Host: $PSHOME ($($PSVersionTable.PSVersion)). Module path: $env:PSModulePath"
    }
}

$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$Marker = Join-Path $Root ".notlight-runtime-v8.json"
$ProgressPreference = "SilentlyContinue"

# Shared, offline-first checks. A failed check is not proof of provenance.
function Test-NotLightFiles([string]$Base, [string[]]$Names) {
    foreach ($Name in $Names) {
        $Path = Join-Path $Base $Name
        if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $false }
        if ((Get-Item -LiteralPath $Path).Length -eq 0) { return $false }
    }
    return $true
}
function ConvertTo-NotLightWindowsProcessArgument {
    param([AllowNull()][string]$Value)

    if ($null -eq $Value -or $Value.Length -eq 0) {
        return '""'
    }
    if ($Value -notmatch '[\s"]') {
        return $Value
    }

    # Quote according to the Windows C runtime / CommandLineToArgvW-compatible rules
    # used by CPython. Backslashes are doubled only when they precede a quote or the
    # closing quote. This keeps paths with spaces and trailing backslashes lossless.
    $builder = New-Object System.Text.StringBuilder
    [void]$builder.Append([char]34)
    $backslashCount = 0

    for ($index = 0; $index -lt $Value.Length; $index++) {
        $character = $Value[$index]
        if ([int][char]$character -eq 92) {
            $backslashCount += 1
            continue
        }
        if ([int][char]$character -eq 34) {
            for ($copy = 0; $copy -lt (($backslashCount * 2) + 1); $copy++) {
                [void]$builder.Append([char]92)
            }
            [void]$builder.Append([char]34)
            $backslashCount = 0
            continue
        }
        for ($copy = 0; $copy -lt $backslashCount; $copy++) {
            [void]$builder.Append([char]92)
        }
        $backslashCount = 0
        [void]$builder.Append($character)
    }

    for ($copy = 0; $copy -lt ($backslashCount * 2); $copy++) {
        [void]$builder.Append([char]92)
    }
    [void]$builder.Append([char]34)
    return $builder.ToString()
}


function ConvertTo-NotLightWindowsProcessArguments {
    param([Parameter(Mandatory = $true)][string[]]$Arguments)

    $quoted = @()
    foreach ($argument in $Arguments) {
        $quoted += (ConvertTo-NotLightWindowsProcessArgument -Value ([string]$argument))
    }
    return ($quoted -join ' ')
}


function Invoke-NotLightNative([string]$Exe, [string[]]$Arguments, [int]$TimeoutMs = 30000, [string]$WorkingDirectory = "", [hashtable]$EnvironmentOverrides = @{}) {
    $quoted = ConvertTo-NotLightWindowsProcessArguments -Arguments $Arguments
    # Keep the original Process handle open: Windows PowerShell Start-Process
    # can return a Process whose ExitCode is null after a fast exit.
    $start = New-Object System.Diagnostics.ProcessStartInfo
    $start.FileName = $Exe
    $start.Arguments = $quoted
    $start.WorkingDirectory = if ($WorkingDirectory) { $WorkingDirectory } else { Split-Path -Parent $Exe }
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    if ($Arguments -contains '--headless') {
        # Godot emits UTF-8 even when Windows PowerShell uses an OEM code page.
        $start.StandardOutputEncoding = [Text.Encoding]::UTF8
        $start.StandardErrorEncoding = [Text.Encoding]::UTF8
    }
    foreach ($key in $EnvironmentOverrides.Keys) {
        $start.EnvironmentVariables[[string]$key] = [string]$EnvironmentOverrides[$key]
    }
    $process = New-Object System.Diagnostics.Process
    $process.StartInfo = $start
    try {
        if (-not $process.Start()) { throw "Could not start: $Exe" }
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        if (-not $process.WaitForExit($TimeoutMs)) { $process.Kill(); $process.WaitForExit(); throw "Timed out: $Exe" }
        $code = $process.ExitCode
        if ($null -eq $code) { throw "Missing process exit code: $Exe" }
        $text = [string]$stdout.Result + "`n" + [string]$stderr.Result
        return [pscustomobject]@{ ExitCode = $code; Output = $text.Trim() }
    } finally { $process.Dispose() }
}
function Test-NotLightVersion([string]$Exe, [string]$Argument, [string]$Pattern) {
    if (-not (Test-Path -LiteralPath $Exe -PathType Leaf)) { return $false }
    try {
        $result = Invoke-NotLightNative $Exe @($Argument)
        Write-Host "Probe $Exe (exit $($result.ExitCode)): $($result.Output.Split("`n")[0])"
        return ($result.ExitCode -eq 0 -and $result.Output -match $Pattern)
    } catch { Write-Warning "Probe failed: $Exe : $_"; return $false }
}
function Test-NotLightEir([string]$Root, [switch]$Exported, [string]$Platform = 'win64') {
    $inventory = Get-Content -LiteralPath (Join-Path $Root 'THIRD_PARTY_COMPONENTS.json') -Encoding UTF8 -Raw | ConvertFrom-Json
    $count = 0
    foreach ($component in $inventory.components) {
        if ($component.id -notin @('eirteam-ffmpeg-wrapper','eirteam-embedded-ffmpeg')) { continue }
        foreach ($entry in $component.sha256.PSObject.Properties) {
            if ($entry.Name -notlike "addons/ffmpeg/$Platform/*") { continue }
            if ($Exported -and $entry.Name -like '*template_debug*') { continue }
            $relative = if ($Exported) { Split-Path -Leaf $entry.Name } else { $entry.Name }
            $path = Join-Path $Root $relative
            if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return $false }
            if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne $entry.Value) { return $false }
            $count++
        }
    }
    $expected = if ($Exported) { 7 } else { 8 }
    return ($count -eq $expected)
}
# File hashes extracted from the verified Windows provider archives.
# Never run a version probe on an unverified public executable.
function Test-NotLightPinnedFile([string]$Path) {
    $expected = @{
        'ffmpeg.exe' = '1326dde4c84ff1f96fe6b8916c5bed29e163e9b5dccf995f6f3db069d143ec5e'
        'ffprobe.exe' = 'b49ccc7c6547b141ad5a2f6ec69cc04323d7133d7704d70b331b904c63eecb07'
        'qpdf.exe' = '9b3cb39a097df278b34cc1074955960e52916e7a5720b5614041b45dac132ea3'
        'qpdf30.dll' = 'b062982f97fcdc0c4985f840acb7115b93141143c78265a650d73bfdf7bbd739'
        'typst.exe' = '081217a463adb006f8894b44227fe4b9c9e91fc85f5463d5948e8370db9bb31e'
    }
    $name = Split-Path -Leaf $Path
    return ($expected.ContainsKey($name) -and (Test-Path -LiteralPath $Path -PathType Leaf) -and
        (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -eq $expected[$name])
}

function Test-NotLightFfmpeg([string]$Root) {
    $bin = Join-Path $Root 'tools\ffmpeg\windows\bin'
    if ($env:NOTLIGHT_LOCAL_BUILD -eq '1') { return ((Test-NotLightVersion (Join-Path $bin 'ffmpeg.exe') '-version' '(?im)^ffmpeg version\s+\S+') -and (Test-NotLightVersion (Join-Path $bin 'ffprobe.exe') '-version' '(?im)^ffprobe version\s+\S+')) }
    if (-not (Test-NotLightPinnedFile (Join-Path $bin 'ffmpeg.exe')) -or
        -not (Test-NotLightPinnedFile (Join-Path $bin 'ffprobe.exe'))) { return $false }
    return ((Test-NotLightVersion (Join-Path $bin 'ffmpeg.exe') '-version' '(?m)^ffmpeg version 8\.1\.2(?:\D|$)') -and
            (Test-NotLightVersion (Join-Path $bin 'ffprobe.exe') '-version' '(?m)^ffprobe version 8\.1\.2(?:\D|$)'))
}
function Test-NotLightPoppler([string]$Root) {
    $base = Join-Path $Root 'tools\poppler\windows'
    $names = @('pdfinfo.exe','pdftoppm.exe','poppler.dll','freetype.dll','zlib.dll','jpeg8.dll','libcurl.dll','libssh2.dll','libcrypto-3-x64.dll','openjp2.dll','lcms2.dll','libpng16.dll','tiff.dll','deflate.dll','Lerc.dll','liblzma.dll','zstd.dll')
    if (-not (Test-NotLightFiles (Join-Path $base 'Library\bin') $names)) { return $false }
    if (-not (Test-NotLightFiles $base @('share\poppler\COPYING'))) { return $false }
    return ((Test-NotLightVersion (Join-Path $base 'Library\bin\pdfinfo.exe') '-v' '(?m)^pdfinfo version 26\.02\.0\b') -and
            (Test-NotLightVersion (Join-Path $base 'Library\bin\pdftoppm.exe') '-v' '(?m)^pdftoppm version 26\.02\.0\b'))
}
function Test-NotLightTypst([string]$Root) {
    if ($env:NOTLIGHT_LOCAL_BUILD -eq '1') { return (Test-NotLightVersion (Join-Path $Root 'tools\typst\windows\typst.exe') '--version' '(?im)^typst\s+[0-9]+\.') }
    if (-not (Test-NotLightPinnedFile (Join-Path $Root 'tools\typst\windows\typst.exe'))) { return $false }
    return (Test-NotLightVersion (Join-Path $Root 'tools\typst\windows\typst.exe') '--version' '(?m)^typst 0\.15\.1\b')
}
function Find-NotLightArchive([string]$Root, [string]$Name, [string]$Sha256) {
    $folders = @($Root, (Join-Path $Root 'tools'), (Join-Path $Root '.notlight-downloads'), (Join-Path $Root 'tools\downloads'))
    $candidates = @()
    foreach ($folder in $folders) {
        $path = Join-Path $folder $Name
        if (Test-Path -LiteralPath $path -PathType Leaf) { $candidates += $path }
    }
    $scope = switch -Wildcard ($Name) {
        'Release-*.zip' { 'tools\poppler' }
        'ffmpeg-*.zip' { 'tools\ffmpeg' }
        'eirteam-*.zip' { 'addons\ffmpeg' }
        'qpdf-*.zip' { 'tools\qpdf' }
        'typst-*.zip' { 'tools\typst' }
    }
    foreach ($relative in @($scope) + @('tools\downloads','.notlight-downloads')) {
        if (-not $relative) { continue }
        $folder = Join-Path $Root $relative
        if (Test-Path -LiteralPath $folder -PathType Container) {
            $candidates += @(Get-ChildItem -LiteralPath $folder -File -Recurse -Filter $Name | ForEach-Object { $_.FullName })
        }
    }
    foreach ($path in ($candidates | Select-Object -Unique)) {
        if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -eq $Sha256) { return $path }
        Write-Warning "Ignoring archive with wrong SHA-256: $path"
    }
    return $null
}

# In an exported Godot application the EIRTeam GDExtension DLL and its declared
# Windows dependencies live beside NotLight.exe. Command-line helper tools live
# below tools/.
$RequiredFiles = @(
    "libgdffmpeg.windows.template_release.x86_64.dll",
    "avcodec-60.dll",
    "avfilter-9.dll",
    "avformat-60.dll",
    "avutil-58.dll",
    "swresample-4.dll",
    "swscale-7.dll",
    "tools\ffmpeg\windows\bin\ffmpeg.exe",
    "tools\ffmpeg\windows\bin\ffprobe.exe",
    "tools\poppler\windows\Library\bin\pdfinfo.exe",
    "tools\poppler\windows\Library\bin\pdftoppm.exe",
    "tools\typst\windows\typst.exe",
    "tools\qpdf\windows\bin\qpdf.exe",
    "tools\qpdf\windows\bin\qpdf30.dll",
    "tools\typst\packages\local\mitex\0.2.7\mitex.wasm",
    "tools\typst\packages\local\mitex\0.2.7\typst.toml",
    "tools\typst\packages\local\mitex\0.2.7\.NOTLIGHT_MITEX_PACKAGE_INFO.json",
    "tools\poppler\windows\share\poppler\COPYING",
    "tools\poppler\windows\Library\bin\poppler.dll",
    "tools\poppler\windows\Library\bin\freetype.dll",
    "tools\poppler\windows\Library\bin\zlib.dll",
    "tools\poppler\windows\Library\bin\jpeg8.dll",
    "tools\poppler\windows\Library\bin\libcurl.dll",
    "tools\poppler\windows\Library\bin\libssh2.dll",
    "tools\poppler\windows\Library\bin\libcrypto-3-x64.dll",
    "tools\poppler\windows\Library\bin\openjp2.dll",
    "tools\poppler\windows\Library\bin\lcms2.dll",
    "tools\poppler\windows\Library\bin\libpng16.dll",
    "tools\poppler\windows\Library\bin\tiff.dll",
    "tools\poppler\windows\Library\bin\deflate.dll",
    "tools\poppler\windows\Library\bin\Lerc.dll",
    "tools\poppler\windows\Library\bin\liblzma.dll",
    "tools\poppler\windows\Library\bin\zstd.dll",
    "tools\python_compute\windows\python\python.exe",
    "tools\python_compute\windows\.NOTLIGHT_COMPUTE_RUNTIME_READY.json"
)

function Test-PopplerHashes {
    $base = Join-Path $Root 'tools\poppler'
    $count = 0
    foreach ($line in (Get-Content -LiteralPath (Join-Path $Root 'POPPLER_SHA256SUMS.txt') -Encoding UTF8)) {
        if ($line -notmatch '^([a-fA-F0-9]{64})  (windows/[^:]+)$' -or $line.Contains('..')) { throw 'Invalid Poppler manifest.' }
        $file = Join-Path $base $Matches[2]
        if (-not (Test-Path -LiteralPath $file -PathType Leaf) -or (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -ne $Matches[1]) { return $false }
        $count++
    }
    return ($count -eq 289)
}

function Test-RuntimeReady {
    if (-not (Test-NotLightFiles $Root $RequiredFiles) -or -not (Test-NotLightEir $Root -Exported)) { return $false }
    foreach ($relative in @('tools\ffmpeg\windows\bin\ffmpeg.exe','tools\ffmpeg\windows\bin\ffprobe.exe','tools\typst\windows\typst.exe','tools\qpdf\windows\bin\qpdf.exe','tools\qpdf\windows\bin\qpdf30.dll')) {
        if (-not (Test-NotLightPinnedFile (Join-Path $Root $relative))) { return $false }
    }
    try {
        $compute = Join-Path $Root 'tools\python_compute\windows'
        $ready = Get-Content -LiteralPath (Join-Path $compute '.NOTLIGHT_COMPUTE_RUNTIME_READY.json') -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($ready.schema -ne 'notlight.python-compute-runtime-ready' -or $ready.version -ne 1 -or $ready.lock_sha256 -ne (Get-FileHash -LiteralPath (Join-Path $compute 'COMPUTE_RUNTIME_LOCK.json') -Algorithm SHA256).Hash) { return $false }
    } catch { return $false }
    return (Test-PopplerHashes)
}

function Get-VerifiedArchive {
    param(
        [Parameter(Mandatory = $true)][string]$Url,
        [Parameter(Mandatory = $true)][string]$ExpectedSha256,
        [Parameter(Mandatory = $true)][string]$Destination
    )

    $local = Find-NotLightArchive $Root (Split-Path -Leaf $Destination) $ExpectedSha256
    if ($local) { Copy-Item -LiteralPath $local -Destination $Destination; Write-Host "Reusing verified archive: $local"; return }
    Write-Host "Downloading: $Url"
    $Expected = $ExpectedSha256.ToLowerInvariant()
    for ($attempt = 1; $attempt -le 3; $attempt++) {
        try {
            Invoke-WebRequest -UseBasicParsing -Uri $Url -OutFile ($Destination + ".part") -TimeoutSec 300
            $Actual = (Get-FileHash -Algorithm SHA256 -LiteralPath ($Destination + ".part")).Hash.ToLowerInvariant()
            if ($Actual -ne $Expected) { throw "SHA-256 verification failed. Expected: $Expected Actual: $Actual" }
            Move-Item -LiteralPath ($Destination + ".part") -Destination $Destination -Force
            Write-Host "SHA-256 OK: $Actual"
            return
        } catch {
            Remove-Item -LiteralPath ($Destination + ".part") -Force -ErrorAction SilentlyContinue
            if ($attempt -eq 3) { throw }
            Write-Warning "Download attempt $attempt failed. Retrying."
            Start-Sleep -Seconds (2 * $attempt)
        }
    }
}

$MarkerValid = $false
if (Test-Path -LiteralPath $Marker -PathType Leaf) {
    try {
        $SavedState = Get-Content -LiteralPath $Marker -Raw | ConvertFrom-Json
        $MarkerValid = $SavedState.schema -eq "notlight.windows-runtime-bootstrap" -and $SavedState.schema_version -eq 8
    } catch { $MarkerValid = $false }
}
if ($MarkerValid -and (Test-RuntimeReady)) {
    if (-not $QuietIfReady) {
        Write-Host "NotLight dependencies are already installed."
    }
    exit 0
}

Write-Host ""
Write-Host "NotLight first-run setup"
Write-Host "------------------------"
Write-Host "This one-time step downloads the pinned media, PDF, formula rendering and local math-compute components."
Write-Host "Required downloads are SHA-256 checked. Recognition is optional."
Write-Host "An Internet connection is required for this first setup."
Write-Host ""

$Temp = Join-Path $Root (".notlight-setup-temp-" + [Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $Temp | Out-Null

try {
    foreach ($relative in @("NotLight.exe", "NotLight.pck", "tools\qpdf\windows\bin\qpdf.exe", "tools\qpdf\windows\bin\qpdf30.dll", "tools\typst\packages\local\mitex\0.2.7\mitex.wasm", "tools\typst\packages\local\mitex\0.2.7\typst.toml", "tools\typst\packages\local\mitex\0.2.7\.NOTLIGHT_MITEX_PACKAGE_INFO.json")) {
        if (-not (Test-Path -LiteralPath (Join-Path $Root $relative) -PathType Leaf)) { throw "Bundled file missing: $relative. Extract the complete release ZIP again." }
    }
    $qpdf = Join-Path $Root "tools\qpdf\windows\bin\qpdf.exe"
    if (-not (Test-NotLightPinnedFile $qpdf) -or -not (Test-NotLightPinnedFile (Join-Path $Root 'tools\qpdf\windows\bin\qpdf30.dll'))) { throw 'Bundled qpdf hash mismatch. Extract the complete verified ZIP again.' }
    try {
        $qpdfProcess = Invoke-NotLightNative $qpdf @("--version")
    } catch {
        throw "qpdf could not start: $($_.Exception.Message). Install Microsoft Visual C++ Redistributable x64 from https://aka.ms/vc14/vc_redist.x64.exe and retry."
    }
    if ($qpdfProcess.ExitCode -ne 0) { throw "qpdf could not start. Install Microsoft Visual C++ Redistributable x64 from https://aka.ms/vc14/vc_redist.x64.exe and retry." }
    Remove-Item -LiteralPath $Marker -Force -ErrorAction SilentlyContinue
    # EIRTeam.FFmpeg v1.1.4 official release asset.
    if (Test-NotLightEir $Root -Exported) {
        Write-Host "Reusing EIRTeam.FFmpeg (SHA-256 verified)."
    } else {
        $EirUrl = "https://github.com/EIRTeam/EIRTeam.FFmpeg/releases/download/autobuild-2025-11-12-13-44/eirteam-ffmpeg-1.1.4.zip"
        $EirSha = "1a8dbc4d7524172ca72517dac4ffb24965025c2f19067882be35376b75bc107c"
        $EirZip = Join-Path $Temp "eirteam-ffmpeg-1.1.4.zip"
        $EirExtract = Join-Path $Temp "eirteam"

        Get-VerifiedArchive -Url $EirUrl -ExpectedSha256 $EirSha -Destination $EirZip
        Expand-Archive -LiteralPath $EirZip -DestinationPath $EirExtract -Force

        $EirRuntimeSource = Join-Path $EirExtract "addons\ffmpeg\win64"
        $EirRuntimeFiles = @(
            "libgdffmpeg.windows.template_release.x86_64.dll",
            "avcodec-60.dll",
            "avfilter-9.dll",
            "avformat-60.dll",
            "avutil-58.dll",
            "swresample-4.dll",
            "swscale-7.dll"
        )

        foreach ($Name in $EirRuntimeFiles) {
            $Source = Join-Path $EirRuntimeSource $Name
            if (-not (Test-Path -LiteralPath $Source -PathType Leaf)) {
                throw "EIRTeam.FFmpeg archive is missing required Windows runtime: $Name"
            }
            Copy-Item -LiteralPath $Source -Destination (Join-Path $Root $Name) -Force
        }
        Write-Host "EIRTeam.FFmpeg v1.1.4 runtime installed."
    }


    # Gyan FFmpeg 8.1.2 Essentials CLI, using the versioned GitHub release mirror.
    if (Test-NotLightFfmpeg $Root) {
        Write-Host "Reusing FFmpeg CLI."
    } else {
        $FfmpegUrl = "https://github.com/GyanD/codexffmpeg/releases/download/8.1.2/ffmpeg-8.1.2-essentials_build.zip"
        $FfmpegSha = "db580001caa24ac104c8cb856cd113a87b0a443f7bdf47d8c12b1d740584a2ec"
        $FfmpegZip = Join-Path $Temp "ffmpeg-8.1.2-essentials_build.zip"
        $FfmpegExtract = Join-Path $Temp "ffmpeg-cli"

        Get-VerifiedArchive -Url $FfmpegUrl -ExpectedSha256 $FfmpegSha -Destination $FfmpegZip
        Expand-Archive -LiteralPath $FfmpegZip -DestinationPath $FfmpegExtract -Force

        $FfmpegExe = Get-ChildItem -LiteralPath $FfmpegExtract -Filter "ffmpeg.exe" -File -Recurse | Select-Object -First 1
        $FfprobeExe = Get-ChildItem -LiteralPath $FfmpegExtract -Filter "ffprobe.exe" -File -Recurse | Select-Object -First 1
        if ($null -eq $FfmpegExe -or $null -eq $FfprobeExe) {
            throw "Pinned FFmpeg archive does not contain ffmpeg.exe and ffprobe.exe."
        }

        $FfmpegBin = Join-Path $Root "tools\ffmpeg\windows\bin"
        New-Item -ItemType Directory -Force -Path $FfmpegBin | Out-Null
        Copy-Item -LiteralPath $FfmpegExe.FullName -Destination (Join-Path $FfmpegBin "ffmpeg.exe") -Force
        Copy-Item -LiteralPath $FfprobeExe.FullName -Destination (Join-Path $FfmpegBin "ffprobe.exe") -Force
        Write-Host "FFmpeg CLI 8.1.2 installed."
    }


    # Poppler 26.02.0 provider bundle. Keep only NotLight's audited closure.
    if ((Test-PopplerHashes) -and (Test-NotLightPoppler $Root)) {
        Write-Host "Reusing Poppler."
    } else {
        $PopplerUrl = "https://github.com/oschwartz10612/poppler-windows/releases/download/v26.02.0-0/Release-26.02.0-0.zip"
        $PopplerSha = "993e4a94376ed712fafc7058d724ea0b943d118bbd2305cd9ed55174eb85cda5"
        $PopplerZip = Join-Path $Temp "Release-26.02.0-0.zip"
        $PopplerExtract = Join-Path $Temp "poppler"

        Get-VerifiedArchive -Url $PopplerUrl -ExpectedSha256 $PopplerSha -Destination $PopplerZip
        Expand-Archive -LiteralPath $PopplerZip -DestinationPath $PopplerExtract -Force

        $ProviderRoot = Join-Path $PopplerExtract "poppler-26.02.0"
        $ProviderBin = Join-Path $ProviderRoot "Library\bin"
        $ProviderShare = Join-Path $ProviderRoot "share\poppler"

        $TargetRoot = Join-Path $Root "tools\poppler\windows"
        $TargetBin = Join-Path $TargetRoot "Library\bin"
        $TargetShare = Join-Path $TargetRoot "share\poppler"

        $RequiredPoppler = @(
            "pdfinfo.exe",
            "pdftoppm.exe",
            "poppler.dll",
            "freetype.dll",
            "zlib.dll",
            "jpeg8.dll",
            "libcurl.dll",
            "libssh2.dll",
            "libcrypto-3-x64.dll",
            "openjp2.dll",
            "lcms2.dll",
            "libpng16.dll",
            "tiff.dll",
            "deflate.dll",
            "Lerc.dll",
            "liblzma.dll",
            "zstd.dll"
        )

        if (Test-Path -LiteralPath $TargetRoot) {
            Remove-Item -LiteralPath $TargetRoot -Recurse -Force
        }
        New-Item -ItemType Directory -Force -Path $TargetBin | Out-Null

        foreach ($Name in $RequiredPoppler) {
            $Source = Join-Path $ProviderBin $Name
            if (-not (Test-Path -LiteralPath $Source -PathType Leaf)) {
                throw "Poppler archive is missing required runtime file: $Name"
            }
            Copy-Item -LiteralPath $Source -Destination (Join-Path $TargetBin $Name) -Force
        }

        if (-not (Test-Path -LiteralPath $ProviderShare -PathType Container)) {
            throw "Poppler data directory is missing."
        }
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $TargetShare) | Out-Null
        Copy-Item -LiteralPath $ProviderShare -Destination $TargetShare -Recurse -Force
        # The provider ZIP lacks COPYING.gpl3. Use the same licensed copy
        # and per-file manifest as the source installer.
        Copy-Item -LiteralPath (Join-Path $Root 'THIRD_PARTY_LICENSES\Poppler-Data-GPL-3.0.txt') -Destination (Join-Path $TargetShare 'COPYING.gpl3') -Force
        if (-not (Test-PopplerHashes)) { throw 'Installed Poppler files do not match the pinned manifest.' }
        Write-Host "Poppler 26.02.0-0 runtime installed."
    }


    # Typst 0.15.1. MiTeX 0.2.7 is already bundled as source/package data.
    if (Test-NotLightTypst $Root) {
        Write-Host "Reusing Typst."
    } else {
        $TypstUrl = "https://github.com/typst/typst/releases/download/v0.15.1/typst-x86_64-pc-windows-msvc.zip"
        $TypstSha = "19ce3551153c2fe7ee9fa2f95208310c8f4d3209fedb699e0333faf8913f6736"
        $TypstZip = Join-Path $Temp "typst-x86_64-pc-windows-msvc.zip"
        $TypstExtract = Join-Path $Temp "typst"

        Get-VerifiedArchive -Url $TypstUrl -ExpectedSha256 $TypstSha -Destination $TypstZip
        Expand-Archive -LiteralPath $TypstZip -DestinationPath $TypstExtract -Force

        $TypstExe = Get-ChildItem -LiteralPath $TypstExtract -Filter "typst.exe" -File -Recurse | Select-Object -First 1
        if ($null -eq $TypstExe) {
            throw "Pinned Typst archive does not contain typst.exe."
        }

        $TypstTarget = Join-Path $Root "tools\typst\windows\typst.exe"
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $TypstTarget) | Out-Null
        Copy-Item -LiteralPath $TypstExe.FullName -Destination $TypstTarget -Force
        Write-Host "Typst 0.15.1 installed."
    }


    # Recognition is optional: Settings > Additional features.

    # Structured Math Compute is deliberately isolated from Formula OCR. It uses
    # a separate CPython 3.13.15 embeddable runtime with pinned SymPy 1.14.0 and
    # mpmath 1.3.0; no PATH/system Python is consulted.
    $ComputeInstaller = Join-Path $Root "tools\python_compute\windows\INSTALL_RUNTIME.ps1"
    if (-not (Test-Path -LiteralPath $ComputeInstaller -PathType Leaf)) {
        throw "Python Compute Runtime installer is missing: $ComputeInstaller"
    }
    # Isolate installer environment variables from the bootstrap and OCR.
    & "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $ComputeInstaller
    if ($LASTEXITCODE -ne 0) { throw "Python Compute Runtime setup failed." }
    Write-Host "Python Compute Runtime installed: CPython 3.13.15 + SymPy 1.14.0 + mpmath 1.3.0."


    if (-not (Test-RuntimeReady)) {
        $Missing = @(
            foreach ($Relative in $RequiredFiles) {
                if (-not (Test-Path -LiteralPath (Join-Path $Root $Relative) -PathType Leaf)) {
                    $Relative
                }
            }
        )
        throw "Runtime verification failed. Missing files (if any): $($Missing -join ', ')"
    }

    $State = [ordered]@{
        schema = "notlight.windows-runtime-bootstrap"
        schema_version = 8
        installed_utc = [DateTime]::UtcNow.ToString("o")
        eirteam_ffmpeg = "1.1.4"
        ffmpeg_cli = "8.1.2 essentials"
        poppler = "26.02.0-0"
        typst = "0.15.1"
        python_compute = "CPython 3.13.15 embeddable + SymPy 1.14.0 + mpmath 1.3.0"
    }
    $State | ConvertTo-Json | Set-Content -LiteralPath $Marker -Encoding UTF8

    Write-Host ""
    Write-Host "Setup complete. NotLight is ready to start."
    exit 0
}
catch {
    Write-Host ""
    Write-Host "NotLight could not finish first-run setup." -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
    Write-Host ""
    Write-Host $_.ScriptStackTrace
    Write-Host "Correct the error above, then run START_NOTLIGHT.bat again."
    exit 1
}
finally {
    if (Test-Path -LiteralPath $Temp) {
        Remove-Item -LiteralPath $Temp -Recurse -Force -ErrorAction SilentlyContinue
    }
}
