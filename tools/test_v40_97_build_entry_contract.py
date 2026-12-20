# SPDX-License-Identifier: GPL-3.0-or-later
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")

def test_windows_launchers_have_ascii_crlf():
    for p in ROOT.rglob("*.bat"):
        if any(part in ("dist", "release_out", ".godot", "runtimes", "toolchains", "python") for part in p.relative_to(ROOT).parts):
            continue
        # Only test maintained launchers, not third-party dependency files.
        if p.parent != ROOT and p.relative_to(ROOT).as_posix() not in (
            "tools/release/START_NOTLIGHT.bat", "tools/paddle_formula/windows/INSTALL_FORMULA_OCR.bat", "tools/python_compute/windows/INSTALL_COMPUTE_RUNTIME.bat"):
            continue
        data = p.read_bytes()
        data.decode("ascii")
        assert b"\n" not in data.replace(b"\r\n", b""), p
        assert b"\r" not in data.replace(b"\r\n", b""), p
    bat = read("BUILD_WINDOWS.bat")
    assert '"%PS%"' in bat and 'BUILD_WINDOWS.ps1" %*' in bat and 'exit /b %RC%' in bat
    ps = read("BUILD_WINDOWS.ps1")
    assert "@PSBoundParameters" in ps and "LauncherCheck" in ps and "tools\\build_windows.ps1" in ps

def test_logs_and_demo_pack_are_checked_before_dist_replacement():
    ps = read("tools/build_windows.ps1")
    assert "Start-Transcript -LiteralPath $logPath" in ps and "Stop-Transcript" in ps
    assert "BUILD FAILED during: $phase" in ps
    assert "NLTPKG01" in ps and "Get-FileHash" in ps and "$expectedDemos" in ps
    assert "GetTempPath()" in ps and "'--path',$verifyDir" in ps
    assert ps.index("Exported demo pack") < ps.index("Move-Item -LiteralPath $finalDist -Destination $backup")
    gd = read("tools/demo_pack_smoke_test.gd")
    assert "ProjectSettings.load_resource_pack" in gd and "FileAccess.get_sha256" in gd
    assert "actual.size() != expected.size()" in gd
    assert "build-logs/*" in read("export_presets.cfg")
    assert "/build-logs/" in read(".gitignore")
    assert "*.notlight-board binary" in read(".gitattributes")

def test_ci_checks_both_launchers_and_retains_logs():
    yml = read(".github/workflows/release-windows.yml")
    assert "BUILD_WINDOWS.bat -LauncherCheck" in yml
    assert "BUILD_WINDOWS.ps1 -LauncherCheck" in yml
    assert "build_windows.ps1 -SkipDependencySetup -PinnedDependencies" in yml
    assert "if: always()" in yml and "build-logs/" in yml
    assert "$sourcePackHash -ne $publicPackHash" in yml
    assert yml.index("Check release version before expensive build") < yml.index("Restore pinned NotLight runtime dependencies")
