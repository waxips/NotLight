from __future__ import annotations

import importlib.util
from pathlib import Path
from typing import Any

import pytest

ROOT = Path(__file__).resolve().parents[1]


def read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def load_sidecar() -> Any:
    path = ROOT / "tools/python_compute/sidecar/notlight_math_compute_sidecar.py"
    spec = importlib.util.spec_from_file_location("notlight_compute_v40_42", path)
    assert spec is not None and spec.loader is not None
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def n(value: int | str) -> dict[str, Any]:
    return {"type": "number", "value": str(value)}


def sym(name: str) -> dict[str, Any]:
    return {"type": "symbol", "name": name}


def neg(arg: dict[str, Any]) -> dict[str, Any]:
    return {"type": "neg", "arg": arg}


def add(*args: dict[str, Any]) -> dict[str, Any]:
    return {"type": "add", "args": list(args)}


def mul(*args: dict[str, Any]) -> dict[str, Any]:
    return {"type": "mul", "args": list(args)}


def pow_(base: dict[str, Any], exponent: dict[str, Any]) -> dict[str, Any]:
    return {"type": "pow", "base": base, "exponent": exponent}


def root_(radicand: dict[str, Any], degree: int) -> dict[str, Any]:
    return {"type": "root", "radicand": radicand, "degree": degree}


def fn(name: str, *args: dict[str, Any]) -> dict[str, Any]:
    return {"type": "function", "name": name, "args": list(args)}


def relation(op: str, left: dict[str, Any], right: dict[str, Any]) -> dict[str, Any]:
    return {"type": "relation", "op": op, "left": left, "right": right}


def request(module: Any, operation: str, expressions: list[dict[str, Any]], request_id: str) -> dict[str, Any]:
    return module._compute(
        {
            "type": "request",
            "protocol_version": 1,
            "request_id": request_id,
            "operation": operation,
            "math": module._math_document(expressions),
        }
    )


def test_math_contract_has_first_class_bounded_real_root_node() -> None:
    contract = read("scripts/math/math_contract_v1.gd")
    parser = read("scripts/interaction/plain_math_parser.gd")
    sidecar = read("tools/python_compute/sidecar/notlight_math_compute_sidecar.py")
    assert 'const NODE_ROOT: String = "root"' in contract
    assert "static func root(radicand: Dictionary, degree: int = 2)" in contract
    assert 'typeof(raw_degree) != TYPE_INT' in contract
    assert 'const MIN_ROOT_DEGREE: int = 2' in contract
    assert 'const MAX_ROOT_DEGREE: int = 64' in contract
    assert 'degree >= MIN_ROOT_DEGREE and degree <= MAX_ROOT_DEGREE' in contract
    assert 'MathContractV1.root(radicand.math_node, degree)' in parser
    assert 'if kind == "root":' in sidecar
    assert 'if degree == 2:' in sidecar
    assert 'return sp.sqrt(radicand)' in sidecar
    assert 'return sp.Pow(radicand, sp.Rational(1, degree))' in sidecar
    assert 'return sp.real_root(radicand, degree)' in sidecar


def test_plain_root_input_handles_unicode_cube_fourth_and_superscript_prefixes() -> None:
    parser = read("scripts/interaction/plain_math_parser.gd")
    assert 'if ch in ["√", "∛", "∜"]' in parser
    assert '.replace("³√", "∛")' in parser
    assert '.replace("⁴√", "∜")' in parser
    assert '.replace("²√", "√")' in parser


def test_root_degree_contract_rejects_zero_one_fractional_and_unbounded_degrees() -> None:
    m = load_sidecar()
    x = sym("x")
    invalid = [
        root_(x, 0),
        root_(x, 1),
        root_(x, 65),
        {"type": "root", "radicand": x, "degree": 3.5},
        {"type": "function", "name": "root", "args": [x, {"type": "number", "value": "2.5"}]},
    ]
    for index, expression in enumerate(invalid):
        with pytest.raises(m.ProtocolError) as caught:
            m._math_document([expression])
        assert caught.value.code == "invalid_math_contract", index


def test_arbitrary_integer_degree_roots_solve_over_reals() -> None:
    m = load_sidecar()
    x = sym("x")
    cases = [
        (relation("eq", root_(x, 3), neg(n(2))), "x = -8"),
        (relation("eq", root_(add(mul(n(2), x), neg(n(1))), 3), n(3)), "x = 14"),
        (relation("eq", root_(x, 4), n(2)), "x = 16"),
        (relation("eq", root_(pow_(x, n(2)), 4), n(2)), {"x = -4", "x = 4"}),
        (relation("eq", root_(add(x, n(1)), 5), n(2)), "x = 31"),
        (relation("eq", root_(add(x, n(7)), 7), n(2)), "x = 121"),
    ]
    for index, (equation, expected) in enumerate(cases):
        result = request(m, "solve", [equation], f"root-solve-{index}")
        assert result["ok"] is True
        lines = result["representations"]["plain"].splitlines()
        if isinstance(expected, set):
            assert set(lines) == expected
        else:
            assert lines == [expected]



def test_matching_power_root_identities_are_school_canonical_over_reals() -> None:
    m = load_sidecar()
    x = sym("x")
    odd = request(m, "simplify", [root_(pow_(x, n(3)), 3)], "root-odd-identity")
    assert odd["representations"]["plain"] == "x"
    assert odd["math"]["expressions"][0] == x

    even = request(m, "simplify", [root_(pow_(x, n(2)), 2)], "root-even-identity")
    assert even["math"]["expressions"][0] == fn("abs", x)
    assert even["representations"]["latex"] == r"\left|{x}\right|"

    solved = request(m, "solve", [relation("eq", root_(pow_(x, n(2)), 2), n(3))], "root-even-identity-solve")
    assert set(solved["representations"]["plain"].splitlines()) == {"x = -3", "x = 3"}

def test_even_root_negative_rhs_and_negative_closed_value_respect_real_domain() -> None:
    m = load_sidecar()
    x = sym("x")
    no_solution = request(m, "solve", [relation("eq", root_(add(x, n(1)), 2), neg(n(3)))], "even-root-empty")
    assert no_solution["ok"] is True
    assert no_solution["result_kind"] == "empty_set"

    with pytest.raises(m.ProtocolError) as caught:
        request(m, "evaluate", [root_(neg(n(16)), 4)], "even-root-domain")
    assert caught.value.code == "outside_real_domain"

    evaluated = request(m, "evaluate", [root_(neg(n(125)), 3)], "odd-root-evaluate")
    assert evaluated["representations"]["plain"] == "-5"


def test_root_transformations_preserve_contract_and_human_root_presentation() -> None:
    m = load_sidecar()
    x = sym("x")
    for operation in ("simplify", "factor", "expand"):
        result = request(m, operation, [root_(x, 3)], f"root-transform-{operation}")
        assert result["ok"] is True
        assert result["math"]["expressions"][0] == root_(x, 3)
        assert result["representations"]["latex"] == r"\sqrt[3]{x}"
        assert "Piecewise" not in result["representations"]["plain"]
        assert "sign" not in result["representations"]["latex"]


def test_odd_root_inequalities_use_monotonic_real_root_semantics() -> None:
    m = load_sidecar()
    x = sym("x")
    less = request(m, "solve", [relation("lt", root_(x, 3), n(2))], "root-ineq-less")
    assert less["representations"]["plain"] == "x < 8"
    greater = request(m, "solve", [relation("ge", root_(add(x, n(1)), 5), neg(n(2)))], "root-ineq-greater")
    assert "x" in greater["representations"]["plain"]
    assert "-33" in greater["representations"]["plain"]


def test_quadratic_inequality_is_presented_as_school_chain_not_boolean_and() -> None:
    m = load_sidecar()
    x = sym("x")
    expression = relation("le", add(pow_(x, n(2)), mul(neg(n(5)), x), n(6)), n(0))
    result = request(m, "solve", [expression], "school-chain")
    assert result["representations"]["plain"] == "2 <= x <= 3"
    assert result["representations"]["latex"] == r"2 \leq x \leq 3"


def test_periodic_trigonometric_representation_is_school_style_lines() -> None:
    m = load_sidecar()
    x = sym("x")
    result = request(
        m,
        "solve",
        [relation("eq", fn("sin", x), {"type": "div", "numerator": n(1), "denominator": n(2)})],
        "school-trig",
    )
    assert result["result_kind"] == "periodic_families"
    assert "x =" in result["representations"]["plain"]
    assert "n ∈ ℤ" in result["representations"]["plain"]
    assert "ImageSet" not in result["representations"]["plain"]
    assert r"\mathbb{Z}" in result["representations"]["latex"]


def test_system_render_normalizer_is_narrow_cache_invalidating_presentation_layer() -> None:
    normalizer = read("scripts/formula/school_math_latex_render_normalizer.gd")
    renderer = read("scripts/media/formula_render_service.gd")
    assert 'class_name SchoolMathLatexRenderNormalizer' in normalizer
    assert 'render_plan(source: String)' in normalizer
    assert 'system_rows' in normalizer
    assert 'SchoolMathSystemSvgDecorator' not in renderer
    assert '_normalize_system_rows' in normalizer
    assert 'begin{cases}%s' in normalizer and 'end{cases}' in normalizer
    assert 'SchoolMathLatexRenderNormalizer.render_plan' in renderer
    assert 'WRAPPER_VERSION: String = "notlight-formula-mitex-wrapper-v9-native-system-brace"' in renderer


def test_runtime_self_test_covers_both_square_and_odd_real_roots() -> None:
    sidecar = read("tools/python_compute/sidecar/notlight_math_compute_sidecar.py")
    assert 'request_id": "self-test-root"' in sidecar
    assert 'request_id": "self-test-even-root"' in sidecar
    assert 'root_solve_smoke_failed' in sidecar
    assert 'sqrt_solve_smoke_failed' in sidecar
