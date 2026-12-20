# SPDX-License-Identifier: GPL-3.0-or-later
"""Exercise the public-package validator against synthetic package contents."""
import hashlib
import importlib.util
import json
from pathlib import Path
import shutil
import sys

ROOT = Path(__file__).resolve().parents[1]
VALIDATOR = ROOT / "tools/validate_windows_bootstrap_release.py"
spec = importlib.util.spec_from_file_location("bootstrap_validator", VALIDATOR)
validator = importlib.util.module_from_spec(spec)
spec.loader.exec_module(validator)


def test_public_package_contract(tmp_path, monkeypatch, capsys):
    root = tmp_path / "package with spaces"
    for rel in validator.REQUIRED:
        p = root / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        if (ROOT / rel).is_file() and not rel.startswith(validator.MITEX_DIR + "/"):
            shutil.copyfile(ROOT / rel, p)
        else:
            p.write_text("synthetic fixture", encoding="utf-8")
    shutil.copyfile(ROOT / "tools/poppler/RUNTIME_SHA256SUMS.txt", root / "POPPLER_SHA256SUMS.txt")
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
        "schema": "notlight.public-windows-bootstrap", "schema_version": 8, "version": "v0.3.0", "source_commit": "a" * 40, "downloaded_on_first_run": ["base"], "optional_on_demand": ["Seshat pinned source", "Paddle OCR"], "application": "NotLight.exe", "starter": "START_NOTLIGHT.bat"}), encoding="utf-8")
    qpdf = root / "tools/qpdf/windows/bin"
    qpdf.mkdir(parents=True)
    for name in ["qpdf.exe", "qpdf30.dll"]:
        (qpdf / name).write_bytes(b"synthetic, not an executable")
    (root / validator.MITEX_DIR / ".NOTLIGHT_MITEX_PACKAGE_INFO.json").write_text("{}", encoding="utf-8")
    # First prove the real release pins reject the fake binaries.
    monkeypatch.setattr(sys, "argv", [str(VALIDATOR), str(root)])
    assert validator.main() == 1
    errors = capsys.readouterr().err
    assert "qpdf SHA-256" in errors and "MiTeX package content" in errors

    # The source-only test tree has no provider binaries. Give synthetic
    # bytes their own test pins without introducing a CLI bypass.
    monkeypatch.setattr(validator, "QPDF_HASHES", {
        name: hashlib.sha256((qpdf / name).read_bytes()).hexdigest() for name in validator.QPDF_HASHES})
    package = root / validator.MITEX_DIR
    info = package / ".NOTLIGHT_MITEX_PACKAGE_INFO.json"
    summary = "".join(f"{p.name}\t{hashlib.sha256(p.read_bytes()).hexdigest()}\n"
                      for p in sorted(package.iterdir(), key=lambda p: p.name.lower()) if p != info)
    digest = hashlib.sha256(summary.encode()).hexdigest()
    monkeypatch.setattr(validator, "MITEX_DIGEST", digest)
    info.write_text(json.dumps({"schema": "notlight.mitex-package-provenance", "version": "0.2.7",
                                "package": "mitex", "content_digest_sha256": digest}), encoding="utf-8")
    assert validator.main() == 0, capsys.readouterr().err
    for name in ("ffmpeg.exe", "unexpected.dll", ".notlight-runtime-v8.json"):
        (root / name).touch()
        assert validator.main() != 0 and "forbidden" in capsys.readouterr().err
        (root / name).unlink()
    for path in (package / "mitex.wasm", qpdf / "qpdf30.dll", root / lock,
                 root / "THIRD_PARTY_LICENSES/Poppler-Data-GPL-3.0.txt"):
        before = path.read_bytes()
        path.write_bytes(before + b"!")
        assert validator.main() != 0, path
        path.write_bytes(before)
    assert validator.main() == 0
    capsys.readouterr()
    info.unlink()
    assert validator.main() != 0 and "MITEX_PACKAGE_INFO" in capsys.readouterr().err


def test_release_workflow_includes_real_bootstrap_and_smoke():
    workflow = (ROOT / ".github/workflows/release-windows.yml").read_text()
    build = (ROOT / "tools/build_windows.ps1").read_text()
    assert "START_NOTLIGHT.bat --setup-only" in workflow
    assert "Public ZIP hash mismatch" in workflow
    assert "v40_71_release_candidate_smoke_test.gd" in build
    assert (ROOT / "tools/v40_71_release_candidate_smoke_test.gd").is_file()
    assert (ROOT / "tools/fixtures/export_runtime_smoke.pdf").read_bytes().startswith(b"%PDF-")
