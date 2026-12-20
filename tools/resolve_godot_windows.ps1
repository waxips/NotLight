param([string]$Godot = "", [switch]$Offline, [switch]$StandardOnly, [switch]$PassThru)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
if ($PSVersionTable.PSVersion.Major -lt 6) { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 }
$Root = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot "windows_runtime_reuse.ps1")
$Tag = '4.4.1-stable'
$EditorName = "Godot_v${Tag}_win64.exe.zip"
$TemplateName = "Godot_v${Tag}_export_templates.tpz"
$script:GodotEdition = ''
$script:GodotReleaseUrl = "https://github.com/godotengine/godot-builds/releases/download/$Tag"
$Temp = Join-Path $Root ('.notlight-setup-temp-godot-' + [Guid]::NewGuid().ToString('N'))
$ChecksumFile = $null
$TemplateFiles = @('version.txt','windows_debug_x86_64.exe','windows_release_x86_64.exe','windows_debug_x86_64_console.exe','windows_release_x86_64_console.exe')
function Get-Console([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $null }
    $item = Get-Item -LiteralPath $Path
    if ($item.Name -match '(?i)_win64\.exe$') {
        $console = Join-Path $item.DirectoryName ($item.Name -replace '_win64\.exe$', '_win64_console.exe')
        if (Test-Path -LiteralPath $console -PathType Leaf) { return $console }
    }
    return $item.FullName
}
function Test-Godot([string]$Path) {
    if (-not $Path) { return $false }
    try {
        $probe = Invoke-NotLightNative $Path @('--version') 20000
        $versionText = $probe.Output
        Write-Host "Godot probe: $Path (exit $($probe.ExitCode)): $versionText"
        if ($probe.ExitCode -ne 0 -or $versionText -notmatch '(?m)^4\.4\.1\.stable\.(?:(mono)\.)?official(?:\.|\s|$)') { return $false }
        $script:GodotEdition = if ($versionText -match '\.stable\.mono\.') { 'mono' } else { 'standard' }
        if ($StandardOnly -and $script:GodotEdition -eq 'mono') { return $false }
        return $true
    } catch { Write-Warning "Godot probe failed: $Path : $_"; return $false }
}
function Find-Asset([string]$Name) {
    foreach ($folder in @($Root,(Join-Path $Root 'tools\godot'),(Join-Path $Root 'tools\downloads'),(Join-Path $Root '.notlight-downloads'),(Join-Path $Root '.godot-ci'),(Split-Path -Parent $Root))) {
        $file = Join-Path $folder $Name
        if (Test-Path -LiteralPath $file -PathType Leaf) { return $file }
    }
    foreach ($dir in @(Get-ChildItem -LiteralPath (Split-Path -Parent $Root) -Directory -Filter 'Godot*4.4.1*' -ErrorAction SilentlyContinue)) {
        $file = Join-Path $dir.FullName $Name
        if (Test-Path -LiteralPath $file -PathType Leaf) { return $file }
    }
    return $null
}
function Get-GodotAsset([string]$Name) {
    if (-not $script:ChecksumFile) {
        $script:ChecksumFile = Find-Asset 'SHA512-SUMS.txt'
        if (-not $script:ChecksumFile) { $script:ChecksumFile = Find-Asset 'godot-SHA512-SUMS.txt' }
        if (-not $script:ChecksumFile) {
            if ($Offline) { throw 'Offline: official Godot SHA512-SUMS.txt is missing. Installed templates need no checksum archive.' }
            $script:ChecksumFile = Join-Path $Temp 'SHA512-SUMS.txt'
            Invoke-WebRequest -UseBasicParsing -Uri "$script:GodotReleaseUrl/SHA512-SUMS.txt" -OutFile $script:ChecksumFile
            $cache = Join-Path $Root 'tools\godot'
            New-Item -ItemType Directory -Force -Path $cache | Out-Null
            Copy-Item -LiteralPath $script:ChecksumFile -Destination (Join-Path $cache 'godot-SHA512-SUMS.txt') -Force
        }
    }
    $line = Get-Content -LiteralPath $script:ChecksumFile | Where-Object { $_ -match ('^[a-fA-F0-9]{128}\s+\*?' + [regex]::Escape($Name) + '$') } | Select-Object -First 1
    if (-not $line -and -not $Offline -and $script:ChecksumFile -ne (Join-Path $Temp 'SHA512-SUMS.txt')) {
        $script:ChecksumFile = Join-Path $Temp 'SHA512-SUMS.txt'
        Invoke-WebRequest -UseBasicParsing -Uri "$script:GodotReleaseUrl/SHA512-SUMS.txt" -OutFile $script:ChecksumFile
        $line = Get-Content -LiteralPath $script:ChecksumFile | Where-Object { $_ -match ('^[a-fA-F0-9]{128}\s+\*?' + [regex]::Escape($Name) + '$') } | Select-Object -First 1
    }
    if (-not $line) { throw "Godot SHA512-SUMS.txt has no entry for $Name" }
    $expected = ($line -split '\s+')[0]
    $file = Find-Asset $Name
    if ($file -and (Get-FileHash -LiteralPath $file -Algorithm SHA512).Hash -eq $expected) { Write-Host "Reusing verified Godot archive: $file"; return $file }
    if ($Offline) { throw "Offline: missing or invalid Godot archive $Name" }
    if ($script:ChecksumFile -ne (Join-Path $Temp 'SHA512-SUMS.txt')) {
        $script:ChecksumFile = Join-Path $Temp 'SHA512-SUMS.txt'
        Invoke-WebRequest -UseBasicParsing -Uri "$script:GodotReleaseUrl/SHA512-SUMS.txt" -OutFile $script:ChecksumFile
        $line = Get-Content -LiteralPath $script:ChecksumFile | Where-Object { $_ -match ('^[a-fA-F0-9]{128}\s+\*?' + [regex]::Escape($Name) + '$') } | Select-Object -First 1
        if (-not $line) { throw "Official Godot checksum list has no entry for $Name" }
        $expected = ($line -split '\s+')[0]
    }
    $file = Join-Path $Temp $Name
    Write-Host "Downloading $Name"
    Invoke-WebRequest -UseBasicParsing -Uri "$script:GodotReleaseUrl/$Name" -OutFile $file
    if ((Get-FileHash -LiteralPath $file -Algorithm SHA512).Hash -ne $expected) { throw "Godot SHA-512 mismatch: $Name" }
    return $file
}
try {
    New-Item -ItemType Directory -Force -Path $Temp | Out-Null
    $selected = $null
    $explicit = if ($Godot -and $Godot -ne 'godot') { $Godot } elseif ($env:GODOT_EXE) { $env:GODOT_EXE } else { '' }
    if ($explicit) {
        $selected = Get-Console $explicit
        if (-not $selected) {
            $command = Get-Command $explicit -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($command) { $selected = Get-Console $command.Source }
        }
        if (-not (Test-Godot $selected)) { throw "Explicit Godot is missing or not a supported official Godot 4.4.1 stable editor: $explicit" }
    } else {
        $candidates = @()
        $candidates += @(Get-ChildItem -LiteralPath $Root -File -Filter 'Godot*.exe' -ErrorAction SilentlyContinue)
        $parent = Split-Path -Parent $Root
        foreach ($searchDirectory in @($Root,$parent)) {
            $candidates += @(Get-ChildItem -LiteralPath $searchDirectory -File -Filter 'Godot_v4.4.1*win64*.exe' -ErrorAction SilentlyContinue)
            foreach ($dir in @(Get-ChildItem -LiteralPath $searchDirectory -Directory -Filter 'Godot*4.4.1*' -ErrorAction SilentlyContinue)) {
                $candidates += @(Get-ChildItem -LiteralPath $dir.FullName -File -Filter 'Godot*win64*.exe' -ErrorAction SilentlyContinue)
            }
        }
        foreach ($folder in @('tools\godot','.godot-ci','Godot')) {
            $dir = Join-Path $Root $folder
            if (Test-Path -LiteralPath $dir) { $candidates += @(Get-ChildItem -LiteralPath $dir -File -Recurse -Filter 'Godot*.exe') }
        }
        foreach ($candidate in ($candidates | Sort-Object @{Expression={ if ($_.Name -match 'mono') { 1 } else { 0 } }},FullName -Unique)) {
            $path = Get-Console $candidate.FullName
            if (Test-Godot $path) { $selected = $path; break }
        }
        if (-not $selected) {
            $cmd = Get-Command godot -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($cmd) { $path = Get-Console $cmd.Source; if (Test-Godot $path) { $selected = $path } }
        }
        if (-not $selected) {
            if ($Offline -and -not (Find-Asset $EditorName)) { throw "Offline: no usable Godot editor found. Specify -Godot with the full console executable path. See probes above." }
            $archive = Get-GodotAsset $EditorName
            $editorRoot = Join-Path $Root '.godot-ci'
            New-Item -ItemType Directory -Force -Path $editorRoot | Out-Null
            Expand-Archive -LiteralPath $archive -DestinationPath $editorRoot -Force
            $item = Get-ChildItem -LiteralPath $editorRoot -Recurse -File -Filter "Godot_v${Tag}_win64_console.exe" | Select-Object -First 1
            if (-not $item) { throw 'Godot console editor not found in official archive.' }
            $selected = $item.FullName
            if (-not (Test-Godot $selected)) { throw 'Downloaded Godot version check failed.' }
        }
    }
    $editorDir = Split-Path -Parent $selected
    $templateVersion = '4.4.1.stable'
    if ($script:GodotEdition -eq 'mono') {
        $templateVersion += '.mono'
        $TemplateName = "Godot_v${Tag}_mono_export_templates.tpz"
    }
    Write-Host "Godot edition: $script:GodotEdition; template version: $templateVersion"
    $templateRoot = Join-Path (Join-Path $env:APPDATA 'Godot\export_templates') $templateVersion
    if ((Test-Path -LiteralPath (Join-Path $editorDir '._sc_')) -or (Test-Path -LiteralPath (Join-Path $editorDir '_sc_'))) {
        $templateRoot = Join-Path (Join-Path $editorDir 'editor_data\export_templates') $templateVersion
    }
    $ready = $true
    foreach ($name in ($TemplateFiles | Where-Object { $_ -ne 'version.txt' })) {
        $path = Join-Path $templateRoot $name
        if (-not (Test-Path -LiteralPath $path -PathType Leaf) -or (Get-Item -LiteralPath $path).Length -eq 0) { $ready = $false; break }
    }
    if ($ready) {
        $versionFile = Join-Path $templateRoot 'version.txt'
        $ready = (Test-Path -LiteralPath $versionFile -PathType Leaf) -and ([string](Get-Content -LiteralPath $versionFile -TotalCount 1)).Trim() -eq $templateVersion
    }
    Write-Host "Checking templates: $templateRoot"
    if (-not $ready) {
        Write-Host "Missing/incomplete Godot $templateVersion export templates. Expected official archive: $TemplateName"
        $archive = Get-GodotAsset $TemplateName
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $zip = [IO.Compression.ZipFile]::OpenRead($archive)
        try {
            # Extract only Windows x64 templates; preserve other platform templates.
            foreach ($name in $TemplateFiles) { if (-not $zip.GetEntry("templates/$name")) { throw "Template archive missing $name" } }
            $reader = [IO.StreamReader]::new($zip.GetEntry('templates/version.txt').Open())
            try { $archiveVersion = $reader.ReadToEnd().Trim() } finally { $reader.Dispose() }
            if ($archiveVersion -ne $templateVersion) { throw "Wrong Godot template edition/version: $archiveVersion (expected $templateVersion)" }
            New-Item -ItemType Directory -Force -Path $templateRoot | Out-Null
            foreach ($name in $TemplateFiles) {
                [IO.Compression.ZipFileExtensions]::ExtractToFile($zip.GetEntry("templates/$name"),(Join-Path $templateRoot $name),$true)
            }
        } finally { $zip.Dispose() }
    } else { Write-Host "Reusing installed Godot export templates: $templateRoot" }
    Write-Host "Using Godot: $selected"
    if ($PassThru) { return [pscustomobject]@{ Executable = $selected; Edition = $script:GodotEdition; TemplateRoot = $templateRoot } }
    return $selected
} finally { Remove-Item -LiteralPath $Temp -Recurse -Force -ErrorAction SilentlyContinue }
