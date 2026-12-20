#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Validate the user-facing Windows bootstrap package before publication."""
from __future__ import annotations

import hashlib
import re
import json
from pathlib import Path
import sys

SOURCE = Path(__file__).resolve().parents[1]
QPDF_HASHES = {
    "qpdf.exe": "9b3cb39a097df278b34cc1074955960e52916e7a5720b5614041b45dac132ea3",
    "qpdf30.dll": "b062982f97fcdc0c4985f840acb7115b93141143c78265a650d73bfdf7bbd739",
}
MITEX_DIGEST = "ea597cd5da751cfed1876b241bfdb129fef7a00708c6d547448aac8546c399c9"
MITEX_DIR = "tools/typst/packages/local/mitex/0.2.7"

REQUIRED = (
    "POPPLER_SHA256SUMS.txt",
    "POPPLER_SOURCE_INFO.md",
    "EIRTEAM_FFMPEG_SOURCE_INFO.md",
    "FFMPEG_SOURCE_INFO.md",
    "QPDF_SOURCE_INFO.md",
    "FORMULA_RUNTIME_SOURCE_INFO.md",
    "THIRD_PARTY_LICENSES/Poppler-Data-GPL-3.0.txt",
    "NotLight.exe",
    "NotLight.pck",
    "00_START_HERE.txt",
    "START_NOTLIGHT.bat",
    "SETUP_WINDOWS_DEPENDENCIES.ps1",
    "README_WINDOWS.txt",
    "SOURCE_CODE.txt",
    "LICENSE",
    "COPYRIGHT",
    "THIRD_PARTY_NOTICES.md",
    "CORRESPONDING_SOURCE.md",
    "THIRD_PARTY_COMPONENTS.json",
    "PYTHON_COMPUTE_SOURCE_INFO.md",
    "PADDLE_FORMULA_SOURCE_INFO.md",
    "RELEASE_COMPLIANCE.md",
    "tools/typst/packages/local/mitex/0.2.7/typst.toml",
    "tools/typst/packages/local/mitex/0.2.7/mitex.wasm",
    "tools/typst/packages/local/mitex/0.2.7/LICENSE",
    "tools/typst/packages/local/mitex/0.2.7/.NOTLIGHT_MITEX_PACKAGE_INFO.json",
    "THIRD_PARTY_LICENSES/Godot-MIT.txt",
    "THIRD_PARTY_LICENSES/GODOT_COPYRIGHT.txt",
    "THIRD_PARTY_LICENSES/QPDF-Apache-2.0.txt",
    "THIRD_PARTY_LICENSES/QPDF-NOTICE.md",
    "THIRD_PARTY_LICENSES/Typst-Apache-2.0.txt",
    "THIRD_PARTY_LICENSES/Typst-NOTICE.txt",
    "THIRD_PARTY_LICENSES/MiTeX-Apache-2.0.txt",
    "THIRD_PARTY_LICENSES/Paddle-Apache-2.0.txt",
    "tools/paddle_formula/sidecar/notlight_formula_ocr_sidecar.py",
    "tools/paddle_formula/sidecar/notlight_formula_runtime_probe.py",
    "tools/paddle_formula/windows/README.md",
    "tools/paddle_formula/windows/INSTALL_FORMULA_OCR.bat",
    "tools/paddle_formula/windows/INSTALL_CPU_RUNTIME.ps1",
    "tools/paddle_formula/windows/DOWNLOAD_MODEL.ps1",
    "tools/paddle_formula/windows/CHECK_RUNTIME.ps1",
    "tools/paddle_formula/windows/NATIVE_PROCESS.ps1",
    "tools/paddle_formula/windows/FORMULA_RUNTIME_LOCK.txt",
    "tools/python_compute/sidecar/notlight_math_compute_sidecar.py",
    "tools/python_compute/windows/INSTALL_COMPUTE_RUNTIME.bat",
    "tools/python_compute/windows/INSTALL_RUNTIME.ps1",
    "tools/python_compute/windows/CHECK_RUNTIME.ps1",
    "tools/python_compute/windows/COMPUTE_RUNTIME_LOCK.json",
    "tools/python_compute/windows/COMPUTE_RUNTIME_LOCK.txt",
    "THIRD_PARTY_LICENSES/CC0-1.0.txt",
    "NOTLIGHT_RELEASE_MANIFEST.json",
    "tools/optional_features_windows.ps1",
    "tools/seshat/README.md",
    "tools/seshat/install_windows.ps1",
    "tools/seshat/ensure_windows.ps1",
    "tools/seshat/runtime_windows.ps1",
    "tools/seshat/run_windows.ps1",
)

FORBIDDEN_DIRS = (
    "tools/runtimes/seshat",
    "tools/toolchains",
    "tools/.notlight-setup-temp",
    "tools/seshat/install-latest.log",
    ".godot",
    ".git",
    ".notlight-runtime-v6.json",
    ".notlight-runtime-v7.json",
    ".notlight-runtime-v8.json",
    "NOTLIGHT_BUILD_INFO.json",
    "NOTLIGHT_RUNTIME_MANIFEST.json",
    "tools/optional_jobs",
    "tools/downloads",
    "tools/paddle_formula/windows/.NOTLIGHT_RUNTIME_INFO.json",
    "release_out",
    "tools/paddle_formula/windows/.NOTLIGHT_RUNTIME_READY.json",
    "tools/python_compute/windows/.NOTLIGHT_COMPUTE_RUNTIME_READY.json",
    "dist",
    "addons/ffmpeg/win64",
    "addons/ffmpeg/linux64",
    "tools/ffmpeg/windows",
    "tools/poppler/windows",
    "tools/typst/windows",
    "tools/paddle_formula/windows/python",
    "tools/paddle_formula/windows/model",
    "tools/paddle_formula/windows/cache",
    "tools/python_compute/windows/python",
)

FORBIDDEN_NAMES = {
    "seshat.exe",
    "ffmpeg.exe",
    "ffprobe.exe",
    "pdfinfo.exe",
    "pdftoppm.exe",
    "poppler.dll",
    "typst.exe",
    "avcodec-60.dll",
    "avfilter-9.dll",
    "avformat-60.dll",
    "avutil-58.dll",
    "swresample-4.dll",
    "swscale-7.dll",
    "libgdffmpeg.windows.template_debug.x86_64.dll",
    "libgdffmpeg.windows.template_release.x86_64.dll",
}

EIRTEAM_ROOT_FILES = (
    "libgdffmpeg.windows.template_release.x86_64.dll",
    "avcodec-60.dll",
    "avfilter-9.dll",
    "avformat-60.dll",
    "avutil-58.dll",
    "swresample-4.dll",
    "swscale-7.dll",
)

FFMPEG_MIRROR = (
    "https://github.com/GyanD/codexffmpeg/releases/download/"
    "8.1.2/ffmpeg-8.1.2-essentials_build.zip"
)


def verify_bundled_files(root: Path, errors: list[str]) -> None:
    for name, digest in QPDF_HASHES.items():
        path = root / "tools/qpdf/windows/bin" / name
        if path.is_file() and hashlib.sha256(path.read_bytes()).hexdigest() != digest:
            errors.append(f"unexpected qpdf SHA-256: {name}")
    package = root / MITEX_DIR
    info = package / ".NOTLIGHT_MITEX_PACKAGE_INFO.json"
    if info.is_file():
        try:
            meta = json.loads(info.read_text(encoding="utf-8-sig"))
            # Match the Windows preparation script's case-insensitive path order.
            files = {f.relative_to(package).as_posix(): f for f in package.rglob("*")
                     if f.is_file() and f != info}
            summary = "".join(f"{key}\t{hashlib.sha256(files[key].read_bytes()).hexdigest()}\n"
                              for key in sorted(files, key=str.casefold))
            if (not isinstance(meta, dict) or meta.get("schema") != "notlight.mitex-package-provenance"
                    or meta.get("version") != "0.2.7" or meta.get("package") != "mitex"
                    or meta.get("content_digest_sha256") != MITEX_DIGEST
                    or hashlib.sha256(summary.encode()).hexdigest() != MITEX_DIGEST):
                errors.append("MiTeX package content or provenance mismatch")
        except ValueError as exc:
            errors.append(f"invalid MiTeX provenance: {exc}")


def main() -> int:
    if len(sys.argv) != 2:
        print("usage: validate_windows_bootstrap_release.py PACKAGE_DIR", file=sys.stderr)
        return 2

    root = Path(sys.argv[1]).resolve()
    if not root.is_dir():
        print(f"ERROR: package directory does not exist: {root}", file=sys.stderr)
        return 2

    errors: list[str] = []

    for rel in REQUIRED:
        if not (root / rel).is_file():
            errors.append(f"missing required release file: {rel}")

        elif (root / rel).stat().st_size == 0:
            errors.append(f"empty required release file: {rel}")

    verify_bundled_files(root, errors)
    # A stale dist must not supply different installers, locks or licenses.
    origins = {"POPPLER_SHA256SUMS.txt": "tools/poppler/RUNTIME_SHA256SUMS.txt",
               "THIRD_PARTY_COMPONENTS.json": "THIRD_PARTY_COMPONENTS.json",
               "LICENSE": "LICENSE", "COPYRIGHT": "COPYRIGHT"}
    for rel in REQUIRED:
        if rel.startswith("tools/") and not rel.startswith(MITEX_DIR + "/"):
            origins[rel] = rel
        elif rel in {"START_NOTLIGHT.bat", "SETUP_WINDOWS_DEPENDENCIES.ps1"}:
            origins[rel] = "tools/release/" + rel
    for rel, origin in origins.items():
        target = root / rel
        if target.is_file() and target.read_bytes() != (SOURCE / origin).read_bytes():
            errors.append(f"release file differs from source: {rel}")

    inventory = root / "THIRD_PARTY_COMPONENTS.json"
    if inventory.is_file():
        try:
            for item in json.loads((SOURCE / "THIRD_PARTY_COMPONENTS.json").read_text(encoding="utf-8-sig"))["components"]:
                for rel in item.get("license_files", []):
                    if not (root / rel).is_file():
                        errors.append(f"missing inventoried license: {rel}")
                    elif (root / rel).read_bytes() != (SOURCE / rel).read_bytes():
                        errors.append(f"altered inventoried license: {rel}")
        except (ValueError, KeyError, TypeError) as exc:
            errors.append(f"invalid component inventory: {exc}")

    for rel in FORBIDDEN_DIRS:
        if (root / rel).exists():
            errors.append(f"forbidden generated/download-at-first-run path in public ZIP: {rel}")

    for path in root.rglob("*"):
        rel = path.relative_to(root).as_posix()
        if path.is_symlink() or (hasattr(path, "is_junction") and path.is_junction()):
            errors.append(f"forbidden link: {rel}")
        if path.name.startswith((".notlight-setup-temp-", ".setup-temp-", ".python-backup-")) or path.name == "__pycache__":
            errors.append(f"forbidden temporary path: {rel}")
        if path.is_file() and path.suffix.lower() in {".exe", ".dll", ".pck", ".wasm", ".zip", ".whl", ".pyc", ".pyd", ".so"} and rel not in {
                "NotLight.exe", "NotLight.pck", "tools/qpdf/windows/bin/qpdf.exe",
                "tools/qpdf/windows/bin/qpdf30.dll", MITEX_DIR + "/mitex.wasm"}:
            errors.append(f"forbidden extra binary: {rel}")
        if path.is_file() and path.name.lower() in FORBIDDEN_NAMES:
            errors.append(
                "forbidden downloaded runtime binary in public ZIP: "
                + path.relative_to(root).as_posix()
            )

    if (root / "NotLightBoard.exe").exists() or (root / "NotLightBoard.pck").exists():
        errors.append("legacy NotLightBoard application artifact is present")

    start_bat = root / "START_NOTLIGHT.bat"
    if start_bat.is_file():
        text = start_bat.read_text(encoding="utf-8-sig", errors="replace")
        if "NotLight.exe" not in text:
            errors.append("START_NOTLIGHT.bat does not launch NotLight.exe")
        if "SETUP_WINDOWS_DEPENDENCIES.ps1" not in text:
            errors.append("START_NOTLIGHT.bat does not invoke first-run dependency setup")

    setup_script = root / "SETUP_WINDOWS_DEPENDENCIES.ps1"
    if setup_script.is_file():
        text = setup_script.read_text(encoding="utf-8-sig", errors="replace")
        for name in EIRTEAM_ROOT_FILES:
            if name not in text:
                errors.append(
                    "first-run setup does not restore required root-level "
                    f"EIRTeam runtime: {name}"
                )
        if FFMPEG_MIRROR not in text:
            errors.append("first-run setup does not use the pinned FFmpeg GitHub mirror")
        for token in ("INSTALL_CPU_RUNTIME.ps1", "ensure_windows.ps1", "Test-NotLightSeshatFiles", "PP-FormulaNet_plus-S"):
            if token in text:
                errors.append("optional recognition must not be required by bootstrap: " + token)
        for compute_token in (
            "tools\\python_compute\\windows\\python\\python.exe",
            ".NOTLIGHT_COMPUTE_RUNTIME_READY.json",
            "INSTALL_RUNTIME.ps1",
            "CPython 3.13.15",
            "SymPy 1.14.0",
        ):
            if compute_token not in text:
                errors.append(
                    "first-run setup does not declare required Python Compute bootstrap token: "
                    + compute_token
                )


    compute_lock = root / "tools/python_compute/windows/COMPUTE_RUNTIME_LOCK.json"
    if compute_lock.is_file():
        try:
            lock = json.loads(compute_lock.read_text(encoding="utf-8-sig"))
            expected_python = {
                "version": "3.13.15",
                "distribution": "windows-embeddable-x64",
                "filename": "python-3.13.15-embed-amd64.zip",
                "url": "https://www.python.org/ftp/python/3.13.15/python-3.13.15-embed-amd64.zip",
                "sha256": "d1f04d990aee1253d8569e8e5104e30fa9f5fa830899f14843448872d936a2cf",
                "size_bytes": 11009825,
                "pth_file": "python313._pth",
            }
            if lock.get("schema") != "notlight.python-compute-runtime-lock" or lock.get("version") != 1:
                errors.append("invalid Python Compute runtime lock schema/version")
            if lock.get("python") != expected_python:
                errors.append("Python Compute runtime lock does not match the verified CPython 3.13.15 release artifact")
            packages = {item.get("name"): item for item in lock.get("packages", []) if isinstance(item, dict)}
            if packages.get("sympy", {}).get("sha256") != "e091cc3e99d2141a0ba2847328f5479b05d94a6635cb96148ccb3f34671bd8f5":
                errors.append("Python Compute runtime lock has an unexpected SymPy wheel hash")
            if packages.get("mpmath", {}).get("sha256") != "a0b2b9fe80bbcd81a6647ff13108738cfb482d481d826cc0e02f5b35e5c88d2c":
                errors.append("Python Compute runtime lock has an unexpected mpmath wheel hash")
        except Exception as exc:
            errors.append(f"invalid Python Compute runtime lock: {exc}")

    # qpdf is intentionally distributed under Apache-2.0. Only the audited pair
    # is allowed in the public qpdf runtime directory.
    qpdf_bin = root / "tools/qpdf/windows/bin"
    if not qpdf_bin.is_dir():
        errors.append("bundled qpdf runtime directory is missing")
    else:
        allowed = {"qpdf.exe", "qpdf30.dll"}
        names = {p.name for p in qpdf_bin.iterdir()}
        missing = sorted(allowed - names)
        extras = sorted(names - allowed)
        if missing:
            errors.append("missing qpdf runtime files: " + ", ".join(missing))
        if extras:
            errors.append("unexpected qpdf runtime files: " + ", ".join(extras))

    manifest = root / "NOTLIGHT_RELEASE_MANIFEST.json"
    if manifest.is_file():
        try:
            data = json.loads(manifest.read_text(encoding="utf-8-sig"))
            if data.get("schema") != "notlight.public-windows-bootstrap":
                errors.append("invalid public release manifest schema")
            if data.get("schema_version") != 8 or any("Seshat" in item or "Paddle" in item for item in data.get("downloaded_on_first_run", [])) or not any("Seshat" in item for item in data.get("optional_on_demand", [])):
                errors.append("manifest does not declare optional recognition correctly")
            if not re.fullmatch(r"[0-9A-Za-z][0-9A-Za-z._-]{0,63}", data.get("version", "")):
                errors.append("invalid release version")
            if not re.fullmatch(r"local-source-checkout|[0-9a-f]{40}", data.get("source_commit", "")):
                errors.append("invalid release source revision")
            if not any("Paddle" in item for item in data.get("optional_on_demand", [])):
                errors.append("optional Paddle OCR declaration missing")
            if data.get("application") != "NotLight.exe":
                errors.append("public release manifest application must be NotLight.exe")
            if data.get("starter") != "START_NOTLIGHT.bat":
                errors.append("public release manifest starter must be START_NOTLIGHT.bat")
        except Exception as exc:
            errors.append(f"invalid NOTLIGHT_RELEASE_MANIFEST.json: {exc}")

    if errors:
        for error in errors:
            print(f"ERROR: {error}", file=sys.stderr)
        print(
            f"Windows bootstrap release validation failed: {len(errors)} error(s).",
            file=sys.stderr,
        )
        return 1

    print("Windows bootstrap release validation passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
