from __future__ import annotations

import importlib.util
import json
import subprocess
import sys
from pathlib import Path
from typing import Any

import pytest

ROOT = Path(__file__).resolve().parents[1]
SIDECAR = ROOT / "tools/python_compute/sidecar/notlight_math_compute_sidecar.py"


def load_sidecar() -> Any:
    spec = importlib.util.spec_from_file_location("notlight_math_compute_v51_odd_root", SIDECAR)
    assert spec is not None and spec.loader is not None
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def n(value: int) -> dict[str, Any]:
    return {"type": "number", "value": str(value)}


def sym(name: str) -> dict[str, Any]:
    return {"type": "symbol", "name": name}


def neg(value: dict[str, Any]) -> dict[str, Any]:
    return {"type": "neg", "arg": value}


def add(*values: dict[str, Any]) -> dict[str, Any]:
    return {"type": "add", "args": list(values)}


def eq(left: dict[str, Any], right: dict[str, Any]) -> dict[str, Any]:
    return {"type": "relation", "op": "eq", "left": left, "right": right}


def odd_root_wire(value: dict[str, Any], degree: int) -> dict[str, Any]:
    assert degree >= 3 and degree % 2 == 1
    return {
        "type": "div",
        "numerator": value,
        "denominator": {
            "type": "pow",
            "base": {"type": "pow", "base": value, "exponent": n(degree - 1)},
            "exponent": {"type": "div", "numerator": n(1), "denominator": n(degree)},
        },
    }


def document(expression: dict[str, Any]) -> dict[str, Any]:
    return {
        "schema": "notlight.math",
        "version": 1,
        "domain": "real",
        "expressions": [expression],
        "symbols": [],
    }


def request(request_id: str, expression: dict[str, Any], operation: str, symbol: str = "") -> dict[str, Any]:
    payload = {
        "type": "request",
        "protocol_version": 1,
        "request_id": request_id,
        "operation": operation,
        "math": document(expression),
        "symbol": symbol,
    }
    payload["math"]["symbols"] = sorted(_symbols(expression))
    return payload


def _symbols(node: Any) -> set[str]:
    if isinstance(node, list):
        result: set[str] = set()
        for item in node:
            result.update(_symbols(item))
        return result
    if not isinstance(node, dict):
        return set()
    result = {str(node["name"])} if node.get("type") == "symbol" else set()
    for value in node.values():
        result.update(_symbols(value))
    return result


def test_godot_odd_root_wire_is_function_free() -> None:
    source = (ROOT / "scripts/math/math_contract_v1.gd").read_text(encoding="utf-8")
    root_block = source[source.index("if kind == NODE_ROOT:"):source.index("var result: Dictionary = node.duplicate(true)")]
    assert 'function_call("sign"' not in root_block
    assert 'function_call("abs"' not in root_block
    assert '"name": "root"' not in root_block
    assert 'return divide(encoded_radicand, magnitude_factor)' in root_block
    assert 'power(encoded_radicand.duplicate(true), number(str(degree - 1)))' in root_block


def test_sidecar_restores_odd_carrier_before_sympy_and_preserves_zero() -> None:
    module = load_sidecar()
    x = sym("x")
    carrier = odd_root_wire(x, 3)
    canonical = module._canonicalize_indexed_root_core_wire_ast(carrier)
    assert canonical == {"type": "root", "radicand": x, "degree": 3}

    zero_result = module._compute(request("cube-zero", odd_root_wire(n(0), 3), "evaluate"))
    assert zero_result["ok"] is True
    assert zero_result["representations"]["plain"] == "0"


@pytest.mark.parametrize(
    ("expression", "operation", "symbol", "expected"),
    [
        (odd_root_wire(neg(n(216)), 3), "evaluate", "", "-6"),
        (odd_root_wire(neg(n(32)), 5), "evaluate", "", "-2"),
        (eq(odd_root_wire(sym("x"), 3), n(2)), "solve", "x", "x = 8"),
        (eq(odd_root_wire(sym("x"), 3), n(0)), "solve", "x", "x = 0"),
        (eq(odd_root_wire(add(sym("x"), neg(n(1))), 3), n(2)), "solve", "x", "x = 9"),
    ],
)
def test_odd_roots_work_with_no_root_sign_or_abs_function_support(
    expression: dict[str, Any], operation: str, symbol: str, expected: str
) -> None:
    module = load_sidecar()
    module.ALLOWED_FUNCTIONS = frozenset({"sqrt"})
    payload = json.loads(json.dumps(request("odd-root-regression", expression, operation, symbol)))
    result = module._compute(payload)
    assert result["ok"] is True, result
    assert result["representations"]["plain"] == expected


def test_real_jsonl_process_handles_odd_negative_root_with_function_free_wire() -> None:
    process = subprocess.Popen(
        [sys.executable, "-E", "-s", str(SIDECAR), "--serve", "--protocol-version", "1"],
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        encoding="utf-8",
    )
    assert process.stdin is not None and process.stdout is not None and process.stderr is not None
    ready = json.loads(process.stdout.readline())
    assert ready["type"] == "ready"
    assert ready["runtime"]["sidecar_build"] == "v40_51-odd-root-arithmetic-wire"
    payload = request("real-cube-minus-216", odd_root_wire(neg(n(216)), 3), "evaluate")
    serialized = json.dumps(payload, ensure_ascii=False, separators=(",", ":"))
    assert '"type":"function"' not in serialized
    try:
        process.stdin.write(serialized + "\n")
        process.stdin.flush()
        result = json.loads(process.stdout.readline())
        assert result["ok"] is True, result
        assert result["representations"]["plain"] == "-6"
    finally:
        process.terminate()
        process.wait(timeout=5)
    assert process.stderr.read().strip() == ""
