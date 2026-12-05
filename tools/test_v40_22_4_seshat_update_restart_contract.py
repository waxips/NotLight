from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = (ROOT / "tools/seshat/install_windows.ps1").read_text(encoding="utf-8")
DOCS = (ROOT / "tools/seshat/README.md").read_text(encoding="utf-8")


def test_msys_core_update_is_a_verified_restart_state_not_a_generic_failure() -> None:
    assert "function Invoke-MsysRaw" in SCRIPT
    assert "function Update-Msys2System" in SCRIPT
    assert "function Test-MsysExpectedCoreRestart" in SCRIPT
    assert "function Wait-MsysToolchainHealthy" in SCRIPT
    assert "pacman --noconfirm -Syuu" in SCRIPT
    assert "To complete this update all MSYS2 processes" in SCRIPT
    assert "all MSYS2 processes including this terminal will be closed" in SCRIPT
    assert "Fresh MSYS2 shell is healthy after the core/runtime restart" in SCRIPT


def test_core_restart_is_accepted_only_after_independent_health_check() -> None:
    health = SCRIPT.split("function Test-MsysToolchainHealth", 1)[1].split("function Wait-MsysToolchainHealthy", 1)[0]
    assert "command -v bash" in health
    assert "command -v pacman" in health
    assert "pacman -Q msys2-runtime bash pacman" in health
    updater = SCRIPT.split("function Update-Msys2System", 1)[1].split("if ([string]::IsNullOrWhiteSpace($InstallRoot))", 1)[0]
    assert "Test-MsysExpectedCoreRestart" in updater
    assert "Wait-MsysToolchainHealthy" in updater
    assert "MSYS2 full system update failed" in updater


def test_failed_setup_reuses_only_a_healthy_project_local_toolchain() -> None:
    assert "Reusing the existing healthy project-local MSYS2 toolchain" in SCRIPT
    assert "failed its health check. Replacing it with a clean official base archive" in SCRIPT
    assert "Keeping it for the next retry so the installer does not download/bootstrap it again" in SCRIPT
    assert "toolchain is not healthy. Removing that incomplete toolchain" in SCRIPT


def test_docs_explain_the_msys2_self_restart_lifecycle() -> None:
    assert "pacman intentionally terminates every process using the old runtime" in DOCS
    assert "newly launched independent shell" in DOCS
    assert "health check" in DOCS


def test_installer_keeps_a_local_diagnostic_log_for_real_windows_failures() -> None:
    assert 'tools\\seshat\\install-latest.log' in SCRIPT
    assert 'Write-InstallerLog "MSYS2 command begin:' in SCRIPT
    assert 'Write-InstallerLog "MSYS2 command exit=' in SCRIPT
    assert 'Detailed installer log:' in SCRIPT
    gitignore = (ROOT / ".gitignore").read_text(encoding="utf-8")
    assert "/tools/seshat/install-latest.log" in gitignore
