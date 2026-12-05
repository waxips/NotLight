#!/usr/bin/env python3
"""Pure-stdlib verifier for the private NotLight Formula OCR Python runtime.

This file intentionally avoids importing Paddle/PaddleX. It exists so Windows
PowerShell never has to pass multi-line Python source through ``python -c``;
Windows PowerShell 5.1 has legacy native-argument quoting semantics that can
silently alter embedded quotes before CPython receives them.
"""
from __future__ import annotations

import argparse
import importlib.metadata as metadata
import json
import re
import struct
import sys
from pathlib import Path
from typing import Iterable

FORBIDDEN_PACKAGES: tuple[str, ...] = (
    "paddleocr",
    "langchain",
    "langchain-core",
    "langchain-community",
    "langchain-openai",
    "langchain-text-splitters",
    "openai",
)
_REQUIREMENT_RE = re.compile(
    r"^\s*([A-Za-z0-9_.-]+)(?:\[[^\]]+\])?==([^\s;#]+)\s*(?:#.*)?$"
)


def _canonical(name: str) -> str:
    return re.sub(r"[-_.]+", "-", name).lower()


def _read_lock(path: Path) -> dict[str, str]:
    expected: dict[str, str] = {}
    for line_number, raw_line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        line = raw_line.strip()
        if not line or line.startswith("#"):
            continue
        match = _REQUIREMENT_RE.fullmatch(line)
        if match is None:
            raise ValueError(f"Unsupported lock entry at line {line_number}: {raw_line}")
        name = _canonical(match.group(1))
        version = match.group(2)
        previous = expected.get(name)
        if previous is not None and previous != version:
            raise ValueError(f"Conflicting lock versions for {name}: {previous} vs {version}")
        expected[name] = version
    if not expected:
        raise ValueError("Runtime lock contains no pinned requirements")
    return expected


def _installed_version(name: str) -> str | None:
    try:
        return metadata.version(name)
    except metadata.PackageNotFoundError:
        return None


def _inspect(lock: Path, paddle_version: str, paddlex_version: str) -> dict[str, object]:
    expected = _read_lock(lock)
    expected["paddlepaddle"] = paddle_version
    # Require the explicit direct backend version even if the lock is later edited badly.
    lock_paddlex = expected.get("paddlex")
    if lock_paddlex != paddlex_version:
        raise ValueError(
            f"Runtime lock must pin paddlex=={paddlex_version}; found {lock_paddlex!r}"
        )

    installed: dict[str, str | None] = {}
    mismatches: list[str] = []
    for name, wanted in sorted(expected.items()):
        actual = _installed_version(name)
        installed[name] = actual
        if actual != wanted:
            mismatches.append(f"{name}: expected {wanted}, got {actual or 'NOT INSTALLED'}")

    forbidden_installed: list[str] = []
    for name in FORBIDDEN_PACKAGES:
        actual = _installed_version(name)
        installed[name] = actual
        if actual is not None:
            forbidden_installed.append(name)

    return {
        "ok": not mismatches and not forbidden_installed,
        "expected": expected,
        "installed": installed,
        "mismatches": mismatches,
        "forbidden_installed": forbidden_installed,
    }


def _emit(payload: object) -> None:
    print(json.dumps(payload, ensure_ascii=True, separators=(",", ":")))


def _cmd_python_info(_: argparse.Namespace) -> int:
    _emit(
        {
            "ok": True,
            "version": ".".join(map(str, sys.version_info[:3])),
            "bits": struct.calcsize("P") * 8,
            "executable": str(Path(sys.executable).resolve()),
        }
    )
    return 0


def _cmd_inspect(args: argparse.Namespace, *, fail_on_contract: bool) -> int:
    try:
        result = _inspect(Path(args.lock), args.expected_paddle, args.expected_paddlex)
    except Exception as exc:  # installer-facing structured failure
        _emit({"ok": False, "probe_error": f"{type(exc).__name__}: {exc}"})
        return 3
    _emit(result)
    if fail_on_contract and not bool(result["ok"]):
        return 2
    return 0


def _cmd_argv_roundtrip(args: argparse.Namespace) -> int:
    _emit({"ok": True, "values": list(args.value)})
    return 0


def _cmd_self_test(_: argparse.Namespace) -> int:
    # Test only pure parser/canonicalization behavior; do not inspect host packages.
    checks = {
        "canonical": _canonical("OpenCV_Contrib.Python") == "opencv-contrib-python",
        "forbidden_unique": len(FORBIDDEN_PACKAGES) == len(set(FORBIDDEN_PACKAGES)),
        "python_bits": struct.calcsize("P") * 8 in (32, 64),
    }
    ok = all(checks.values())
    _emit({"ok": ok, "checks": checks})
    return 0 if ok else 4


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("python-info")
    sub.add_parser("self-test")
    argv_roundtrip = sub.add_parser("argv-roundtrip")
    argv_roundtrip.add_argument("--value", action="append", default=[])
    for name in ("inspect-packages", "verify-packages"):
        child = sub.add_parser(name)
        child.add_argument("--lock", required=True)
        child.add_argument("--expected-paddle", required=True)
        child.add_argument("--expected-paddlex", required=True)
    return parser


def main(argv: Iterable[str] | None = None) -> int:
    args = build_parser().parse_args(list(argv) if argv is not None else None)
    if args.command == "python-info":
        return _cmd_python_info(args)
    if args.command == "self-test":
        return _cmd_self_test(args)
    if args.command == "argv-roundtrip":
        return _cmd_argv_roundtrip(args)
    if args.command == "inspect-packages":
        return _cmd_inspect(args, fail_on_contract=False)
    if args.command == "verify-packages":
        return _cmd_inspect(args, fail_on_contract=True)
    raise AssertionError(args.command)


if __name__ == "__main__":
    raise SystemExit(main())
