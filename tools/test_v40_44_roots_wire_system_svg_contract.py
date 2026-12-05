from __future__ import annotations

import importlib.util
from pathlib import Path
from typing import Any

import pytest

ROOT = Path(__file__).resolve().parents[1]
SIDECAR = ROOT / "tools/python_compute/sidecar/notlight_math_compute_sidecar.py"


def load_sidecar() -> Any:
    spec = importlib.util.spec_from_file_location("notlight_math_compute_v44", SIDECAR)
    assert spec is not None and spec.loader is not None
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def n(v: int | str) -> dict[str, Any]:
    return {"type": "number", "value": str(v)}


def sym(name: str) -> dict[str, Any]:
    return {"type": "symbol", "name": name}


def neg(a: dict[str, Any]) -> dict[str, Any]:
    return {"type": "neg", "arg": a}


def add(*xs: dict[str, Any]) -> dict[str, Any]:
    return {"type": "add", "args": list(xs)}


def root(a: dict[str, Any], degree: int | float) -> dict[str, Any]:
    return {"type": "root", "radicand": a, "degree": degree}


def eq(a: dict[str, Any], b: dict[str, Any]) -> dict[str, Any]:
    return {"type": "relation", "op": "eq", "left": a, "right": b}


def request(m: Any, operation: str, expression: dict[str, Any], symbol: str = "") -> dict[str, Any]:
    return m._compute({
        "type": "request", "protocol_version": 1, "request_id": f"v44-{operation}",
        "operation": operation,
        # Simulate a JSON peer that represents integral numeric fields as floats.
        "math": {"schema": "notlight.math", "version": 1.0, "domain": "real", "expressions": [expression]},
        "symbol": symbol,
    })


def test_root_wire_accepts_integral_json_numbers_but_rejects_fractional_degree() -> None:
    m = load_sidecar()
    ok = request(m, "evaluate", root(n(196), 2.0))
    assert ok["representations"]["plain"] == "14"
    with pytest.raises(m.ProtocolError) as caught:
        request(m, "evaluate", root(n(16), 2.5))
    assert caught.value.code == "invalid_math_contract"


def test_user_reported_closed_roots_are_exact() -> None:
    m = load_sidecar()
    cases = [
        (root(n(196), 2.0), "14"),
        (root(neg(n(216)), 3.0), "-6"),
        (root(n(81), 4.0), "3"),
    ]
    for expression, expected in cases:
        result = request(m, "evaluate", expression)
        assert result["ok"] is True
        assert result["representations"]["plain"] == expected


def test_user_reported_root_equations_and_power_identity() -> None:
    m = load_sidecar()
    x = sym("x")
    solved = request(m, "solve", eq(root(add(x, n(7)), 2.0), n(5)), "x")
    assert solved["representations"]["plain"] == "x = 18"
    fourth = request(m, "solve", eq(root(x, 4.0), n(2)), "x")
    assert fourth["representations"]["plain"] == "x = 16"
    simplified = request(m, "simplify", root({"type": "pow", "base": x, "exponent": n(4)}, 4.0))
    assert simplified["representations"]["plain"] == "Abs(x)"


def test_multiple_radicals_use_verified_fallback_without_extraneous_roots() -> None:
    m = load_sidecar()
    x = sym("x")
    expression = eq(
        add(root(add(x, n(1)), 2), root(add(x, neg(n(2))), 2)),
        n(3),
    )
    result = request(m, "solve", expression, "x")
    assert result["representations"]["plain"] == "x = 3"


def test_even_root_negative_rhs_is_empty_after_verification() -> None:
    m = load_sidecar()
    x = sym("x")
    result = request(m, "solve", eq(root(x, 4.0), neg(n(2))), "x")
    assert result["result_kind"] == "empty_set"
    assert result["representations"]["plain"] == "∅"


def test_gdscript_contract_canonicalizes_integral_wire_root_degree() -> None:
    contract = (ROOT / "scripts/math/math_contract_v1.gd").read_text(encoding="utf-8")
    assert "_normalize_wire_node" in contract
    assert "typeof(raw_degree) == TYPE_FLOAT" in contract
    assert "is_equal_approx(degree_float, rounded)" in contract
    assert 'result["degree"] = int(rounded)' in contract


def test_system_renderer_delegates_standard_brace_to_native_mitex_cases() -> None:
    normalizer = (ROOT / "scripts/formula/school_math_latex_render_normalizer.gd").read_text(encoding="utf-8")
    renderer = (ROOT / "scripts/media/formula_render_service.gd").read_text(encoding="utf-8")
    assert 'begin{cases}%s' in normalizer and 'end{cases}' in normalizer
    assert "system_rows" in normalizer
    assert "SchoolMathSystemSvgDecorator" not in renderer
    assert not (ROOT / "scripts/formula/school_math_system_svg_decorator.gd").exists()
    assert "v9-native-system-brace" in renderer

def test_cases_and_outer_aligned_systems_share_one_render_plan() -> None:
    normalizer = (ROOT / "scripts/formula/school_math_latex_render_normalizer.gd").read_text(encoding="utf-8")
    assert '["aligned", "aligned*", "array", "cases"]' in normalizer
    assert 'environment != "cases" and not has_outer_brace' in normalizer
    assert "row_count < 2" in normalizer
    assert "_begins_with_relation" in normalizer
    assert "piecewise functions" in normalizer
