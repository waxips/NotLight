from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = (ROOT / "tools/seshat/install_windows.ps1").read_text(encoding="utf-8")
DOCS = (ROOT / "tools/seshat/README.md").read_text(encoding="utf-8")
HANDWRITING_DOCS = (ROOT / "docs/HANDWRITTEN_OPEN_LATEX.md").read_text(encoding="utf-8")
NOTICES = (ROOT / "THIRD_PARTY_NOTICES.md").read_text(encoding="utf-8")


def test_notlight_windows_seshat_build_has_no_xerces_package_or_link_dependency() -> None:
    assert "mingw-w64-ucrt-x86_64-xerces-c" not in SCRIPT
    assert 'LINK="-lm"' in SCRIPT
    assert "SCGINK-only" in DOCS
    assert "Xerces is neither linked nor copied" in DOCS
    assert "SCGINK-only" in HANDWRITING_DOCS
    assert "SCGINK input path" in NOTICES


def test_retry_reuses_prepared_toolchain_without_another_mutating_upgrade() -> None:
    assert "$buildPackageProbe = Invoke-MsysRaw" in SCRIPT
    assert "$reusePreparedToolchain = (-not [bool]$msys.InstalledNow)" in SCRIPT
    assert "Reusing the existing prepared MSYS2 compiler toolchain without another system upgrade" in SCRIPT
    assert "Update-Msys2System $ToolchainRoot" in SCRIPT


def test_failure_console_is_bounded_but_full_installer_log_is_retained() -> None:
    assert "function Get-InstallerOutputTail" in SCRIPT
    assert "function Get-InstallerErrorSummary" in SCRIPT
    assert "First compiler/build errors" in SCRIPT
    assert "Get-InstallerOutputTail $result.Output 80" in SCRIPT
    assert "Full output is in $InstallLogPath" in SCRIPT
    assert "install-latest.log" in DOCS


def test_success_removes_even_a_reused_toolchain_unless_explicitly_kept() -> None:
    success_tail = SCRIPT.split('Write-Host "Seshat build and smoke test succeeded."', 1)[1]
    assert "if (-not [bool]$KeepToolchain)" in success_tail
    assert "Remove-Item -LiteralPath $ToolchainRoot -Recurse -Force" in success_tail
    assert "toolchain_retained = [bool]$KeepToolchain" in SCRIPT


def test_real_scgink_recognition_smoke_test_is_required_before_atomic_install() -> None:
    smoke = SCRIPT.index("./seshat.exe -c Config/CONFIG -i SampleMathExps/exp.scgink")
    commit = SCRIPT.index("Move-Item -LiteralPath $stageRoot -Destination $InstallRoot")
    assert smoke < commit
    assert "Seshat smoke test produced no output" in SCRIPT
    assert "SMOKE_LATEX" in SCRIPT
    assert "SMOKE_LATEX_COMPACT" in SCRIPT
    assert '"(x+y)^{2}"' in SCRIPT
    assert "did not produce the expected LaTeX" in SCRIPT
    assert "objdump -p seshat.exe" in SCRIPT
    assert "unexpectedly imports Xerces" in SCRIPT
