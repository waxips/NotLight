# SPDX-License-Identifier: GPL-3.0-or-later
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$files = @(Get-ChildItem -LiteralPath $root -Recurse -Filter '*.ps1' -File -Force)
foreach ($file in $files) {
    $tokens = $null
    $errors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$tokens, [ref]$errors)
    if ($errors.Count -gt 0) { throw "PowerShell parse error in $($file.FullName): $errors" }
    $bytes = [IO.File]::ReadAllBytes($file.FullName)
    $text = [Text.UTF8Encoding]::new($false,$true).GetString($bytes)
    if ($text -match '[^\x00-\x7F]' -and -not $text.StartsWith([string][char]0xFEFF)) {
        throw "Windows PowerShell requires a UTF-8 BOM for non-ASCII scripts: $($file.FullName)"
    }
}
Write-Host "Parsed $($files.Count) scripts on PowerShell $($PSVersionTable.PSVersion)."
