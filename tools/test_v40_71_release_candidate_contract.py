# SPDX-License-Identifier: GPL-3.0-or-later
"""Exercise the public-package validator against synthetic package contents."""
import importlib.util
import json
from pathlib import Path
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
VALIDATOR = ROOT / "tools/validate_windows_bootstrap_release.py"
spec = importlib.util.spec_from_file_location("bootstrap_validator", VALIDATOR)
validator = importlib.util.module_from_spec(spec)
spec.loader.exec_module(validator)


def test_public_package_contract(tmp_path):
    root = tmp_path / "package with spaces"
    for rel in validator.REQUIRED:
        p = root / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text("synthetic fixture", encoding="utf-8")
    for rel in ["START_NOTLIGHT.bat", "SETUP_WINDOWS_DEPENDENCIES.ps1"]:
        shutil.copyfile(ROOT / "tools/release" / rel, root / rel)
    shutil.copyfile(ROOT / "THIRD_PARTY_COMPONENTS.json", root / "THIRD_PARTY_COMPONENTS.json")
    inventory = json.loads((root / "THIRD_PARTY_COMPONENTS.json").read_text(encoding="utf-8-sig"))
    for item in inventory["components"]:
        for rel in item.get("license_files", []):
            target = root / rel
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / rel, target)
    lock = "tools/python_compute/windows/COMPUTE_RUNTIME_LOCK.json"
    shutil.copyfile(ROOT / lock, root / lock)
    (root / "NOTLIGHT_RELEASE_MANIFEST.json").write_text(json.dumps({
        "schema": "notlight.public-windows-bootstrap", "schema_version": 8, "downloaded_on_first_run": ["base"], "optional_on_demand": ["Seshat pinned source", "Paddle OCR"], "application": "NotLight.exe", "starter": "START_NOTLIGHT.bat"}), encoding="utf-8")
    qpdf = root / "tools/qpdf/windows/bin"
    qpdf.mkdir(parents=True)
    for name in ["qpdf.exe", "qpdf30.dll"]:
        (qpdf / name).write_bytes(b"synthetic, not an executable")
    def run():
        return subprocess.run([sys.executable, str(VALIDATOR), str(root)], capture_output=True, text=True)
    result = run()
    assert result.returncode == 0, result.stderr
    (root / "ffmpeg.exe").touch()
    result = run()
    assert result.returncode != 0 and "forbidden" in result.stderr
    (root / "ffmpeg.exe").unlink()
    (root / "tools/typst/packages/local/mitex/0.2.7/.NOTLIGHT_MITEX_PACKAGE_INFO.json").unlink()
    result = run()
    assert result.returncode != 0 and "MITEX_PACKAGE_INFO" in result.stderr


def test_release_workflow_includes_real_bootstrap_and_smoke():
    workflow = (ROOT / ".github/workflows/release-windows.yml").read_text()
    build = (ROOT / "tools/build_windows.ps1").read_text()
    assert "START_NOTLIGHT.bat --setup-only" in workflow
    assert "Public ZIP hash mismatch" in workflow
    assert "v40_71_release_candidate_smoke_test.gd" in build
    assert (ROOT / "tools/v40_71_release_candidate_smoke_test.gd").is_file()
    assert (ROOT / "tools/fixtures/export_runtime_smoke.pdf").read_bytes().startswith(b"%PDF-")
