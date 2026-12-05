from __future__ import annotations

import importlib.util
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SIDECAR = ROOT / "tools/python_compute/sidecar/notlight_math_compute_sidecar.py"


def load_sidecar():
    spec = importlib.util.spec_from_file_location("notlight_math_compute_v43", SIDECAR)
    assert spec is not None and spec.loader is not None
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def n(value: int | str) -> dict:
    return {"type": "number", "value": str(value)}


def sym(name: str) -> dict:
    return {"type": "symbol", "name": name}


def root(radicand: dict, degree: int) -> dict:
    return {"type": "root", "radicand": radicand, "degree": degree}


def pow_(base: dict, exponent: int) -> dict:
    return {"type": "pow", "base": base, "exponent": n(exponent)}


def eq(left: dict, right: dict) -> dict:
    return {"type": "relation", "op": "eq", "left": left, "right": right}


def request(module, operation: str, expression: dict, request_id: str = "v43") -> dict:
    return {
        "type": "request",
        "protocol_version": 1,
        "request_id": request_id,
        "operation": operation,
        "math": module._math_document([expression]),
        "symbol": "x" if operation == "solve" else "",
    }


def test_direct_even_and_odd_roots_are_solved_and_verified() -> None:
    m = load_sidecar()
    x = sym("x")
    cases = [
        (eq(root(x, 3), {"type": "neg", "arg": n(2)}), "x = -8"),
        (eq(root(x, 4), n(2)), "x = 16"),
        (eq(root({"type": "add", "args": [x, n(1)]}, 5), n(2)), "x = 31"),
        # Algebraicization alone would invent x=16 here; exact verification must reject it.
        (eq(root(x, 4), {"type": "neg", "arg": n(2)}), "∅"),
    ]
    for index, (expression, expected) in enumerate(cases):
        result = m._compute(request(m, "solve", expression, f"root-{index}"))
        assert result["ok"] is True
        assert result["representations"]["plain"] == expected


def test_root_power_simplification_is_owned_by_math_contract_boundary() -> None:
    m = load_sidecar()
    x = sym("x")
    odd = m._compute(request(m, "simplify", root(pow_(x, 3), 3), "odd-power"))
    even = m._compute(request(m, "simplify", root(pow_(x, 4), 4), "even-power"))
    assert odd["representations"]["plain"] == "x"
    assert even["representations"]["plain"] == "Abs(x)"
    assert even["math"]["expressions"][0] == {"type": "function", "name": "abs", "args": [x]}


def test_system_results_use_native_mitex_cases_presentation() -> None:
    m = load_sidecar()
    x, y = sym("x"), sym("y")
    document = m._math_document([
        eq({"type": "add", "args": [x, y]}, n(3)),
        eq({"type": "add", "args": [x, {"type": "neg", "arg": y}]}, n(1)),
    ])
    result = m._compute({
        "type": "request", "protocol_version": 1, "request_id": "system",
        "operation": "solve", "math": document, "symbol": "",
    })
    latex = result["representations"]["latex"]
    assert latex.startswith(r"\begin{cases}")
    assert r"x & = 2" in latex and r"y & = 1" in latex
    assert latex.endswith(r"\end{cases}")


def test_gdscript_render_normalizer_targets_real_rows_and_native_mitex_cases() -> None:
    normalizer = (ROOT / "scripts/formula/school_math_latex_render_normalizer.gd").read_text(encoding="utf-8")
    renderer = (ROOT / "scripts/media/formula_render_service.gd").read_text(encoding="utf-8")
    assert 'render_plan(source: String)' in normalizer
    assert 'system_rows' in normalizer
    assert 'SchoolMathSystemSvgDecorator' not in renderer
    assert '_normalize_system_rows' in normalizer
    assert '_insert_relation_alignment' in normalizer
    assert 'begin{cases}%s' in normalizer and 'end{cases}' in normalizer
    assert 'notlight-formula-mitex-wrapper-v9-native-system-brace' in renderer


def test_even_root_candidate_verification_removes_extraneous_school_solutions() -> None:
    m = load_sidecar()
    x = sym("x")
    expression = eq(root({"type": "add", "args": [x, n(1)]}, 2), {"type": "add", "args": [x, {"type": "neg", "arg": n(1)}]})
    result = m._compute(request(m, "solve", expression, "extraneous"))
    assert result["ok"] is True
    assert result["representations"]["plain"] == "x = 3"


def test_root_bearing_system_is_algebraicized_then_verified_against_original_roots() -> None:
    m = load_sidecar()
    x, y = sym("x"), sym("y")
    document = m._math_document([
        eq(root(x, 2), y),
        eq({"type": "add", "args": [x, y]}, n(6)),
    ])
    result = m._compute({
        "type": "request", "protocol_version": 1, "request_id": "root-system",
        "operation": "solve", "math": document, "symbol": "",
    })
    assert result["ok"] is True
    assert result["result_kind"] == "finite_system_solutions"
    assert result["solutions"]["branches"] == [{
        "assignments": [
            {"symbol": "x", "value": n(4)},
            {"symbol": "y", "value": n(2)},
        ]
    }]
