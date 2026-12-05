from __future__ import annotations

import importlib.util
import json
import subprocess
import sys
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[1]
SIDECAR = ROOT / "tools/python_compute/sidecar/notlight_math_compute_sidecar.py"


def load_sidecar() -> Any:
    spec = importlib.util.spec_from_file_location("notlight_math_compute_v45", SIDECAR)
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


def wire_root(value: dict[str, Any], degree: int) -> dict[str, Any]:
    # Legacy v1 transport/persisted spelling retained only for compatibility tests.
    return {"type": "function", "name": "root", "args": [value, n(degree)]}


def eq(left: dict[str, Any], right: dict[str, Any]) -> dict[str, Any]:
    return {"type": "relation", "op": "eq", "left": left, "right": right}


def compute(module: Any, operation: str, expression: dict[str, Any], symbol: str = "") -> dict[str, Any]:
    return module._compute({
        "type": "request",
        "protocol_version": 1,
        "request_id": f"v45-{operation}",
        "operation": operation,
        "math": {"schema": "notlight.math", "version": 1, "domain": "real", "expressions": [expression]},
        "symbol": symbol,
    })


def test_wire_root_function_is_canonicalized_before_root_solver() -> None:
    module = load_sidecar()
    x = sym("x")
    cases = [
        ("evaluate", wire_root(n(196), 2), "", "14"),
        ("evaluate", wire_root(neg(n(216)), 3), "", "-6"),
        ("evaluate", wire_root(n(81), 4), "", "3"),
        ("solve", eq(wire_root(add(x, n(7)), 2), n(5)), "x", "x = 18"),
        ("simplify", wire_root({"type": "pow", "base": x, "exponent": n(4)}, 4), "", "Abs(x)"),
    ]
    for operation, expression, symbol, expected in cases:
        result = compute(module, operation, expression, symbol)
        assert result["ok"] is True
        assert result["representations"]["plain"] == expected


def test_wire_root_keeps_verified_multi_radical_solve_path() -> None:
    module = load_sidecar()
    x = sym("x")
    equation = eq(
        add(
            wire_root(add(x, n(1)), 2),
            wire_root(add(x, neg(n(2))), 2),
        ),
        n(3),
    )
    result = compute(module, "solve", equation, "x")
    assert result["ok"] is True
    assert result["representations"]["plain"] == "x = 3"


def test_real_jsonl_process_handles_wire_roots_repeatedly() -> None:
    process = subprocess.Popen(
        [sys.executable, str(SIDECAR), "--serve", "--protocol-version", "1"],
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        encoding="utf-8",
    )
    assert process.stdin is not None and process.stdout is not None
    ready = json.loads(process.stdout.readline())
    assert ready["type"] == "ready"
    x = sym("x")
    requests = [
        ("evaluate", wire_root(n(196), 2), "", "14"),
        ("evaluate", wire_root(neg(n(216)), 3), "", "-6"),
        ("solve", eq(wire_root(add(x, n(7)), 2), n(5)), "x", "x = 18"),
        ("solve", eq(add(wire_root(add(x, n(1)), 2), wire_root(add(x, neg(n(2))), 2)), n(3)), "x", "x = 3"),
    ]
    try:
        for index, (operation, expression, symbol, expected) in enumerate(requests):
            payload = {
                "type": "request",
                "protocol_version": 1,
                "request_id": f"jsonl-{index}",
                "operation": operation,
                "math": {"schema": "notlight.math", "version": 1, "domain": "real", "expressions": [expression]},
                "symbol": symbol,
            }
            process.stdin.write(json.dumps(payload, ensure_ascii=False) + "\n")
            process.stdin.flush()
            result = json.loads(process.stdout.readline())
            assert result["ok"] is True, result
            assert result["representations"]["plain"] == expected
    finally:
        process.terminate()
        process.wait(timeout=5)


def test_internal_math_contract_migrates_legacy_roots_and_protocol_uses_baseline_v1_root_vocabulary() -> None:
    contract = (ROOT / "scripts/math/math_contract_v1.gd").read_text(encoding="utf-8")
    request = (ROOT / "scripts/math/math_computation_request.gd").read_text(encoding="utf-8")
    provider = (ROOT / "scripts/math/sympy_math_computation_provider.gd").read_text(encoding="utf-8")
    assert 'legacy_name == "sqrt"' in contract
    assert 'legacy_name == "root"' in contract
    assert "static func to_protocol_document" in contract
    assert "_encode_protocol_node" in contract
    assert '"name": "sqrt"' in contract
    assert 'function_call("sign"' not in contract
    assert 'function_call("abs"' not in contract
    assert 'var even_power: Dictionary = power(' in contract
    assert 'return divide(encoded_radicand, magnitude_factor)' in contract
    assert "MathContractV1.to_protocol_document(document)" in request
    assert '"protocol_version": PythonComputeTools.PROTOCOL_VERSION' in request
    assert "MathComputeWireV1.encode_request(request)" in provider

def test_board_and_editor_submit_one_resolved_semantic_record() -> None:
    board = (ROOT / "scripts/ui/board_screen.gd").read_text(encoding="utf-8")
    assert "FormulaMathSemantics.record_with_resolved_semantics(record)" in board
    assert "FormulaMathSemantics.record_with_resolved_semantics(\n\t\tsession.runtime.model.formulas.get_record(entity_id)" in board
    editor_section = board.split("func _on_formula_editor_compute_requested", 1)[1].split("func _on_formula_editor_compute_cancel_requested", 1)[0]
    assert "FormulaRenderService.normalize_record(record)" not in editor_section


def test_system_render_plan_accepts_common_bare_right_typo_and_uses_native_mitex_brace() -> None:
    normalizer = (ROOT / "scripts/formula/school_math_latex_render_normalizer.gd").read_text(encoding="utf-8")
    renderer = (ROOT / "scripts/media/formula_render_service.gd").read_text(encoding="utf-8")
    assert "_RIGHT_BARE_DELIMITER" in normalizer
    assert "tail.is_empty() or tail == _RIGHT_INVISIBLE_DELIMITER or tail == _RIGHT_BARE_DELIMITER" in normalizer
    assert 'begin{cases}%s' in normalizer and 'end{cases}' in normalizer
    assert "SchoolMathSystemSvgDecorator" not in renderer
    assert not (ROOT / "scripts/formula/school_math_system_svg_decorator.gd").exists()
    assert "v9-native-system-brace" in renderer
    runtime_checker = (ROOT / "tools/check_formula_runtime_windows.ps1").read_text(encoding="utf-8")
    assert 'Name = "native-system-cases"' in runtime_checker
    assert r"\begin{cases}x+y & =3 \\ x-y & =1\end{cases}" in runtime_checker

def test_system_normalizer_does_not_claim_piecewise_cases() -> None:
    normalizer = (ROOT / "scripts/formula/school_math_latex_render_normalizer.gd").read_text(encoding="utf-8")
    assert "piecewise functions" in normalizer
    assert "not _begins_with_relation(right)" in normalizer
