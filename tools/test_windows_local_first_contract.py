from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

def text(path):
    return (ROOT / path).read_text(encoding="utf-8-sig")

def test_source_and_bootstrap_have_same_runtime_predicates():
    helper = text("tools/windows_runtime_reuse.ps1").strip()
    public = text("tools/release/SETUP_WINDOWS_DEPENDENCIES.ps1")
    source = text("tools/setup_windows_dependencies.ps1")
    assert helper in public
    assert 'windows_runtime_reuse.ps1' in source
    for script in (source, public):
        assert 'Find-NotLightArchive $Root' in script
        assert 'Test-NotLightFfmpeg $Root' in script
        assert 'Test-NotLightTypst $Root' in script
        assert 'Test-NotLightEir $Root' in script
    assert 'Test-PopplerSmoke $TargetRoot' in text('tools/poppler/refresh_windows_runtime.ps1')
    assert 'if ($Offline)' in source

def test_godot_local_and_ci_use_same_resolver():
    build = text('tools/build_windows.ps1')
    workflow = text('.github/workflows/release-windows.yml')
    resolver = text('tools/resolve_godot_windows.ps1')
    assert 'resolve_godot_windows.ps1' in build
    assert 'setup_windows_dependencies.ps1' in build
    assert 'build_windows.ps1 -SkipDependencySetup' in workflow
    assert '-SkipOcr -SkipCompute -Offline' in workflow
    assert 'Bootstrap marker recovery failed' in workflow
    assert 'Get-GodotAsset $TemplateName' in resolver
    assert 'Get-FileHash -LiteralPath $file -Algorithm SHA512' in resolver
    assert 'windows_release_x86_64.exe' in resolver
    assert '4.4.1.stable' in resolver

def test_optional_payload_not_part_of_public_zip():
    packager = text('tools/make_windows_bootstrap_release.ps1')
    validator = text('tools/validate_windows_bootstrap_release.py')
    assert r'tools\runtimes\seshat' in packager
    assert 'tools/runtimes/seshat' in validator
    assert 'copy_local_optional_windows.ps1' in text('COPY_LOCAL_RUNTIMES_WINDOWS.bat')
    assert 'no download is needed' in text('tools/paddle_formula/windows/INSTALL_CPU_RUNTIME.ps1')
    assert 'Reusing existing Seshat runtime' in text('tools/seshat/install_windows.ps1')


def test_poppler_recovery_uses_smoke_and_retains_pinned_manifest():
    script = text('tools/poppler/refresh_windows_runtime.ps1')
    assert 'Get-PopplerMismatch' in script and 'New-PinnedStage' in script
    assert 'Get-PopplerCandidates' in script and "'dist\\tools\\poppler'" in script
    assert "'89-50-4E-47-0D-0A-1A-0A'" in script
    assert 'AllowLocalPoppler' in script and '.notlight-local-poppler' in script
    assert 'WriteAllText($HashesPath' not in script
    assert 'test_poppler_reuse_windows.ps1' in text('.github/workflows/release-windows.yml')
    assert 'PinnedDependencies' in text('tools/make_windows_bootstrap_release.ps1')

def test_mono_resolver_and_staged_export():
    resolver = text('tools/resolve_godot_windows.ps1')
    assert 'mono_export_templates.tpz' in resolver
    assert "$templateVersion += '.mono'" in resolver
    assert 'Split-Path -Parent $Root' in resolver and 'StandardOnly' in resolver
    build = text('tools/build_windows.ps1')
    assert 'CheckOnly' in build and 'Exported NotLight startup' in build
    assert 'Move-Item -LiteralPath $finalDist -Destination $backup' in build
    assert build.index('Exported NotLight startup') < build.index('Move-Item -LiteralPath $finalDist -Destination $backup')
    assert 'build_windows.ps1 -SkipDependencySetup -PinnedDependencies' in text('.github/workflows/release-windows.yml')


def test_bootstrap_uses_isolated_windows_powershell_before_hash_checks():
    bat = text("tools/release/START_NOTLIGHT.bat")
    setup = text("tools/release/SETUP_WINDOWS_DEPENDENCIES.ps1")
    assert r'set "WINPS=%SystemRoot%\System32\WindowsPowerShell\v1.0"' in bat
    assert (bat.index(r'set "PSModulePath=%WINPS%\Modules"')
            < bat.index(r'"%WINPS%\powershell.exe" -NoLogo -NoProfile')
            < bat.index("if errorlevel 1 goto setup_failed")
            < bat.index("endlocal") < bat.index('start ""'))
    assert setup.index(r'$env:PSModulePath = "$PSHOME\Modules"') < setup.index("Get-Command -Name $command")
    assert "'Get-FileHash','Expand-Archive','Invoke-WebRequest'" in setup
    assert "Test-NotLightPinnedFile $qpdf" in setup
