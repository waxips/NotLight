param(
    [string]$ProjectRoot = "", [switch]$Force, [switch]$Offline, [switch]$AllowLocalPoppler
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
Set-StrictMode -Version Latest

if ($PSVersionTable.PSVersion.Major -lt 6) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
}

$Version = "26.02.0-0"
$PopplerVersion = "26.02.0"
$ArchiveUrl = "https://github.com/oschwartz10612/poppler-windows/releases/download/v26.02.0-0/Release-26.02.0-0.zip"
$ExpectedSha256 = "993e4a94376ed712fafc7058d724ea0b943d118bbd2305cd9ed55174eb85cda5"

if ([string]::IsNullOrWhiteSpace($ProjectRoot)) {
    $ProjectRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
} else {
    $ProjectRoot = (Resolve-Path $ProjectRoot).Path
}

$TargetRoot = Join-Path $ProjectRoot "tools\poppler\windows"
$TargetBin = Join-Path $TargetRoot "Library\bin"
$TargetShare = Join-Path $TargetRoot "share\poppler"
$PopplerRoot = Join-Path $ProjectRoot "tools\poppler"
$HashesPath = Join-Path $PopplerRoot "RUNTIME_SHA256SUMS.txt"
$Gpl3Path = Join-Path $ProjectRoot "THIRD_PARTY_LICENSES\Poppler-Data-GPL-3.0.txt"

$RequiredBinFiles = @(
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


. (Join-Path $ProjectRoot 'tools\windows_runtime_reuse.ps1')
$Fixture = Join-Path $ProjectRoot 'tools\fixtures\export_runtime_smoke.pdf'
$LicenseSources = @{
    'share\poppler\COPYING' = Join-Path $ProjectRoot 'THIRD_PARTY_LICENSES\Poppler-Data-COPYING.txt'
    'share\poppler\COPYING.adobe' = Join-Path $ProjectRoot 'THIRD_PARTY_LICENSES\Poppler-Data-Adobe.txt'
    'share\poppler\COPYING.gpl2' = Join-Path $ProjectRoot 'THIRD_PARTY_LICENSES\Poppler-GPL-2.0.txt'
    'share\poppler\COPYING.gpl3' = $Gpl3Path
}
$LocalMarker = Join-Path $TargetRoot '.notlight-local-poppler'
$Temp = Join-Path $ProjectRoot ("notlight-poppler-" + [Guid]::NewGuid().ToString("N"))
$Zip = Join-Path $Temp "Release-$Version.zip"
$Extract = Join-Path $Temp 'extract'

# Validate against the committed manifest; never regenerate it from an unknown local runtime.
$ExpectedFiles = @{}
foreach ($line in (Get-Content -LiteralPath $HashesPath)) {
    if ($line -notmatch '^([a-fA-F0-9]{64})  windows/(.+)$') { throw "Invalid pinned Poppler manifest line: $line" }
    $ExpectedFiles[$Matches[2].Replace('/','\')] = $Matches[1]
}
foreach ($name in $RequiredBinFiles) {
    if (-not $ExpectedFiles.ContainsKey("Library\bin\$name")) { throw "Pinned manifest missing $name" }
}
function Get-PopplerMismatch([string]$Base) {
    foreach ($relative in ($ExpectedFiles.Keys | Sort-Object)) {
        $path = Join-Path $Base $relative
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { "Missing: $path" }
        elseif ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne $ExpectedFiles[$relative]) { "SHA-256 mismatch: $path" }
    }
}
function Test-PopplerSmoke([string]$Base) {
    $bin = Join-Path $Base 'Library\bin'
    foreach ($name in @('pdfinfo.exe','pdftoppm.exe')) {
        if (-not (Test-Path -LiteralPath (Join-Path $bin $name) -PathType Leaf)) { Write-Host "Missing $bin\$name"; return $false }
    }
    if (-not (Test-Path -LiteralPath (Join-Path $Base 'share\poppler\COPYING') -PathType Leaf)) { Write-Host "Missing Poppler data/COPYING under $Base"; return $false }
    try {
        $info = Invoke-NotLightNative (Join-Path $bin 'pdfinfo.exe') @('-v')
        $ppm = Invoke-NotLightNative (Join-Path $bin 'pdftoppm.exe') @('-v')
        Write-Host "Poppler candidate: $Base"
        Write-Host "pdfinfo version probe (exit $($info.ExitCode)): $($info.Output)"
        Write-Host "pdftoppm version probe (exit $($ppm.ExitCode)): $($ppm.Output)"
        if ($info.ExitCode -ne 0 -or $ppm.ExitCode -ne 0 -or $info.Output -notmatch '(?im)pdfinfo version\s+[0-9]+' -or $ppm.Output -notmatch '(?im)pdftoppm version\s+[0-9]+') { Write-Warning 'Poppler version probe failed; see exit codes above.'; return $false }
        $pageInfo = Invoke-NotLightNative (Join-Path $bin 'pdfinfo.exe') @($Fixture)
        if ($pageInfo.ExitCode -ne 0 -or $pageInfo.Output -notmatch '(?im)^Pages:\s+1\s*$') { Write-Warning "Poppler pdfinfo smoke failed: $($pageInfo.Output)"; return $false }
        $page = Join-Path $Temp ([Guid]::NewGuid().ToString('N'))
        $render = Invoke-NotLightNative (Join-Path $bin 'pdftoppm.exe') @('-q','-f','1','-l','1','-singlefile','-png','-scale-to','256',$Fixture,$page)
        if ($render.ExitCode -ne 0 -or -not (Test-Path -LiteralPath "$page.png" -PathType Leaf) -or (Get-Item -LiteralPath "$page.png").Length -lt 8) { Write-Warning "Poppler render smoke failed: $($render.Output)"; return $false }
        $signature = [IO.File]::ReadAllBytes("$page.png")[0..7]
        if ([BitConverter]::ToString($signature) -ne '89-50-4E-47-0D-0A-1A-0A') { Write-Warning 'Poppler did not produce a valid PNG signature.'; return $false }
        return $true
    } catch { Write-Warning "Poppler smoke failed: $_"; return $false }
}
function Get-PopplerCandidates {
    $TargetRoot
    $scopes = @($PopplerRoot,(Join-Path $ProjectRoot 'tools\runtimes\poppler'),(Join-Path $ProjectRoot 'dist\tools\poppler'))
    $scopes += @(Get-ChildItem -LiteralPath $ProjectRoot -Directory -Filter 'poppler*' | ForEach-Object { $_.FullName })
    foreach ($scope in $scopes) {
        if (-not (Test-Path -LiteralPath $scope -PathType Container)) { continue }
        foreach ($exe in (Get-ChildItem -LiteralPath $scope -File -Recurse -Filter 'pdfinfo.exe' -ErrorAction SilentlyContinue)) {
            $bin = $exe.DirectoryName
            $lib = Split-Path -Parent $bin
            $base = if ((Split-Path -Leaf $bin) -eq 'bin' -and (Split-Path -Leaf $lib) -eq 'Library') { Split-Path -Parent $lib } elseif ((Split-Path -Leaf $bin) -eq 'bin') { $lib } else { $bin }
            if ($bin -eq (Join-Path $base 'Library\bin') -and (Test-Path -LiteralPath (Join-Path $base 'share\poppler') -PathType Container)) { $base; continue }
            $share = @((Join-Path $base 'share\poppler'),(Join-Path $base 'Library\share\poppler')) | Where-Object { Test-Path -LiteralPath $_ -PathType Container } | Select-Object -First 1
            if ($share) {
                $stage = Join-Path $Temp ('normalize-' + [Guid]::NewGuid().ToString('N'))
                New-Item -ItemType Directory -Force -Path (Join-Path $stage 'Library'),(Join-Path $stage 'share') | Out-Null
                if ($bin -eq $base) {
                    $stageBin = Join-Path $stage 'Library\bin'
                    New-Item -ItemType Directory -Force -Path $stageBin | Out-Null
                    Get-ChildItem -LiteralPath $bin -File | Where-Object { $_.Extension -in @('.exe','.dll') } | ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $stageBin }
                } else { Copy-Item -LiteralPath $bin -Destination (Join-Path $stage 'Library\bin') -Recurse }
                Copy-Item -LiteralPath $share -Destination (Join-Path $stage 'share\poppler') -Recurse
                Write-Host "Testing normalized Poppler layout from: $base"
                $stage
            } else { Write-Host "Found $($exe.FullName), but could not find its share\poppler data directory." }
        }
    }
}
function Install-PopplerStage([string]$Stage) {
    # Preserve the old installation, including any nested archives, if we need to replace it.
    $backup = $null
    if (Test-Path -LiteralPath $TargetRoot) {
        $backup = Join-Path $PopplerRoot ('.notlight-backup-' + [Guid]::NewGuid().ToString('N'))
        Move-Item -LiteralPath $TargetRoot -Destination $backup
    }
    try { Move-Item -LiteralPath $Stage -Destination $TargetRoot }
    catch {
        if ($backup -and -not (Test-Path -LiteralPath $TargetRoot)) { Move-Item -LiteralPath $backup -Destination $TargetRoot }
        throw
    }
    if ($backup) { Write-Host "Previous Poppler kept at: $backup" }
}
function New-PinnedStage([string]$Base) {
    $stage = Join-Path $Temp ('stage-' + [Guid]::NewGuid().ToString('N'))
    $sources = @{}
    foreach ($relative in ($ExpectedFiles.Keys | Sort-Object)) {
        $source = Join-Path $Base $relative
        if ($LicenseSources.ContainsKey($relative) -and -not (Test-Path -LiteralPath $source -PathType Leaf)) { $source = $LicenseSources[$relative] }
        if (-not (Test-Path -LiteralPath $source -PathType Leaf) -or (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash -ne $ExpectedFiles[$relative]) { return $null }
        $sources[$relative] = $source
    }
    foreach ($relative in ($sources.Keys | Sort-Object)) {
        $source = $sources[$relative]
        $dest = Join-Path $stage $relative
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dest) | Out-Null
        Copy-Item -LiteralPath $source -Destination $dest
    }
    return $stage
}
try {
    New-Item -ItemType Directory -Force -Path $Temp,$Extract | Out-Null
    if (-not $Force -and (Test-Path -LiteralPath (Join-Path $TargetRoot 'share\poppler') -PathType Container)) {
        foreach ($relative in $LicenseSources.Keys) {
            $target = Join-Path $TargetRoot $relative
            $source = $LicenseSources[$relative]
            if (-not (Test-Path -LiteralPath $target -PathType Leaf) -and (Test-Path -LiteralPath $source -PathType Leaf) -and (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash -eq $ExpectedFiles[$relative]) {
                Copy-Item -LiteralPath $source -Destination $target
                Write-Host "Restored missing Poppler license: $relative"
            }
        }
    }
    $mismatch = @(Get-PopplerMismatch $TargetRoot)
    if (-not $Force -and $mismatch.Count -eq 0 -and (Test-PopplerSmoke $TargetRoot)) {
        Remove-Item -LiteralPath $LocalMarker -Force -ErrorAction SilentlyContinue
        Write-Host 'Reusing Poppler (SHA-256 verified and PDF smoke passed).'; return
    }
    $candidates = @($TargetRoot)
    if (-not $Force) {
        $candidates = @(Get-PopplerCandidates | Select-Object -Unique)
        Write-Host "Pinned Poppler check: $($mismatch.Count) missing or mismatched files. First 8:"
        $mismatch | Select-Object -First 8 | ForEach-Object { Write-Host "  $_" }
        foreach ($base in $candidates) {
            if (-not (Test-Path -LiteralPath (Join-Path $base 'Library\bin\pdfinfo.exe') -PathType Leaf)) { continue }
            $stage = New-PinnedStage $base
            if ($stage -and (Test-PopplerSmoke $stage)) { Install-PopplerStage $stage; Write-Host "Adopted verified Poppler: $base"; return }
        }
        if ($AllowLocalPoppler) {
            foreach ($base in $candidates) {
                # Recover missing exact license copies in a staged normalized candidate, never rewrite an existing license.
                if ($base.StartsWith($Temp, [StringComparison]::OrdinalIgnoreCase) -and (Test-Path -LiteralPath (Join-Path $base 'share\poppler') -PathType Container)) {
                    foreach ($relative in $LicenseSources.Keys) {
                        $target = Join-Path $base $relative
                        if (-not (Test-Path -LiteralPath $target -PathType Leaf)) { Copy-Item -LiteralPath $LicenseSources[$relative] -Destination $target }
                    }
                }
                if (-not (Test-PopplerSmoke $base)) { continue }
                if ($base -ne $TargetRoot) {
                    $stage = Join-Path $Temp 'local-stage'
                    New-Item -ItemType Directory -Force -Path (Join-Path $stage 'Library'),(Join-Path $stage 'share') | Out-Null
                    Copy-Item -LiteralPath (Join-Path $base 'Library\bin') -Destination (Join-Path $stage 'Library\bin') -Recurse
                    Copy-Item -LiteralPath (Join-Path $base 'share\poppler') -Destination (Join-Path $stage 'share\poppler') -Recurse
                    if (-not (Test-PopplerSmoke $stage)) { throw "Copied local Poppler failed smoke test: $base" }
                    Install-PopplerStage $stage
                }
                Set-Content -LiteralPath $LocalMarker -Value 'Local Poppler passed PDF smoke tests; pinned provenance not established. Not for public distribution.' -Encoding ASCII
                Write-Warning "Reusing functional local Poppler (not verified against pinned hashes): $base. Public packaging requires a pinned build."
                return
            }
        }
    }
    $local = Find-NotLightArchive $ProjectRoot (Split-Path -Leaf $Zip) $ExpectedSha256
    if ($local) { Write-Host "Using verified local Poppler archive: $local"; Copy-Item -LiteralPath $local -Destination $Zip }
    elseif ($Offline) { throw "Offline: no usable Poppler installation or verified archive. Searched: $($candidates -join '; '). Expected Release-$Version.zip under tools\poppler or tools\downloads. See candidate diagnostics above." }
    else { Write-Host "Downloading pinned Poppler $Version..."; Invoke-WebRequest -UseBasicParsing -Uri $ArchiveUrl -OutFile $Zip }
    if ((Get-FileHash -Algorithm SHA256 -LiteralPath $Zip).Hash -ne $ExpectedSha256) { throw "Poppler archive SHA-256 mismatch: $Zip" }
    if (-not $local) {
        $cache = Join-Path $ProjectRoot 'tools\downloads'
        New-Item -ItemType Directory -Force -Path $cache | Out-Null
        Copy-Item -LiteralPath $Zip -Destination (Join-Path $cache (Split-Path -Leaf $Zip)) -Force
    }
    Expand-Archive -LiteralPath $Zip -DestinationPath $Extract -Force
    $stage = New-PinnedStage (Join-Path $Extract "poppler-$PopplerVersion")
    if (-not $stage) { throw 'Verified Poppler archive contents do not match the committed runtime manifest.' }
    if (-not (Test-PopplerSmoke $stage)) { throw 'Pinned Poppler failed PDF smoke tests. Previous runtime was not replaced.' }
    Install-PopplerStage $stage
    Write-Host 'Pinned Poppler installed and verified.'
} finally { Remove-Item -LiteralPath $Temp -Recurse -Force -ErrorAction SilentlyContinue }
