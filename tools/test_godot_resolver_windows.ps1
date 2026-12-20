# Logic regression only: a tiny fake console executable reports a Godot version.
# Real Godot export is exercised separately by the release workflow.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$sandbox = Join-Path ([IO.Path]::GetTempPath()) ('NotLight Godot resolver ' + [Guid]::NewGuid().ToString('N'))
$project = Join-Path $sandbox 'NotLight'
$editorDir = Join-Path $sandbox 'Godot_v4.4.1-stable_mono_win64'
$console = Join-Path $editorDir 'Godot_v4.4.1-stable_mono_win64_console.exe'
$savedGodot = $env:GODOT_EXE
try {
    Remove-Item Env:GODOT_EXE -ErrorAction SilentlyContinue
    New-Item -ItemType Directory -Force -Path (Join-Path $project 'tools'),$editorDir | Out-Null
    Copy-Item -LiteralPath (Join-Path $root 'tools\resolve_godot_windows.ps1') -Destination (Join-Path $project 'tools')
    Copy-Item -LiteralPath (Join-Path $root 'tools\windows_runtime_reuse.ps1') -Destination (Join-Path $project 'tools')
    $source = @'
public static class NotLightProbe {
    public static int Main(string[] args) {
        if (args.Length > 0 && args[0] == "fail") { System.Console.Error.WriteLine("failure"); return 17; }
        if (args.Length > 0 && args[0] == "-v") { System.Console.Error.WriteLine("pdfinfo version 26.02.0"); return 0; }
        System.Console.WriteLine("4.4.1.stable.mono.official.49a5bc7b6"); return 0;
    }
}
'@
    Add-Type -TypeDefinition $source -OutputAssembly $console -OutputType ConsoleApplication
    $gui = Join-Path $editorDir 'Godot_v4.4.1-stable_mono_win64.exe'
    Copy-Item -LiteralPath $console -Destination $gui
    New-Item -ItemType File -Path (Join-Path $editorDir '._sc_') | Out-Null
    $templates = Join-Path $editorDir 'editor_data\export_templates\4.4.1.stable.mono'
    New-Item -ItemType Directory -Force -Path $templates | Out-Null
    Set-Content -LiteralPath (Join-Path $templates 'version.txt') -Value '4.4.1.stable.mono' -Encoding ASCII
    foreach ($name in @('windows_debug_x86_64.exe','windows_release_x86_64.exe','windows_debug_x86_64_console.exe','windows_release_x86_64_console.exe')) { Copy-Item -LiteralPath $console -Destination (Join-Path $templates $name) }
    $resolver = Join-Path $project 'tools\resolve_godot_windows.ps1'
    $result = & $resolver -Offline -PassThru
    if ($result.Executable -ne $console -or $result.Edition -ne 'mono' -or $result.TemplateRoot -ne $templates) { throw 'Sibling Mono resolver failed' }
    $result = & $resolver -Godot $gui -Offline -PassThru
    if ($result.Executable -ne $console) { throw 'GUI to console resolver failed' }
    $refused = $false
    try { & $resolver -Godot $gui -Offline -StandardOnly } catch { $refused = $true }
    if (-not $refused) { throw 'Pinned release accepted Mono' }
    . (Join-Path $root 'tools\windows_runtime_reuse.ps1')
    if (-not (Test-NotLightVersion $console '-v' '(?m)^pdfinfo version 26\.02\.0\b')) { throw 'Stderr version probe regression' }
    foreach ($i in 1..20) {
        $ok = Invoke-NotLightNative $console @('-v')
        $bad = Invoke-NotLightNative $console @('fail')
        if ($null -eq $ok.ExitCode -or $ok.ExitCode -ne 0 -or $ok.Output -notmatch 'pdfinfo version' -or $bad.ExitCode -ne 17) { throw 'Native process exit-code regression' }
    }
    Write-Host 'Sibling Mono discovery, console preference, template edition, pinned-mode rejection, and native stderr capture passed.'
} finally {
    if ($null -eq $savedGodot) { Remove-Item Env:GODOT_EXE -ErrorAction SilentlyContinue } else { $env:GODOT_EXE = $savedGodot }
    Remove-Item -LiteralPath $sandbox -Recurse -Force -ErrorAction SilentlyContinue
}
