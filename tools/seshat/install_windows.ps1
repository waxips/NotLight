param(
    [string]$InstallRoot = "",
    [string]$ToolchainRoot = "",
    [string]$Revision = "84c677cf3b916646ea122003236b5ca96039ff2a",
    [switch]$Force,
    [switch]$AcceptToolchainInstall,
    [switch]$KeepToolchain,
    [switch]$Offline
)

$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

# MSYS2 tools emit UTF-8. Keep PowerShell 5.x from decoding native stderr using
# a legacy OEM code page, which otherwise turns useful diagnostics into mojibake.
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
try {
    $OutputEncoding = $Utf8NoBom
    [Console]::OutputEncoding = $Utf8NoBom
} catch {
    # Non-interactive hosts may not expose a mutable console encoding. The
    # installer still forces a C.UTF-8 locale inside MSYS2 below.
}

if ($PSVersionTable.PSVersion.Major -lt 6) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
}

$ProjectRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\.."))
$InstallLogPath = Join-Path $ProjectRoot "tools\seshat\install-latest.log"

function Write-InstallerLog([string]$Text) {
    try {
        $timestamp = [DateTime]::UtcNow.ToString("o")
        [System.IO.File]::AppendAllText($InstallLogPath, "[$timestamp] $Text`n", $Utf8NoBom)
    }
    catch {
        # Diagnostics must never be able to break the installer itself.
    }
}

try {
    [System.IO.File]::WriteAllText(
        $InstallLogPath,
        "NotLight Seshat installer log - $([DateTime]::UtcNow.ToString('o'))`nProjectRoot: $ProjectRoot`n",
        $Utf8NoBom
    )
} catch { }

function Test-Whitespace([string]$Value) {
    return $Value -match '\s'
}

function Invoke-Native([string]$Executable, [string[]]$Arguments) {
    $savedPreference = $ErrorActionPreference
    try {
        $ErrorActionPreference = "Continue"
        $output = @(& $Executable @Arguments 2>&1)
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $savedPreference
    }
    return [pscustomobject]@{
        ExitCode = $exitCode
        Output = (($output | Out-String).Trim())
    }
}

function Get-InstallerOutputTail([string]$Text, [int]$MaxLines = 80) {
    if ([string]::IsNullOrWhiteSpace($Text)) {
        return ""
    }
    $lines = @($Text -split "`r?`n")
    if ($lines.Count -le $MaxLines) {
        return ($lines -join "`n")
    }
    return (($lines[($lines.Count - $MaxLines)..($lines.Count - 1)]) -join "`n")
}

function Get-InstallerErrorSummary([string]$Text, [int]$MaxLines = 24) {
    if ([string]::IsNullOrWhiteSpace($Text)) {
        return ""
    }

    $errors = @($Text -split "`r?`n" | Where-Object {
        $_ -match '(?i)(fatal error:|error:|undefined reference|collect2:|make(?:\[[0-9]+\])?: \*\*\*)'
    })
    if ($errors.Count -eq 0) {
        return ""
    }
    if ($errors.Count -gt $MaxLines) {
        $errors = $errors[0..($MaxLines - 1)]
    }
    return ($errors -join "`n")
}

function Get-MsysBash([string]$Root) {
    $candidate = Join-Path $Root "usr\bin\bash.exe"
    if (Test-Path -LiteralPath $candidate -PathType Leaf) {
        return (Resolve-Path -LiteralPath $candidate).Path
    }
    return ""
}

function Get-MsysLauncher([string]$Root) {
    $candidate = Join-Path $Root "msys2_shell.cmd"
    if (Test-Path -LiteralPath $candidate -PathType Leaf) {
        return (Resolve-Path -LiteralPath $candidate).Path
    }
    return ""
}

function Initialize-MsysWindowsEtc([string]$Root) {
    # The MSYS2 first-run profile normally copies these four small Windows
    # networking files into /etc. In a project-local archive extracted on a
    # non-system drive, some launch paths can leave the post-install script
    # holding a literal C:\Windows\... path that GNU cp cannot resolve.
    # Seed the exact files with native PowerShell before the first login shell.
    # This is equivalent to MSYS2's own initialization, reads only a few KB from
    # Windows, and prevents that drive/path conversion from being a build risk.
    $systemRoot = [string]$env:SystemRoot
    if ([string]::IsNullOrWhiteSpace($systemRoot)) {
        $systemRoot = [string]$env:WINDIR
    }
    if ([string]::IsNullOrWhiteSpace($systemRoot)) {
        throw "Windows SystemRoot/WINDIR is unavailable; cannot initialize the project-local MSYS2 /etc files safely."
    }

    $windowsEtc = Join-Path $systemRoot "System32\drivers\etc"
    $msysEtc = Join-Path $Root "etc"
    New-Item -ItemType Directory -Force -Path $msysEtc | Out-Null

    foreach ($name in @("hosts", "protocol", "services", "networks")) {
        $targetName = if ($name -eq "protocol") { "protocols" } else { $name }
        $target = Join-Path $msysEtc $targetName
        if (Test-Path -LiteralPath $target -PathType Leaf) {
            continue
        }

        $source = Join-Path $windowsEtc $name
        if (Test-Path -LiteralPath $source -PathType Leaf) {
            [System.IO.File]::Copy($source, $target, $false)
        } else {
            # These files exist on normal Windows installations. If an unusual
            # system omits one, create a harmless placeholder so MSYS2 does not
            # retry the fragile Windows-path copy during its post-install pass.
            [System.IO.File]::WriteAllText(
                $target,
                "# Created by the NotLight project-local MSYS2 bootstrap because the Windows source file was unavailable.`n",
                $Utf8NoBom
            )
            Write-Warning "Windows networking file was not found: $source. Created a minimal MSYS2 /etc/$targetName placeholder."
        }
    }
}


function New-SeshatLegacyCompatibilityInclude([string]$Root) {
    # The pinned 2014 online feature code includes the legacy POSIX <values.h>
    # header for integer limits and FLT_MIN. Modern MinGW-w64 no longer ships
    # that header, so expose a build-only shim before system include paths. This
    # keeps the compatibility concern outside the recognition implementation.
    New-Item -ItemType Directory -Force -Path $Root | Out-Null
    $valuesShim = @"
#ifndef NOTLIGHT_SESHAT_LEGACY_VALUES_H
#define NOTLIGHT_SESHAT_LEGACY_VALUES_H
#include <climits>
#include <cfloat>
#endif
"@
    [System.IO.File]::WriteAllText((Join-Path $Root "values.h"), $valuesShim, $Utf8NoBom)
}


function Convert-SeshatSourceForModernGcc([string]$SourceRoot) {
    # The pinned Seshat/RNNLIB sources predate standards-conforming two-phase
    # template lookup in current GCC. Apply only the four narrow compatibility
    # corrections required by the original C++03 implementation. Every shape is
    # counted first so a different upstream revision cannot be patched partially.
    $helpersPath = Join-Path $SourceRoot "rnnlib4seshat\Helpers.hpp"
    $weightsPath = Join-Path $SourceRoot "rnnlib4seshat\WeightContainer.cpp"
    foreach ($requiredPath in @($helpersPath, $weightsPath)) {
        if (-not (Test-Path -LiteralPath $requiredPath -PathType Leaf)) {
            throw "Pinned Seshat source is missing required RNNLIB file: $requiredPath"
        }
    }

    $helpersText = [System.IO.File]::ReadAllText($helpersPath)
    $castMarkerPattern = [regex]'(?m)^//CAST OPERATIONS\r?\n(?=template<class T> static string str\(const T& t\) \{)'
    if ($castMarkerPattern.Matches($helpersText).Count -ne 1) {
        throw "Pinned RNNLIB Helpers.hpp has an unexpected str() boundary. Refusing to patch unknown source."
    }
    $rangeStreamDeclaration = @"
//CAST OPERATIONS
template <class C, class Tr, class R> static basic_ostream<C, Tr>& operator <<(
    basic_ostream<C, Tr>& out, const R& r);
"@
    $rangeStreamDeclaration += "`n"
    $helpersText = $castMarkerPattern.Replace($helpersText, $rangeStreamDeclaration, 1)

    $tupleGetPattern = [regex]'(?<!template )t\.get<([0-9]+)>\(\)'
    $tupleGetCount = $tupleGetPattern.Matches($helpersText).Count
    if ($tupleGetCount -ne 14) {
        throw "Pinned RNNLIB Helpers.hpp has an unexpected dependent tuple get() shape (expected 14 calls, found $tupleGetCount). Refusing to patch unknown source."
    }
    $helpersText = $tupleGetPattern.Replace($helpersText, 't.template get<$1>()')
    if ($tupleGetPattern.IsMatch($helpersText)) {
        throw "Modern-GCC RNNLIB transform left an unqualified dependent tuple get() call."
    }
    [System.IO.File]::WriteAllText($helpersPath, $helpersText, $Utf8NoBom)

    $weightsText = [System.IO.File]::ReadAllText($weightsPath)
    $duplicateDefaultPattern = [regex]'template <class R> void perturb_weights\(R& weights, (?:real_t stdDev|R& stdDevs), bool additive = true\)'
    $duplicateDefaultCount = $duplicateDefaultPattern.Matches($weightsText).Count
    if ($duplicateDefaultCount -ne 2) {
        throw "Pinned RNNLIB WeightContainer.cpp has an unexpected template-default shape (expected 2 definitions, found $duplicateDefaultCount). Refusing to patch unknown source."
    }
    $weightsText = $weightsText.Replace(
        'template <class R> void perturb_weights(R& weights, real_t stdDev, bool additive = true)',
        'template <class R> void perturb_weights(R& weights, real_t stdDev, bool additive)'
    ).Replace(
        'template <class R> void perturb_weights(R& weights, R& stdDevs, bool additive = true)',
        'template <class R> void perturb_weights(R& weights, R& stdDevs, bool additive)'
    )
    if ($duplicateDefaultPattern.IsMatch($weightsText)) {
        throw "Modern-GCC RNNLIB transform left a repeated template default argument."
    }
    [System.IO.File]::WriteAllText($weightsPath, $weightsText, $Utf8NoBom)
}


function Convert-SeshatSourceToNotLightScgInkOnly([string]$SourceRoot) {
    # NotLight always serializes InkExpression as SCGINK. Upstream Seshat uses
    # Xerces-C only for its optional InkML *input* adapter. Keeping that adapter
    # in the Windows runtime forces a 2014 codebase through the current Xerces
    # ABI/header surface even though NotLight never calls it. Remove exactly that
    # unused adapter from the pinned source while leaving recognition, RNNLIB,
    # model/configuration and SCGINK parsing unchanged.
    #
    # This transform is deliberately fail-closed: it only accepts the expected
    # pinned source shape. If upstream source changes, setup stops instead of
    # performing a fuzzy/partial rewrite.
    $samplePath = Join-Path $SourceRoot "sample.cc"
    if (-not (Test-Path -LiteralPath $samplePath -PathType Leaf)) {
        throw "Pinned Seshat source is missing sample.cc."
    }

    $text = [System.IO.File]::ReadAllText($samplePath)
    $xercesIncludes = [regex]::Matches(
        $text,
        '(?m)^[ \t]*#include[ \t]+<xercesc/[^>]+>[ \t]*\r?\n'
    )
    if ($xercesIncludes.Count -ne 12) {
        throw "Pinned Seshat sample.cc has an unexpected Xerces include shape (expected 12 includes, found $($xercesIncludes.Count)). Refusing to patch unknown source."
    }
    $text = [regex]::Replace(
        $text,
        '(?m)^[ \t]*#include[ \t]+<xercesc/[^>]+>[ \t]*\r?\n',
        ''
    )

    $startMarker = 'void Sample::loadInkML(char *str) {'
    $endMarker = 'Sample::~Sample() {'
    $startIndex = $text.IndexOf($startMarker, [StringComparison]::Ordinal)
    if ($startIndex -lt 0) {
        throw "Pinned Seshat sample.cc no longer contains the expected loadInkML() implementation."
    }
    $endIndex = $text.IndexOf($endMarker, $startIndex, [StringComparison]::Ordinal)
    if ($endIndex -lt 0 -or $endIndex -le $startIndex) {
        throw "Pinned Seshat sample.cc no longer has the expected loadInkML()/destructor boundary."
    }
    $nextMethodIndex = $text.IndexOf('void Sample::', $startIndex + $startMarker.Length, [StringComparison]::Ordinal)
    if ($nextMethodIndex -ge 0 -and $nextMethodIndex -lt $endIndex) {
        throw "Pinned Seshat sample.cc contains an unexpected method between loadInkML() and the destructor. Refusing an unsafe source transform."
    }

    $stub = @"
void Sample::loadInkML(char *str) {
    fprintf(stderr, "Error: this NotLight Seshat runtime accepts SCGINK input only: '%s'\n", str);
    exit(2);
}

"@
    $text = $text.Substring(0, $startIndex) + $stub + $text.Substring($endIndex)

    if ($text -match 'xercesc::' -or $text -match '#include[ \t]+<xercesc/') {
        throw "SCGINK-only Seshat transform left an unexpected Xerces reference in sample.cc."
    }
    if ($text.IndexOf('void Sample::loadSCGInk(char *str) {', [StringComparison]::Ordinal) -lt 0) {
        throw "SCGINK-only Seshat transform unexpectedly removed loadSCGInk()."
    }
    [System.IO.File]::WriteAllText($samplePath, $text, $Utf8NoBom)
}

function Format-ByteSize([Int64]$Bytes) {
    if ($Bytes -ge 1GB) {
        return ("{0:N2} GB" -f ($Bytes / 1GB))
    }
    if ($Bytes -ge 1MB) {
        return ("{0:N1} MB" -f ($Bytes / 1MB))
    }
    if ($Bytes -ge 1KB) {
        return ("{0:N1} KB" -f ($Bytes / 1KB))
    }
    return "$Bytes B"
}

function Get-DirectorySizeBytes([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
        return [Int64]0
    }
    $sum = [Int64]0
    Get-ChildItem -LiteralPath $Path -File -Recurse -Force -ErrorAction SilentlyContinue | ForEach-Object {
        $sum += [Int64]$_.Length
    }
    return $sum
}

function Get-FreeSpaceBytes([string]$Path) {
    try {
        $root = [System.IO.Path]::GetPathRoot([System.IO.Path]::GetFullPath($Path))
        if ([string]::IsNullOrWhiteSpace($root)) {
            return [Int64]-1
        }
        return [Int64]([System.IO.DriveInfo]::new($root).AvailableFreeSpace)
    }
    catch {
        return [Int64]-1
    }
}

function Resolve-Msys2BootstrapAsset([hashtable]$Headers) {
    # Do not use /releases/latest here. MSYS2 also publishes a moving
    # nightly_x86_64 release and GitHub can surface that release as "latest".
    # We deliberately select the newest stable YYYY-MM-DD release that actually
    # contains the x86_64 self-extracting base archive.
    try {
        Write-Host "Resolving the newest stable official MSYS2 release..."
        $releasesUri = "https://api.github.com/repos/msys2/msys2-installer/releases?per_page=20"
        $releases = @(Invoke-RestMethod -Headers $Headers -Uri $releasesUri)
        $stable = @($releases | Where-Object {
            -not [bool]$_.draft -and
            ([string]$_.tag_name -match '^\d{4}-\d{2}-\d{2}$')
        } | Sort-Object -Property @{ Expression = { [DateTime]$_.published_at }; Descending = $true })

        foreach ($release in $stable) {
            $assets = @($release.assets)
            $asset = $assets | Where-Object {
                [string]$_.name -match '^msys2-base-x86_64-\d{8}\.sfx\.exe$'
            } | Select-Object -First 1
            if ($null -eq $asset) {
                continue
            }

            $assetName = [string]$asset.name
            $shaAsset = $assets | Where-Object {
                [string]$_.name -eq ($assetName + ".sha256")
            } | Select-Object -First 1

            $sha256Url = ""
            if ($null -ne $shaAsset) {
                $sha256Url = [string]$shaAsset.browser_download_url
            }
            return [pscustomobject]@{
                ReleaseTag = [string]$release.tag_name
                AssetName = $assetName
                AssetUrl = [string]$asset.browser_download_url
                Sha256Url = $sha256Url
                AssetDigest = if ($asset.PSObject.Properties['digest']) { [string]$asset.digest } else { "" }
                Source = "github-stable-release"
            }
        }
    }
    catch {
        Write-Warning "GitHub stable-release discovery failed: $($_.Exception.Message)"
    }

    # Independent official fallback: inspect the MSYS2 distribution index and
    # choose the greatest dated x86_64 SFX archive. This avoids guessing a
    # release tag or depending on GitHub's moving 'latest' semantics.
    try {
        Write-Host "Falling back to the official MSYS2 distribution index..."
        $indexUri = "https://repo.msys2.org/distrib/x86_64/"
        $index = Invoke-WebRequest -UseBasicParsing -Headers $Headers -Uri $indexUri
        $matches = [regex]::Matches(
            [string]$index.Content,
            'msys2-base-x86_64-(?<stamp>\d{8})\.sfx\.exe'
        )
        if ($matches.Count -gt 0) {
            $candidates = @()
            foreach ($match in $matches) {
                $stamp = [string]$match.Groups['stamp'].Value
                $candidates += [pscustomobject]@{
                    Stamp = $stamp
                    Name = "msys2-base-x86_64-$stamp.sfx.exe"
                }
            }
            $chosen = $candidates | Sort-Object -Property Stamp -Descending | Select-Object -First 1
            return [pscustomobject]@{
                ReleaseTag = $chosen.Stamp
                AssetName = $chosen.Name
                AssetUrl = "https://repo.msys2.org/distrib/x86_64/$($chosen.Name)"
                Sha256Url = ""
                Source = "msys2-repo-index"
            }
        }
    }
    catch {
        Write-Warning "MSYS2 distribution-index discovery failed: $($_.Exception.Message)"
    }

    # Last official fallback. The repo server maintains this alias independently
    # of GitHub release-tag redirects.
    return [pscustomobject]@{
        ReleaseTag = "repo-latest"
        AssetName = "msys2-x86_64-latest.sfx.exe"
        AssetUrl = "https://repo.msys2.org/distrib/msys2-x86_64-latest.sfx.exe"
        Sha256Url = ""
        Source = "msys2-repo-latest-alias"
    }
}

function Install-ProjectLocalMsys2([string]$Root, [bool]$AutoAccept) {
    $existingBash = Get-MsysBash $Root
    $existingLauncher = Get-MsysLauncher $Root
    if (-not [string]::IsNullOrWhiteSpace($existingBash) -and
        -not [string]::IsNullOrWhiteSpace($existingLauncher)) {
        if (Test-MsysToolchainHealth $Root) {
            Write-Host "Reusing the existing healthy project-local MSYS2 toolchain: $Root"
            return [pscustomobject]@{
                Root = $Root
                InstalledNow = $false
                ReleaseTag = "existing-local-toolchain"
                AssetUrl = ""
                AssetSha256 = ""
                AssetVerification = "existing-local-toolchain+health-checked"
            }
        }

        $defaultToolchainParent = [System.IO.Path]::GetFullPath((Join-Path $ProjectRoot "tools\toolchains"))
        $candidateRoot = [System.IO.Path]::GetFullPath($Root)
        $isProjectOwned = $candidateRoot.StartsWith(
            $defaultToolchainParent + [System.IO.Path]::DirectorySeparatorChar,
            [System.StringComparison]::OrdinalIgnoreCase
        )
        if ($isProjectOwned) {
            Write-Warning "The installer-owned MSYS2 toolchain exists but failed its health check. Replacing it with a clean official base archive: $Root"
            Remove-Item -LiteralPath $Root -Recurse -Force
        } else {
            throw "A custom MSYS2 toolchain exists at $Root but failed its health check. Repair or remove that custom directory, then rerun the installer."
        }
    }

    if (Test-Path -LiteralPath $Root) {
        $defaultToolchainParent = [System.IO.Path]::GetFullPath((Join-Path $ProjectRoot "tools\toolchains"))
        $candidateRoot = [System.IO.Path]::GetFullPath($Root)
        $isProjectOwned = $candidateRoot.StartsWith(
            $defaultToolchainParent + [System.IO.Path]::DirectorySeparatorChar,
            [System.StringComparison]::OrdinalIgnoreCase
        )
        if ($isProjectOwned) {
            Write-Warning "Removing an incomplete installer-owned MSYS2 toolchain left by an earlier failed setup: $Root"
            Remove-Item -LiteralPath $Root -Recurse -Force
        } else {
            throw "A custom MSYS2 directory exists at $Root but its bash.exe/msys2_shell.cmd bootstrap pair is incomplete. Remove or repair that custom directory, then rerun the installer."
        }
    }

    Write-Host ""
    Write-Host "Seshat upstream ships source code, not an official Windows binary."
    Write-Host "NotLight will download an official MSYS2 x86_64 self-extracting base archive and keep the temporary build toolchain beside this project."
    Write-Host "Nothing is installed through winget and no MSYS2/Seshat payload is intentionally placed on C: by this installer."
    Write-Host "Local toolchain root: $Root"
    Write-Host ""

    if (-not $AutoAccept) {
        $answer = Read-Host "Download the project-local MSYS2 build toolchain now? [Y/n]"
        if (-not [string]::IsNullOrWhiteSpace($answer) -and -not $answer.Trim().StartsWith("y", [System.StringComparison]::OrdinalIgnoreCase)) {
            throw "Project-local MSYS2 setup was declined."
        }
    }

    $toolchainParent = Split-Path -Parent $Root
    New-Item -ItemType Directory -Force -Path $toolchainParent | Out-Null

    $bootstrapRoot = Join-Path $toolchainParent (".msys2-bootstrap-" + [Guid]::NewGuid().ToString("N"))
    $extractRoot = Join-Path $bootstrapRoot "extract"
    $archivePath = Join-Path $bootstrapRoot "msys2-base.sfx.exe"
    $shaPath = Join-Path $bootstrapRoot "msys2-base.sfx.exe.sha256"
    $rootCreated = $false
    New-Item -ItemType Directory -Force -Path $extractRoot | Out-Null

    try {
        $headers = @{ "User-Agent" = "NotLight-Seshat-Installer" }
        $resolvedAsset = Resolve-Msys2BootstrapAsset $headers
        $releaseTag = [string]$resolvedAsset.ReleaseTag
        $assetUrl = [string]$resolvedAsset.AssetUrl
        Write-Host "Selected MSYS2 source: $($resolvedAsset.Source)"
        Write-Host "Selected MSYS2 asset:  $($resolvedAsset.AssetName)"
        Write-Host "Downloading official MSYS2 payload..."
        Invoke-WebRequest -UseBasicParsing -Headers $headers -Uri $assetUrl -OutFile $archivePath
        $assetSha256 = (Get-FileHash -LiteralPath $archivePath -Algorithm SHA256).Hash.ToLowerInvariant()
        $verification = "local-sha256-recorded"

        if (-not [string]::IsNullOrWhiteSpace([string]$resolvedAsset.Sha256Url)) {
            Invoke-WebRequest -UseBasicParsing -Headers $headers -Uri ([string]$resolvedAsset.Sha256Url) -OutFile $shaPath
            $publishedText = [System.IO.File]::ReadAllText($shaPath)
            $publishedMatch = [regex]::Match($publishedText, '(?i)\b[0-9a-f]{64}\b')
            if (-not $publishedMatch.Success) {
                throw "MSYS2 published SHA-256 file did not contain a valid digest."
            }
            $publishedSha256 = $publishedMatch.Value.ToLowerInvariant()
            if ($publishedSha256 -ne $assetSha256) {
                throw "MSYS2 archive SHA-256 mismatch. Expected $publishedSha256, received $assetSha256."
            }
            $verification = "published-sha256-verified"
        }
        elseif ($resolvedAsset.PSObject.Properties['AssetDigest'] -and $resolvedAsset.AssetDigest -match '^sha256:([0-9a-fA-F]{64})$') {
            if ($Matches[1] -ne $assetSha256) { throw 'MSYS2 GitHub asset digest mismatch.' }
            $verification = 'github-asset-sha256-verified'
        }
        else {
            # Current stable MSYS2 SFX releases are Authenticode-signed. Treat a
            # valid signature as extra assurance when a detached SHA asset was
            # not available, but do not make certificate-chain availability a
            # hard requirement for the fallback path.
            try {
                $signature = Get-AuthenticodeSignature -FilePath $archivePath
                if ($signature.Status -eq [System.Management.Automation.SignatureStatus]::Valid) {
                    $verification = "authenticode-valid+local-sha256-recorded"
                }
                elseif ($signature.Status -eq [System.Management.Automation.SignatureStatus]::HashMismatch) {
                    throw "MSYS2 Authenticode signature reports a hash mismatch."
                }
            }
            catch {
                if ($_.Exception.Message -like "*hash mismatch*") {
                    throw
                }
                Write-Warning "Could not validate the optional MSYS2 Authenticode signature: $($_.Exception.Message)"
            }
        }
        if ($AutoAccept -and $verification -eq "local-sha256-recorded") {
            throw "Automatic setup refused an MSYS2 archive without a verified provider hash or valid Authenticode signature. Retry when the official release provider is available."
        }
        Write-Host "MSYS2 archive SHA-256: $assetSha256"
        Write-Host "MSYS2 verification:   $verification"

        $extract = Invoke-Native $archivePath @("-y", "-o$extractRoot")
        if ($extract.ExitCode -ne 0) {
            throw "MSYS2 self-extraction failed with exit code $($extract.ExitCode).`n$($extract.Output)"
        }

        $extractedRoot = Join-Path $extractRoot "msys64"
        $extractedBash = Get-MsysBash $extractedRoot
        $extractedLauncher = Get-MsysLauncher $extractedRoot
        if ([string]::IsNullOrWhiteSpace($extractedBash) -or
            [string]::IsNullOrWhiteSpace($extractedLauncher)) {
            throw "The official MSYS2 archive extracted without the expected msys64\\usr\\bin\\bash.exe + msys2_shell.cmd layout."
        }

        Move-Item -LiteralPath $extractedRoot -Destination $Root
        $rootCreated = $true
        if ([string]::IsNullOrWhiteSpace((Get-MsysBash $Root)) -or
            [string]::IsNullOrWhiteSpace((Get-MsysLauncher $Root))) {
            throw "Project-local MSYS2 was moved into place but its shell bootstrap is incomplete at $Root."
        }

        # Seed the Windows-derived /etc files before MSYS2's first login shell.
        # This directly prevents the observed project-local D:-drive failure
        # where 06-windows-files.post attempted GNU cp on a literal C:\Windows path.
        Initialize-MsysWindowsEtc $Root

        # MSYS2 documents that an unpacked archive becomes functionally equivalent
        # to an installed environment after running a login shell once. Always go
        # through its official launcher so MSYSTEM/terminal/path semantics match a
        # normal UCRT64 shell rather than invoking bash.exe as an ad-hoc bootstrap.
        Invoke-Msys $Root "true" | Out-Null

        return [pscustomobject]@{
            Root = $Root
            InstalledNow = $true
            ReleaseTag = $releaseTag
            AssetUrl = $assetUrl
            AssetSha256 = $assetSha256
            AssetVerification = $verification
        }
    }
    catch {
        if ($rootCreated -and (Test-Path -LiteralPath $Root -PathType Container)) {
            Remove-Item -LiteralPath $Root -Recurse -Force -ErrorAction SilentlyContinue
        }
        throw
    }
    finally {
        if (Test-Path -LiteralPath $bootstrapRoot) {
            Remove-Item -LiteralPath $bootstrapRoot -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

function Invoke-MsysRaw([string]$Root, [string]$Command) {
    # Re-check before every login shell as well. A filesystem/core package
    # update can install new post-install scripts between invocations; keeping
    # these targets present makes their Windows-file step idempotent and safe.
    Initialize-MsysWindowsEtc $Root

    $launcher = Get-MsysLauncher $Root
    if ([string]::IsNullOrWhiteSpace($launcher)) {
        throw "MSYS2 launcher is unavailable at $Root\msys2_shell.cmd."
    }

    # Avoid forcing complex bash snippets through PowerShell -> cmd.exe quoting.
    # Write the command as a UTF-8/LF script inside MSYS2's own /tmp and pass
    # only that simple POSIX path to the official launcher. msys2_shell.cmd then
    # starts a real login UCRT64 shell and bash executes the file.
    $tmpDir = Join-Path $Root "tmp"
    New-Item -ItemType Directory -Force -Path $tmpDir | Out-Null
    $scriptName = ".notlight-command-" + [Guid]::NewGuid().ToString("N") + ".sh"
    $scriptPath = Join-Path $tmpDir $scriptName
    $scriptPosixPath = "/tmp/$scriptName"
    $normalizedCommand = $Command.Replace("`r`n", "`n").Replace("`r", "`n")
    $scriptText = "#!/usr/bin/bash`nset -e`nexport LANG=C.UTF-8`nexport LC_ALL=C.UTF-8`n" + $normalizedCommand + "`n"
    [System.IO.File]::WriteAllText($scriptPath, $scriptText, $Utf8NoBom)

    $previousMsystem = $env:MSYSTEM
    $previousChere = $env:CHERE_INVOKING
    $previousLang = $env:LANG
    $previousLcAll = $env:LC_ALL
    try {
        $env:MSYSTEM = "UCRT64"
        $env:CHERE_INVOKING = "yes"
        $env:LANG = "C.UTF-8"
        $env:LC_ALL = "C.UTF-8"
        Write-InstallerLog "MSYS2 command begin: $Command"
        $result = Invoke-Native $launcher @("-defterm", "-no-start", "-ucrt64", $scriptPosixPath)
        Write-InstallerLog "MSYS2 command exit=$($result.ExitCode): $($result.Output)"
        return $result
    }
    finally {
        if ($null -eq $previousMsystem) { Remove-Item Env:MSYSTEM -ErrorAction SilentlyContinue } else { $env:MSYSTEM = $previousMsystem }
        if ($null -eq $previousChere) { Remove-Item Env:CHERE_INVOKING -ErrorAction SilentlyContinue } else { $env:CHERE_INVOKING = $previousChere }
        if ($null -eq $previousLang) { Remove-Item Env:LANG -ErrorAction SilentlyContinue } else { $env:LANG = $previousLang }
        if ($null -eq $previousLcAll) { Remove-Item Env:LC_ALL -ErrorAction SilentlyContinue } else { $env:LC_ALL = $previousLcAll }
        Remove-Item -LiteralPath $scriptPath -Force -ErrorAction SilentlyContinue
    }
}

function Invoke-Msys([string]$Root, [string]$Command) {
    $result = Invoke-MsysRaw $Root $Command
    if ($result.ExitCode -ne 0) {
        $summary = Get-InstallerErrorSummary $result.Output 24
        $tail = Get-InstallerOutputTail $result.Output 80
        $diagnostic = "MSYS2 command failed with exit code $($result.ExitCode). Full output is in $InstallLogPath."
        if (-not [string]::IsNullOrWhiteSpace($summary)) {
            $diagnostic += "`nFirst compiler/build errors:`n$summary"
        }
        $diagnostic += "`nLast output lines:`n$tail"
        throw $diagnostic
    }
    return $result.Output
}

function Test-MsysToolchainHealth([string]$Root) {
    if ([string]::IsNullOrWhiteSpace((Get-MsysBash $Root)) -or
        [string]::IsNullOrWhiteSpace((Get-MsysLauncher $Root))) {
        return $false
    }

    try {
        $result = Invoke-MsysRaw $Root 'command -v bash >/dev/null && command -v pacman >/dev/null && pacman -Q msys2-runtime bash pacman >/dev/null'
        return $result.ExitCode -eq 0
    }
    catch {
        return $false
    }
}

function Wait-MsysToolchainHealthy([string]$Root, [int]$Attempts = 12) {
    # Updating msys2-runtime intentionally terminates every process that has the
    # old runtime loaded, including the shell/pacman process that initiated the
    # update. Give Windows a short moment to release those processes/files and
    # prove that a brand-new independent shell can start before continuing.
    for ($attempt = 1; $attempt -le $Attempts; $attempt++) {
        Start-Sleep -Milliseconds 750
        if (Test-MsysToolchainHealth $Root) {
            return $true
        }
    }
    return $false
}

function Test-MsysExpectedCoreRestart([string]$Output) {
    if ([string]::IsNullOrWhiteSpace($Output)) {
        return $false
    }
    return (
        $Output -match 'To complete this update all MSYS2 processes' -or
        $Output -match 'all MSYS2 processes including this terminal will be closed'
    )
}

function Update-Msys2System([string]$Root) {
    # MSYS2 is rolling-release and supports full upgrades only. During a core
    # runtime upgrade pacman deliberately kills its own shell; that non-zero
    # native exit is NOT itself an installation failure. Treat it as an expected
    # restart only when the official restart message is present AND a fresh
    # independent shell passes a strict health check afterwards.
    $maxPasses = 4
    for ($pass = 1; $pass -le $maxPasses; $pass++) {
        Write-Host "Updating the project-local MSYS2 system (pass $pass/$maxPasses)..."
        $result = Invoke-MsysRaw $Root 'pacman --noconfirm -Syuu'
        if ($result.ExitCode -eq 0) {
            Write-Host "MSYS2 full system update completed."
            return
        }

        if (-not (Test-MsysExpectedCoreRestart ([string]$result.Output))) {
            throw "MSYS2 full system update failed with exit code $($result.ExitCode).`n$($result.Output)"
        }

        Write-Host "MSYS2 core/runtime update requested the documented shell restart; verifying the new runtime in a fresh shell..."
        if (-not (Wait-MsysToolchainHealthy $Root)) {
            throw "MSYS2 terminated its shell for a core update, but a fresh shell did not become healthy afterwards.`n$($result.Output)"
        }
        Write-Host "Fresh MSYS2 shell is healthy after the core/runtime restart. Continuing the full upgrade."
    }

    throw "MSYS2 still requested a core/runtime restart after $maxPasses update passes. Refusing to continue with an indeterminate toolchain state."
}

if ([string]::IsNullOrWhiteSpace($InstallRoot)) {
    $InstallRoot = Join-Path $ProjectRoot "tools\runtimes\seshat"
}
if ([string]::IsNullOrWhiteSpace($ToolchainRoot)) {
    $ToolchainRoot = Join-Path $ProjectRoot "tools\toolchains\msys64"
}

$InstallRoot = [System.IO.Path]::GetFullPath($InstallRoot)
$ToolchainRoot = [System.IO.Path]::GetFullPath($ToolchainRoot)

if (Test-Whitespace $InstallRoot) {
    throw "Seshat's upstream CONFIG parser cannot reliably represent resource paths containing whitespace. Keep the NotLight/project path and Seshat runtime path free of spaces. Current runtime path: $InstallRoot"
}
if (Test-Whitespace $ToolchainRoot) {
    throw "MSYS2/Seshat build tooling is intentionally kept in a no-space project-local path for reproducible builds. Current toolchain path: $ToolchainRoot"
}

$installParent = Split-Path -Parent $InstallRoot
New-Item -ItemType Directory -Force -Path $installParent | Out-Null
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $ToolchainRoot) | Out-Null

if ((Test-Path -LiteralPath $InstallRoot) -and -not $Force) {
    $marker = Join-Path $InstallRoot '.NOTLIGHT_SESHAT_RUNTIME.json'
    if ((Test-Path -LiteralPath $marker -PathType Leaf) -and (Test-Path -LiteralPath (Join-Path $InstallRoot 'seshat.exe') -PathType Leaf) -and (Test-Path -LiteralPath (Join-Path $InstallRoot 'Config\CONFIG') -PathType Leaf)) {
        $info = Get-Content -LiteralPath $marker -Raw | ConvertFrom-Json
        if ($info.schema -eq 'notlight.seshat-local-runtime' -and $info.schema_version -eq 2 -and $info.requested_revision -eq $Revision) {
            Write-Host "Reusing existing Seshat runtime at $InstallRoot."
            return
        }
    }
    throw "Existing Seshat runtime is incomplete or incompatible at $InstallRoot. Use -Force to repair it deliberately."
}

if ($Offline) { throw "Offline: Seshat requires installation or repair." }

$freeBytes = Get-FreeSpaceBytes $ProjectRoot
$recommendedPeakBytes = [Int64](3GB)
$hardMinimumBytes = [Int64](1GB)
Write-Host ""
Write-Host "Disk usage preflight:"
Write-Host "  Build drive: $([System.IO.Path]::GetPathRoot($ProjectRoot))"
Write-Host "  Recommended free space during the one-time build: about 3 GB"
Write-Host "  The MSYS2 build toolchain is removed automatically after a successful first build unless -KeepToolchain is used."
if ($freeBytes -ge 0) {
    Write-Host "  Currently free on this drive: $(Format-ByteSize $freeBytes)"
    if ($freeBytes -lt $hardMinimumBytes) {
        throw "Less than 1 GB is free on the NotLight drive. The Seshat source build cannot be attempted safely."
    }
    if ($freeBytes -lt $recommendedPeakBytes) {
        Write-Warning "Less than the recommended 3 GB is free. The build may run out of disk space while MSYS2 installs compiler dependencies."
    }
}

# Keep large setup/build temporaries on the same drive as NotLight instead of
# allowing native tools to silently consume the Windows system TEMP on C:.
$localTempRoot = Join-Path $ProjectRoot "tools\.notlight-setup-temp"
New-Item -ItemType Directory -Force -Path $localTempRoot | Out-Null
$previousTemp = $env:TEMP
$previousTmp = $env:TMP
$env:TEMP = $localTempRoot
$env:TMP = $localTempRoot
$msys = $null

try {
    $msys = Install-ProjectLocalMsys2 $ToolchainRoot ([bool]$AcceptToolchainInstall)

    # A failed build keeps a healthy toolchain so the next attempt is fast. If
    # that reused toolchain already has the exact compiler/build packages needed
    # for the SCGINK-only profile, do not mutate a known-good environment again.
    # A freshly bootstrapped or incomplete toolchain still receives the official
    # full MSYS2 update lifecycle before packages are installed.
    $buildPackageProbe = Invoke-MsysRaw $ToolchainRoot 'pacman -Q make bzip2 mingw-w64-ucrt-x86_64-gcc >/dev/null 2>&1'
    $reusePreparedToolchain = (-not [bool]$msys.InstalledNow) -and ($buildPackageProbe.ExitCode -eq 0)
    if ($reusePreparedToolchain) {
        Write-Host ""
        Write-Host "Reusing the existing prepared MSYS2 compiler toolchain without another system upgrade."
    }
    else {
        # MSYS2 is rolling-release and officially supports full upgrades only. A
        # core msys2-runtime update intentionally terminates the initiating shell,
        # so the update helper models that restart explicitly and re-verifies a
        # fresh shell before continuing.
        Write-Host ""
        Update-Msys2System $ToolchainRoot

        Write-Host ""
        Write-Host "Preparing project-local MSYS2 build dependencies..."
        Invoke-Msys $ToolchainRoot 'pacman --needed --noconfirm -S make bzip2 mingw-w64-ucrt-x86_64-gcc' | Out-Null
    }

    $tempRoot = Join-Path $installParent (".seshat-install-" + [Guid]::NewGuid().ToString("N"))
    $sourceZip = Join-Path $tempRoot "seshat-source.zip"
    $boostArchive = Join-Path $tempRoot "boost_1_54_0.tar.bz2"
    $boostExtractRoot = Join-Path $tempRoot "boost"
    $compatIncludeRoot = Join-Path $tempRoot "compat_include"
    $extractRoot = Join-Path $tempRoot "source"
    $stageRoot = Join-Path $installParent (".seshat-stage-" + [Guid]::NewGuid().ToString("N"))
    $backupRoot = Join-Path $installParent (".seshat-backup-" + [Guid]::NewGuid().ToString("N"))
    New-Item -ItemType Directory -Force -Path $tempRoot | Out-Null
    New-Item -ItemType Directory -Force -Path $extractRoot | Out-Null
    New-Item -ItemType Directory -Force -Path $stageRoot | Out-Null

    try {
        $headers = @{ "User-Agent" = "NotLight-Seshat-Installer" }
        $commitApi = "https://api.github.com/repos/falvaro/seshat/commits/$Revision"
        Write-Host "Resolving Seshat revision '$Revision' from the upstream GitHub repository..."
        $commitInfo = Invoke-RestMethod -Headers $headers -Uri $commitApi
        $resolvedRevision = [string]$commitInfo.sha
        if ($resolvedRevision -notmatch '^[0-9a-fA-F]{40}$') {
            throw "GitHub returned an invalid Seshat commit id for revision '$Revision'."
        }

        $archiveUrl = "https://github.com/falvaro/seshat/archive/$resolvedRevision.zip"
        Write-Host "Downloading Seshat source commit $resolvedRevision ..."
        Invoke-WebRequest -UseBasicParsing -Headers $headers -Uri $archiveUrl -OutFile $sourceZip
        $archiveSha256 = (Get-FileHash -LiteralPath $sourceZip -Algorithm SHA256).Hash.ToLowerInvariant()
        Write-Host "Downloaded source SHA-256: $archiveSha256"
        $pinnedRevision = "84c677cf3b916646ea122003236b5ca96039ff2a"
        $pinnedArchiveSha256 = "08d0415aa4a9616e736689f566c7e54cecbe2628ab4541bcadebd0ee8e983f4e"
        if ($resolvedRevision.ToLowerInvariant() -eq $pinnedRevision -and $archiveSha256 -ne $pinnedArchiveSha256) {
            throw "Pinned Seshat source archive SHA-256 mismatch. Expected $pinnedArchiveSha256, got $archiveSha256. Refusing to patch or compile unverified source."
        }

        Expand-Archive -LiteralPath $sourceZip -DestinationPath $extractRoot -Force
        $makefiles = @(Get-ChildItem -LiteralPath $extractRoot -Filter "Makefile" -File -Recurse -Force)
        if ($makefiles.Count -ne 1) {
            throw "Expected exactly one upstream Seshat Makefile, found $($makefiles.Count)."
        }
        $sourceRoot = $makefiles[0].Directory.FullName
        foreach ($required in @("Makefile", "seshat.cc", "online.h", "rnnlib4seshat\Helpers.hpp", "Config\CONFIG", "SampleMathExps\exp.scgink", "LICENSE")) {
            if (-not (Test-Path -LiteralPath (Join-Path $sourceRoot $required) -PathType Leaf)) {
                throw "Downloaded Seshat source is missing expected file: $required"
            }
        }

        Write-Host "Preparing the NotLight SCGINK-only Windows Seshat source profile..."
        Convert-SeshatSourceToNotLightScgInkOnly $sourceRoot
        Write-Host "Applying the fail-closed modern-GCC compatibility patchset to pinned RNNLIB..."
        Convert-SeshatSourceForModernGcc $sourceRoot

        # Seshat/RNNLIB is a 2014-era codebase and upstream explicitly documents
        # Boost as a headers-only dependency. Do not compile it against the rolling
        # 2026 Boost shipped by MSYS2: current Boost.Math requires C++14 while the
        # bundled RNNLIB was written for C++03 and uses unqualified boost::tuple.
        # Reproduce the dependency era instead with the official Boost 1.54.0
        # source archive (2013), verified by its published SHA-256. The archive is
        # build-only and is removed with the temporary directory after setup.
        $boostVersion = "1.54.0"
        $boostArchiveUrl = "https://archives.boost.io/release/1.54.0/source/boost_1_54_0.tar.bz2"
        $boostArchiveSha256Expected = "047e927de336af106a24bceba30069980c191529fd76b8dff8eb9a328b48ae1d"
        Write-Host "Downloading pinned Boost $boostVersion headers from the official Boost archive..."
        Invoke-WebRequest -UseBasicParsing -Uri $boostArchiveUrl -OutFile $boostArchive
        $boostArchiveSha256 = (Get-FileHash -LiteralPath $boostArchive -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($boostArchiveSha256 -ne $boostArchiveSha256Expected) {
            throw "Boost $boostVersion archive SHA-256 mismatch. Expected $boostArchiveSha256Expected, got $boostArchiveSha256. Refusing to build with unverified headers."
        }
        Write-Host "Boost archive SHA-256 verified: $boostArchiveSha256"

        New-Item -ItemType Directory -Force -Path $boostExtractRoot | Out-Null
        $env:NOTLIGHT_BOOST_ARCHIVE = $boostArchive
        $env:NOTLIGHT_BOOST_EXTRACT = $boostExtractRoot
        Invoke-Msys $ToolchainRoot @'
set -euo pipefail
ARCHIVE="$(cygpath -u "$NOTLIGHT_BOOST_ARCHIVE")"
OUT="$(cygpath -u "$NOTLIGHT_BOOST_EXTRACT")"
tar -xjf "$ARCHIVE" -C "$OUT"
'@ | Out-Null
        $boostRoot = Join-Path $boostExtractRoot "boost_1_54_0"
        $boostVersionHeader = Join-Path $boostRoot "boost\version.hpp"
        if (-not (Test-Path -LiteralPath $boostVersionHeader -PathType Leaf)) {
            throw "Pinned Boost $boostVersion extraction did not produce boost/version.hpp."
        }
        New-SeshatLegacyCompatibilityInclude $compatIncludeRoot

        $env:NOTLIGHT_SESHAT_SOURCE = $sourceRoot
        $env:NOTLIGHT_SESHAT_STAGE = $stageRoot
        $env:NOTLIGHT_SESHAT_BOOST_ROOT = $boostRoot
        $env:NOTLIGHT_SESHAT_COMPAT_INCLUDE = $compatIncludeRoot
        $buildCommand = @'
set -euo pipefail
export PATH=/ucrt64/bin:/usr/bin:$PATH
SRC="$(cygpath -u "$NOTLIGHT_SESHAT_SOURCE")"
STAGE="$(cygpath -u "$NOTLIGHT_SESHAT_STAGE")"
BOOST_ROOT="$(cygpath -u "$NOTLIGHT_SESHAT_BOOST_ROOT")"
COMPAT_ROOT="$(cygpath -u "$NOTLIGHT_SESHAT_COMPAT_INCLUDE")"
FLAGS="-O3 -Wno-unused-result -Wno-c++11-extensions -Wno-nonnull -std=gnu++03 -DNOMINMAX -I$COMPAT_ROOT -I$BOOST_ROOT"
cd "$SRC"
echo "Compiler identity:"
g++ --version | sed -n '1p'
printf 'Compiler version: '
g++ -dumpfullversion -dumpversion
echo "Running fast Seshat SCGINK-only compatibility preflight..."
g++ $FLAGS -fsyntax-only online.cc
g++ $FLAGS -fsyntax-only featureson.cc
# sample.cc has already been transformed to retain SCGINK parsing while removing
# the unused InkML/Xerces input adapter. This probe proves no Xerces headers are
# required before the expensive full build starts.
g++ $FLAGS -fsyntax-only sample.cc
g++ $FLAGS -fsyntax-only rnnlib4seshat/WeightContainer.cpp
if grep -R -n -E 'xercesc::|#include[[:space:]]+<xercesc/' --include='*.cc' --include='*.h' --include='*.hpp' .; then
    echo "SCGINK-only source profile unexpectedly still references Xerces in compiled C++ sources" >&2
    exit 27
fi
cat > .notlight_boost_compat_probe.cc <<'EOF'
#include <boost/version.hpp>
#if __cplusplus >= 201103L
#error NotLight Seshat build must stay in its original C++03 language model
#endif
#if BOOST_VERSION != 105400
#error NotLight installer selected the wrong Boost headers; expected Boost 1.54.0
#endif
#include "rnnlib4seshat/Helpers.hpp"
int main() {
    boost::timer timer;
    std::vector<int> values(2, 7);
    std::string renderedRange = str(values);
    boost::tuples::tuple<int, int> valuesTuple(1, 2);
    std::ostringstream renderedTuple;
    renderedTuple << valuesTuple;
    return timer.elapsed() < 0.0 || renderedRange.empty() || renderedTuple.str().empty() ? 1 : 0;
}
EOF
g++ $FLAGS -fsyntax-only .notlight_boost_compat_probe.cc
rm -f .notlight_boost_compat_probe.cc
echo "Pinned Boost 1.54.0 + C++03 + SCGINK-only preflight passed. Starting full build..."
make clean >/dev/null 2>&1 || true
make -j2 FLAGS="$FLAGS" LINK="-lm"
if objdump -p seshat.exe | grep -qi 'xerces'; then
    echo "Built seshat.exe unexpectedly imports Xerces despite the SCGINK-only profile" >&2
    exit 29
fi
mkdir -p "$STAGE"
cp seshat.exe "$STAGE/seshat.exe"
cp -R Config "$STAGE/Config"
cp -R SampleMathExps "$STAGE/SampleMathExps"
cp LICENSE "$STAGE/LICENSE"
if [ -f README.md ]; then cp README.md "$STAGE/README.md"; fi
if [ -f README ]; then cp README "$STAGE/README.upstream"; fi
ldd seshat.exe | awk '{ for (i=1; i<=NF; i++) if ($i ~ /^\/ucrt64\/bin\/.*\.dll$/) print $i }' | sort -u > "$STAGE/.runtime_dlls"
while IFS= read -r dll; do
    if [ -n "$dll" ]; then cp "$dll" "$STAGE/"; fi
done < "$STAGE/.runtime_dlls"
rm -f "$STAGE/.runtime_dlls"
cd "$STAGE"
./seshat.exe -c Config/CONFIG -i SampleMathExps/exp.scgink > .notlight_seshat_smoke.txt
if [ ! -s .notlight_seshat_smoke.txt ]; then
    echo "Seshat smoke test produced no output" >&2
    exit 31
fi
SMOKE_LATEX="$(awk 'NF { last=$0 } END { print last }' .notlight_seshat_smoke.txt | tr -d '\r')"
SMOKE_LATEX_COMPACT="$(printf '%s' "$SMOKE_LATEX" | tr -d '[:space:]')"
if [ "$SMOKE_LATEX_COMPACT" != "(x+y)^{2}" ] && [ "$SMOKE_LATEX_COMPACT" != "(y+x)^{2}" ]; then
    echo "Seshat smoke test ran but did not produce the expected LaTeX for the known upstream (x+y)^2 sample. Last output: $SMOKE_LATEX" >&2
    exit 32
fi
rm -f .notlight_seshat_smoke.txt
'@
        Write-Host "Building Seshat locally with the project-local MSYS2 UCRT64 toolchain..."
        Invoke-Msys $ToolchainRoot $buildCommand | Out-Null

        if (-not (Test-Path -LiteralPath (Join-Path $stageRoot "seshat.exe") -PathType Leaf)) {
            throw "Seshat build finished without producing seshat.exe."
        }
        if (-not (Test-Path -LiteralPath (Join-Path $stageRoot "Config\CONFIG") -PathType Leaf)) {
            throw "Seshat staging runtime is missing Config/CONFIG."
        }

        $packageVersions = Invoke-Msys $ToolchainRoot 'pacman -Q make bzip2 mingw-w64-ucrt-x86_64-gcc'
        $compilerVersion = Invoke-Msys $ToolchainRoot 'export PATH=/ucrt64/bin:/usr/bin:$PATH; g++ --version | sed -n "1p"; g++ -dumpfullversion -dumpversion'
        $provenance = [ordered]@{
            schema = "notlight.seshat-local-runtime"
            schema_version = 2
            upstream_repository = "https://github.com/falvaro/seshat"
            upstream_license = "GPL-3.0"
            requested_revision = $Revision
            resolved_commit = $resolvedRevision.ToLowerInvariant()
            source_archive_url = $archiveUrl
            source_archive_sha256 = $archiveSha256
            compatibility_patchset = "notlight-seshat-windows-ucrt64-v4-modern-gcc-scgink-only-pinned-legacy-boost"
            compatibility_patch_notes = @(
                "NotLight Windows runtime intentionally keeps only the SCGINK input path used by InkExpression",
                "unused upstream InkML input adapter and Xerces dependency are removed from the pinned build source",
                "build-only values.h shim supplies standard <climits> and <cfloat> for modern MinGW-w64",
                "RNNLIB range streaming is declared before str() for standards-conforming two-phase lookup",
                "dependent boost::tuple get calls use the required C++03 template disambiguator",
                "duplicate function-template default arguments are removed from WeightContainer definitions",
                "bundled RNNLIB is compiled in its native C++03 model",
                "Boost headers are pinned to official Boost 1.54.0 instead of rolling MSYS2 Boost"
            )
            boost_headers_version = $boostVersion
            boost_headers_archive_url = $boostArchiveUrl
            boost_headers_archive_sha256 = $boostArchiveSha256
            boost_headers_scope = "build-only; not shipped in the Seshat runtime"
            build_toolchain = "MSYS2 UCRT64 (project-local)"
            toolchain_root = $ToolchainRoot
            msys2_release = [string]$msys.ReleaseTag
            msys2_asset_url = [string]$msys.AssetUrl
            msys2_asset_sha256 = [string]$msys.AssetSha256
            msys2_asset_verification = [string]$msys.AssetVerification
            build_packages = ($packageVersions -split "`r?`n")
            compiler_version = ($compilerVersion -split "`r?`n")
            toolchain_retained = [bool]$KeepToolchain
            installed_utc = [DateTime]::UtcNow.ToString("o")
        }
        $utf8 = New-Object System.Text.UTF8Encoding($false)
        [System.IO.File]::WriteAllText(
            (Join-Path $stageRoot ".NOTLIGHT_SESHAT_RUNTIME.json"),
            ($provenance | ConvertTo-Json -Depth 5),
            $utf8
        )

        $hadExisting = Test-Path -LiteralPath $InstallRoot -PathType Container
        try {
            if ($hadExisting) {
                Move-Item -LiteralPath $InstallRoot -Destination $backupRoot
            }
            Move-Item -LiteralPath $stageRoot -Destination $InstallRoot
            if (Test-Path -LiteralPath $backupRoot) {
                Remove-Item -LiteralPath $backupRoot -Recurse -Force
            }
        }
        catch {
            if (-not (Test-Path -LiteralPath $InstallRoot) -and (Test-Path -LiteralPath $backupRoot)) {
                Move-Item -LiteralPath $backupRoot -Destination $InstallRoot -ErrorAction SilentlyContinue
            }
            throw
        }

        $runtimeSize = Get-DirectorySizeBytes $InstallRoot
        $toolchainSize = Get-DirectorySizeBytes $ToolchainRoot
        Write-Host ""
        Write-Host "Seshat build and smoke test succeeded."
        Write-Host "Runtime size:        $(Format-ByteSize $runtimeSize)"
        if ($toolchainSize -gt 0) {
            Write-Host "Build-toolchain size: $(Format-ByteSize $toolchainSize)"
        }

        if (-not [bool]$KeepToolchain) {
            Write-Host "Removing the MSYS2 build toolchain after the successful smoke-tested build to save disk space..."
            Remove-Item -LiteralPath $ToolchainRoot -Recurse -Force
            $toolchainParent = Split-Path -Parent $ToolchainRoot
            if ((Test-Path -LiteralPath $toolchainParent -PathType Container) -and
                @(Get-ChildItem -LiteralPath $toolchainParent -Force).Count -eq 0) {
                Remove-Item -LiteralPath $toolchainParent -Force -ErrorAction SilentlyContinue
            }
            Write-Host "Build toolchain removed. Re-running the installer later can bootstrap it again if a rebuild is needed."
        }
        else {
            Write-Host "Build toolchain retained because -KeepToolchain was requested."
        }

        $remainingFree = Get-FreeSpaceBytes $ProjectRoot
        Write-InstallerLog "Seshat build/smoke/install succeeded. RuntimeRoot=$InstallRoot"
        Write-Host ""
        Write-Host "Seshat is ready."
        Write-Host "Runtime root:    $InstallRoot"
        Write-Host "Runtime size:    $(Format-ByteSize (Get-DirectorySizeBytes $InstallRoot))"
        if ($remainingFree -ge 0) {
            Write-Host "Drive free space: $(Format-ByteSize $remainingFree)"
        }
        Write-Host "Upstream commit: $resolvedRevision"
        Write-Host ""
        Write-Host "NotLight automatically discovers this runtime in tools/runtimes/seshat. For a custom location, select:"
        Write-Host "  $InstallRoot"
    }
    finally {
        Remove-Item Env:NOTLIGHT_SESHAT_SOURCE -ErrorAction SilentlyContinue
        Remove-Item Env:NOTLIGHT_SESHAT_STAGE -ErrorAction SilentlyContinue
        if (Test-Path -LiteralPath $tempRoot) {
            Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
        }
        if (Test-Path -LiteralPath $stageRoot) {
            Remove-Item -LiteralPath $stageRoot -Recurse -Force -ErrorAction SilentlyContinue
        }
        if (Test-Path -LiteralPath $backupRoot) {
            Remove-Item -LiteralPath $backupRoot -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}
catch {
    Write-InstallerLog "INSTALL FAILED: $($_.Exception.ToString())"
    Write-Warning "Detailed installer log: $InstallLogPath"
    if ($null -ne $msys -and [bool]$msys.InstalledNow -and -not [bool]$KeepToolchain -and
        (Test-Path -LiteralPath $ToolchainRoot -PathType Container)) {
        if (Test-MsysToolchainHealth $ToolchainRoot) {
            $failedToolchainSize = Get-DirectorySizeBytes $ToolchainRoot
            Write-Warning "Seshat setup failed, but the project-local MSYS2 toolchain is healthy. Keeping it for the next retry so the installer does not download/bootstrap it again. Toolchain size: $(Format-ByteSize $failedToolchainSize)."
        } else {
            Write-Warning "Seshat setup failed and the temporary MSYS2 toolchain is not healthy. Removing that incomplete toolchain to avoid leaving unusable data on disk."
            Remove-Item -LiteralPath $ToolchainRoot -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
    throw
}
finally {
    $env:TEMP = $previousTemp
    $env:TMP = $previousTmp
    if (Test-Path -LiteralPath $localTempRoot) {
        Remove-Item -LiteralPath $localTempRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}
