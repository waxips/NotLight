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
    $inventory = Get-Content -LiteralPath (Join-Path $Root 'THIRD_PARTY_COMPONENTS.json') -Raw | ConvertFrom-Json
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
function Test-NotLightFfmpeg([string]$Root) {
    $bin = Join-Path $Root 'tools\ffmpeg\windows\bin'
    if ($env:NOTLIGHT_LOCAL_BUILD -eq '1') { return ((Test-NotLightVersion (Join-Path $bin 'ffmpeg.exe') '-version' '(?im)^ffmpeg version\s+\S+') -and (Test-NotLightVersion (Join-Path $bin 'ffprobe.exe') '-version' '(?im)^ffprobe version\s+\S+')) }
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
