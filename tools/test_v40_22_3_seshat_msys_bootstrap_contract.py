from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = (ROOT / "tools/seshat/install_windows.ps1").read_text(encoding="utf-8")
LAUNCHER = (ROOT / "INSTALL_SESHAT_WINDOWS.bat").read_text(encoding="utf-8")


def test_project_local_msys2_uses_official_ucrt64_launcher_for_commands() -> None:
    assert 'Join-Path $Root "msys2_shell.cmd"' in SCRIPT
    assert '@("-defterm", "-no-start", "-ucrt64", $scriptPosixPath)' in SCRIPT
    assert '$env:MSYSTEM = "UCRT64"' in SCRIPT
    assert '$env:CHERE_INVOKING = "yes"' in SCRIPT
    assert 'Invoke-Native $bash @("-lc"' not in SCRIPT


def test_first_login_preseeds_windows_etc_before_msys_post_install_runs() -> None:
    seed_pos = SCRIPT.index("Initialize-MsysWindowsEtc $Root")
    first_login_pos = SCRIPT.index('Invoke-Msys $Root "true"')
    assert seed_pos < first_login_pos
    assert 'Join-Path $systemRoot "System32\\drivers\\etc"' in SCRIPT
    assert '@("hosts", "protocol", "services", "networks")' in SCRIPT
    assert 'if ($name -eq "protocol") { "protocols" }' in SCRIPT
    raw_block = SCRIPT.split('function Invoke-MsysRaw([string]$Root', 1)[1].split('function Invoke-Msys([string]$Root', 1)[0]
    assert 'Initialize-MsysWindowsEtc $Root' in raw_block


def test_msys_command_transport_is_file_based_utf8_not_nested_shell_quoting() -> None:
    assert 'Join-Path $Root "tmp"' in SCRIPT
    assert '$scriptPosixPath = "/tmp/$scriptName"' in SCRIPT
    assert '$Command.Replace("`r`n", "`n").Replace("`r", "`n")' in SCRIPT
    assert 'export LANG=C.UTF-8' in SCRIPT
    assert 'export LC_ALL=C.UTF-8' in SCRIPT
    assert '[Console]::OutputEncoding = $Utf8NoBom' in SCRIPT


def test_windows_launcher_switches_console_to_utf8() -> None:
    assert "chcp 65001 >nul" in LAUNCHER


def test_incomplete_default_toolchain_is_self_healing_but_custom_path_is_not_deleted() -> None:
    assert 'Removing an incomplete installer-owned MSYS2 toolchain' in SCRIPT
    assert '$isProjectOwned' in SCRIPT
    assert 'A custom MSYS2 directory exists at $Root' in SCRIPT
