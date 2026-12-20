from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

def text(path):
    return (ROOT / path).read_text(encoding='utf-8-sig')

def test_first_run_excludes_seshat_and_old_marker_does_not_skip_base_setup():
    setup = text('tools/release/SETUP_WINDOWS_DEPENDENCIES.ps1')
    assert '.notlight-runtime-v8.json' in setup
    assert 'Test-NotLightSeshatFiles $SeshatRuntime' not in setup
    assert '$SeshatInstaller =' not in setup
    worker = text('tools/optional_features_windows.ps1')
    assert 'ensure_windows.ps1' in worker and '-TemporaryWorkspace' in worker
    assert '-NonInteractive' in worker

def test_package_keeps_installer_but_not_binary_or_compiler():
    package = text('tools/package_export_runtime_windows.ps1')
    maker = text('tools/make_windows_bootstrap_release.ps1')
    validator = text('tools/validate_windows_bootstrap_release.py')
    for name in ('install_windows.ps1', 'ensure_windows.ps1', 'runtime_windows.ps1', 'run_windows.ps1'):
        assert name in package and 'tools/seshat/'+name in validator
    for name in ('tools/runtimes/seshat','tools/toolchains'):
        assert name in validator and name.replace('/','\\') in maker
    assert 'Seshat pinned 84c677cf' in maker
    assert "optional_features_windows.ps1" in package
    assert "Copy-CleanDirectory $seshatSource $seshatDest" not in package

def test_reuse_before_any_compiler_and_actual_smoke():
    ensure = text('tools/seshat/ensure_windows.ps1')
    assert ensure.index('Test-NotLightSeshatRuntime $runtime') < ensure.index('if ($Offline)') < ensure.index('-AcceptToolchainInstall')
    assert 'Test-NotLightSeshatRuntime $stage' in ensure
    assert ensure.index('Test-NotLightSeshatRuntime $stage') < ensure.index('Move-Item -LiteralPath $stage')
    assert 'Move-Item -LiteralPath $backup -Destination $runtime' in ensure
    runtime = text('tools/seshat/runtime_windows.ps1')
    assert '$start.WorkingDirectory = $RuntimeRoot' in runtime
    assert "'-c Config/CONFIG -i '" in runtime
    assert '08d0415aa4a9616e736689f566c7e54cecbe2628ab4541bcadebd0ee8e983f4e' in runtime
    assert "@('(x+y)^{2}','(y+x)^{2}')" in runtime

def test_ci_verifies_real_installed_runtime_and_no_rebuild():
    workflow = text('.github/workflows/release-windows.yml')
    # Include a space in the extraction path to exercise BAT/PowerShell quoting.
    assert 'Join-Path $env:RUNNER_TEMP "NL test"' in workflow
    assert 'Expand-Archive -LiteralPath $env:PUBLIC_ZIP -DestinationPath $testDir' in workflow
    assert 'Public Seshat recognition failed' in workflow
    assert 'Seshat Windows bridge failed' in workflow
    assert 'Bootstrap reinstalled removed recognition' in workflow
    assert 'Seshat offline reuse failed' in workflow
    assert 'measure_windows_size.ps1' in workflow


def test_automatic_compiler_bootstrap_requires_verified_identity():
    installer = text("tools/seshat/install_windows.ps1")
    assert "github-asset-sha256-verified" in installer
    assert "Automatic setup refused an MSYS2 archive" in installer
