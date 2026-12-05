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
    spec = importlib.util.spec_from_file_location("notlight_math_compute_v51_protocol", SIDECAR)
    assert spec is not None and spec.loader is not None
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def n(value: int | str) -> dict[str, Any]:
    return {"type": "number", "value": str(value)}


def sym(name: str) -> dict[str, Any]:
    return {"type": "symbol", "name": name}


def neg(value: dict[str, Any]) -> dict[str, Any]:
    return {"type": "neg", "arg": value}


def add(*values: dict[str, Any]) -> dict[str, Any]:
    return {"type": "add", "args": list(values)}


def root(value: dict[str, Any], degree: int | float | str = 2) -> dict[str, Any]:
    return {"type": "root", "radicand": value, "degree": degree}


def wire_root(value: dict[str, Any], degree: int = 2) -> dict[str, Any]:
    if degree == 2:
        return {"type": "function", "name": "sqrt", "args": [value]}
    reciprocal = {"type": "div", "numerator": n(1), "denominator": n(degree)}
    if degree % 2 == 1:
        return {
            "type": "div",
            "numerator": value,
            "denominator": {
                "type": "pow",
                "base": {"type": "pow", "base": value, "exponent": n(degree - 1)},
                "exponent": reciprocal,
            },
        }
    return {"type": "pow", "base": value, "exponent": reciprocal}


def eq(left: dict[str, Any], right: dict[str, Any]) -> dict[str, Any]:
    return {"type": "relation", "op": "eq", "left": left, "right": right}


def document(expression: dict[str, Any]) -> dict[str, Any]:
    return {
        "schema": "notlight.math",
        "version": 1,
        "domain": "real",
        "expressions": [expression],
        "symbols": ["x"],
    }


def request(request_id: str, expression: dict[str, Any], operation: str = "solve", symbol: str = "x") -> dict[str, Any]:
    return {
        "type": "request",
        "protocol_version": 1,
        "request_id": request_id,
        "operation": operation,
        "math": document(expression),
        "symbol": symbol,
    }


def test_godot_uses_one_canonical_math_contract_json_boundary() -> None:
    codec = (ROOT / "scripts/math/math_compute_wire_v1.gd").read_text(encoding="utf-8")
    provider = (ROOT / "scripts/math/sympy_math_computation_provider.gd").read_text(encoding="utf-8")
    tools = (ROOT / "scripts/math/python_compute_tools.gd").read_text(encoding="utf-8")
    assert "class_name MathComputeWireV1" in codec
    assert "request.to_protocol()" in codec
    assert "JSON.parse_string(encoded_text)" in codec
    assert "decoded_math != expected_math" in codec
    assert 'protocol["wire"]' not in codec
    assert '"name": "sqrt"' in (ROOT / "scripts/math/math_contract_v1.gd").read_text(encoding="utf-8")
    contract = (ROOT / "scripts/math/math_contract_v1.gd").read_text(encoding="utf-8")
    assert 'function_call("sign"' not in contract
    assert 'function_call("abs"' not in contract
    assert 'var even_power: Dictionary = power(' in contract
    assert 'return divide(encoded_radicand, magnitude_factor)' in contract
    assert 'result["degree"] = str(degree)' not in codec
    assert "MathComputeWireV1.encode_request(request)" in provider
    assert "runtime_signature_compatible(runtime)" in provider
    assert "runtime_build_is_current(runtime)" in provider
    assert "sidecar build/wire identity mismatch" not in provider
    assert "static func runtime_signature_compatible" in tools


def test_sidecar_accepts_first_class_and_all_legacy_v1_root_degree_spellings() -> None:
    module = load_sidecar()
    assert module.ROOT_DEGREE_ENCODING == "v1-sqrt-arithmetic-indexed-root"
    assert module.SIDECAR_BUILD_ID == "v40_51-odd-root-arithmetic-wire"
    assert module._wire_root_degree(2) == 2
    assert module._wire_root_degree(2.0) == 2
    assert module._wire_root_degree("2") == 2
    module._validate_wire_envelope({})
    module._validate_wire_envelope({"wire": {
        "schema": module.WIRE_SCHEMA,
        "version": module.WIRE_VERSION,
        "root_degree": "decimal-string",
    }})
    module._validate_wire_envelope({"wire": {
        "schema": module.WIRE_SCHEMA,
        "version": module.WIRE_VERSION,
        "root_degree": module.ROOT_DEGREE_ENCODING,
    }})
    with pytest.raises(module.ProtocolError):
        module._validate_wire_envelope({"wire": {
            "schema": module.WIRE_SCHEMA,
            "version": module.WIRE_VERSION,
            "root_degree": "lossy-float",
        }})


@pytest.mark.parametrize("bad_degree", ["", 1, 65, 2.5, "2.5", "two", " 2", "02x"])
def test_invalid_root_degrees_fail_closed(bad_degree: Any) -> None:
    module = load_sidecar()
    x = sym("x")
    with pytest.raises(module.ProtocolError):
        module._compute(request("bad-root-degree", eq(root(add(x, n(1)), bad_degree), n(3))))


def test_exact_gui_root_regressions_compute_after_plain_json_round_trip() -> None:
    module = load_sidecar()
    x = sym("x")
    cases = [
        ("simple-root", eq(wire_root(add(x, n(5))), n(4)), "x = 11"),
        (
            "multi-root",
            eq(add(wire_root(add(x, n(1))), wire_root(add(x, neg(n(2))))), n(3)),
            "x = 3",
        ),
    ]
    for request_id, expression, expected in cases:
        payload = request(request_id, expression)
        decoded_request = json.loads(json.dumps(payload, ensure_ascii=False))
        result = module._compute(decoded_request)
        decoded_result = json.loads(json.dumps(result, ensure_ascii=False))
        assert decoded_result["ok"] is True
        assert decoded_result["representations"]["plain"] == expected


def test_real_jsonl_sidecar_accepts_current_requests_without_build_gating() -> None:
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
    x = sym("x")
    requests = [
        request("gui-root-simple", eq(wire_root(add(x, n(5))), n(4))),
        request("gui-root-multi", eq(add(wire_root(add(x, n(1))), wire_root(add(x, neg(n(2))))), n(3))),
        {
            "type": "request",
            "protocol_version": 1,
            "request_id": "gui-root-cube-evaluate",
            "operation": "evaluate",
            "math": document(wire_root(neg(n(216)), 3)),
            "symbol": "",
        },
        {
            "type": "request",
            "protocol_version": 1,
            "request_id": "gui-system",
            "operation": "solve",
            "math": {
                "schema": "notlight.math",
                "version": 1,
                "domain": "real",
                "expressions": [
                    eq(add({"type": "mul", "args": [n(2), x]}, sym("y")), n(7)),
                    eq(add(x, neg(sym("y"))), n(2)),
                ],
                "symbols": ["x", "y"],
            },
            "symbol": "",
        },
    ]
    expected = ["x = 11", "x = 3", "-6", "x = 3\ny = 1"]
    try:
        for payload, expected_plain in zip(requests, expected, strict=True):
            process.stdin.write(json.dumps(payload, ensure_ascii=False, separators=(",", ":")) + "\n")
            process.stdin.flush()
            result = json.loads(process.stdout.readline())
            assert result["ok"] is True, result
            assert result["representations"]["plain"] == expected_plain
    finally:
        process.terminate()
        process.wait(timeout=5)
    assert process.stderr.read().strip() == ""



def test_gui_wire_never_sends_first_class_root_node_to_python() -> None:
    """Regression for the real Godot debugger failure from v48.

    A compatible protocol-v1 peer may predate NODE_ROOT and every indexed-root
    helper function. The GUI boundary therefore exposes no root/sign/abs function
    for indexed roots; only baseline arithmetic nodes cross.
    """
    contract = (ROOT / "scripts/math/math_contract_v1.gd").read_text(encoding="utf-8")
    assert 'if kind == NODE_ROOT:' in contract
    assert '"name": "sqrt"' in contract
    assert 'function_call("sign"' not in contract
    assert 'function_call("abs"' not in contract
    assert 'magnitude_factor' in contract
    assert 'encoded_radicand' in contract

    x = sym("x")
    payload = {
        "type": "request",
        "protocol_version": 1,
        "request_id": "compat-indexed-root",
        "operation": "evaluate",
        "math": document(wire_root(neg(n(216)), 3)),
        "symbol": "",
    }

    def reject_first_class_root(value: Any) -> None:
        if isinstance(value, dict):
            assert value.get("type") != "root", value
            for child in value.values():
                reject_first_class_root(child)
        elif isinstance(value, list):
            for child in value:
                reject_first_class_root(child)

    reject_first_class_root(payload["math"])

    def reject_named_root_function(value: Any) -> None:
        if isinstance(value, dict):
            assert not (value.get("type") == "function" and value.get("name") == "root"), value
            for child in value.values():
                reject_named_root_function(child)
        elif isinstance(value, list):
            for child in value:
                reject_named_root_function(child)

    reject_named_root_function(payload["math"])
    module = load_sidecar()
    # Reproduce the user's real v49/v50 failure modes with the narrowest function
    # vocabulary actually needed by the successful GUI cases: indexed roots must
    # not depend on root/sign/abs being accepted at all.
    module.ALLOWED_FUNCTIONS = frozenset({"sqrt"})
    result = module._compute(json.loads(json.dumps(payload)))
    assert result["ok"] is True
    assert result["representations"]["plain"] == "-6"

def test_sidecar_self_test_and_godot_smoke_contain_exact_user_regressions() -> None:
    sidecar = SIDECAR.read_text(encoding="utf-8")
    smoke = (ROOT / "tools/math_compute_input_smoke_test.gd").read_text(encoding="utf-8")
    assert "_run_root_transport_smoke()" in sidecar
    assert "startup-root-simple" in sidecar and "startup-root-multi" in sidecar
    assert "startup-root-cube-evaluate" in sidecar
    assert '"name": "sqrt"' in sidecar
    assert '"name": "sign"' not in sidecar[sidecar.index("def _root_transport_smoke_requests"):sidecar.index("def _run_root_transport_smoke")]
    assert '"name": "abs"' not in sidecar[sidecar.index("def _root_transport_smoke_requests"):sidecar.index("def _run_root_transport_smoke")]
    assert r'"\\sqrt{x+1}=3"' in smoke
    assert r'"\\sqrt{x+1}+\\sqrt{x-2}=3"' in smoke
    assert "MathComputeWireV1.encode_request(request)" in smoke
