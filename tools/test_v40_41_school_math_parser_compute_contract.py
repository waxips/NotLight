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
    spec = importlib.util.spec_from_file_location("notlight_compute_v40_41", path)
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


def div(a: dict[str, Any], b: dict[str, Any]) -> dict[str, Any]:
    return {"type": "div", "numerator": a, "denominator": b}


def pow_(a: dict[str, Any], b: dict[str, Any]) -> dict[str, Any]:
    return {"type": "pow", "base": a, "exponent": b}


def fn(name: str, *args: dict[str, Any]) -> dict[str, Any]:
    return {"type": "function", "name": name, "args": list(args)}


def call(name: str, *args: dict[str, Any]) -> dict[str, Any]:
    return {"type": "call", "name": name, "args": list(args)}


def relation(op: str, left: dict[str, Any], right: dict[str, Any]) -> dict[str, Any]:
    return {"type": "relation", "op": op, "left": left, "right": right}


def request(module: Any, operation: str, expressions: list[dict[str, Any]], request_id: str = "v40-41") -> dict[str, Any]:
    return module._compute(
        {
            "type": "request",
            "protocol_version": 1,
            "request_id": request_id,
            "operation": operation,
            "math": module._math_document(expressions),
        }
    )


def test_math_contract_v1_has_named_call_and_expanded_school_function_vocabulary() -> None:
    contract = read("scripts/math/math_contract_v1.gd")
    parser = read("scripts/interaction/plain_math_parser.gd")
    sidecar = read("tools/python_compute/sidecar/notlight_math_compute_sidecar.py")
    assert 'const NODE_CALL: String = "call"' in contract
    assert "static func named_call" in contract
    assert '"sec", "csc"' in contract
    assert '"log", "lg", "ln"' in contract
    assert 'const NAMED_CALL_NAMES: PackedStringArray = ["f", "g", "h"]' in parser
    assert 'if isinstance(value, AppliedUndef)' in sidecar
    assert 'if kind == "call":' in sidecar
    operation = read("scripts/math/math_computation_operation.gd")
    assert "MathContractV1.contains_node_type(document, MathContractV1.NODE_CALL)" in operation


def test_plain_school_parser_has_root_fix_textbook_notation_unicode_abs_percent_and_logic() -> None:
    parser = read("scripts/interaction/plain_math_parser.gd")
    token = read("scripts/interaction/plain_math_token.gd")
    assert '"sqrt", "sin"' in parser  # regression: sqrt used to be rejected by tokenizer
    assert "_parse_unparenthesized_function_argument" in parser
    assert "_normalize_superscripts" in parser
    assert "_normalize_absolute_bars" in parser
    assert '.replace("%", "/100")' in parser
    assert '.replace("α", "alpha")' in parser
    assert '"∧": result.append' in parser
    assert '"∨": result.append' in parser
    assert "AND," in token and "OR," in token
    assert 'FUNCTION_ALIASES: Dictionary = {"tg": "tan", "ctg": "cot"' in parser


def test_school_latex_compiler_expands_bounded_school_notation_and_fails_closed_for_structural_math() -> None:
    parser = read("scripts/interaction/school_math_latex_parser.gd")
    for marker in (
        '"frac", "dfrac", "tfrac", "cfrac"',
        "_read_math_argument",
        '"cdot", "times", "cdotp", "ast"',
        '"land", "wedge"',
        '"lor", "vee"',
        '"mathrm", "mathbf", "mathit", "mathsf", "mathtt", "boldsymbol", "underline", "boxed", "operatorname"',
        "_convert_repeating_decimal_suffix",
        "_convert_combinatorics_notation",
        'if notation not in ["C", "A"]',
        "_has_unsupported_structure",
        'for environment: String in ["matrix", "smallmatrix", "pmatrix", "bmatrix", "Bmatrix", "vmatrix", "Vmatrix"]',
        'source.contains("\\\\begin{array}") and not source.contains("\\\\left\\\\{")',
        'source.find("\\\\begin{cases}")',
    ):
        assert marker in parser
    assert "Raw user" not in parser
    assert "sympify(" not in parser
    assert "parse_expr(" not in parser


def test_sidecar_solves_root_log_quadratic_and_absolute_value_in_real_domain() -> None:
    m = load_sidecar()
    x = sym("x")
    cases = [
        (relation("eq", fn("sqrt", add(x, n(1))), n(3)), {"x = 8"}),
        (relation("eq", fn("root", x, n(3)), neg(n(2))), {"x = -8"}),
        (relation("eq", fn("log", x, n(2)), n(3)), {"x = 8"}),
        (
            relation("eq", add(pow_(x, n(2)), mul(n(3), x), neg(n(10))), n(0)),
            {"x = -5", "x = 2"},
        ),
        (relation("eq", fn("abs", add(mul(n(2), x), neg(n(3)))), n(5)), {"x = -1", "x = 4"}),
    ]
    for index, (equation, expected) in enumerate(cases):
        result = request(m, "solve", [equation], f"solve-family-{index}")
        assert result["ok"] is True
        assert set(result["representations"]["plain"].splitlines()) == expected


def test_sidecar_handles_school_inequality_system_periodic_trig_and_exact_evaluation() -> None:
    m = load_sidecar()
    x = sym("x")
    inequality = relation("le", add(pow_(x, n(2)), mul(neg(n(5)), x), n(6)), n(0))
    result = request(m, "solve", [inequality], "ineq")
    assert result["ok"] is True
    assert result["result_kind"] == "condition"
    assert "2 <= x" in result["representations"]["plain"]
    assert "x <= 3" in result["representations"]["plain"]

    trig = relation("eq", fn("sin", x), div(n(1), n(2)))
    trig_result = request(m, "solve", [trig], "trig")
    assert trig_result["ok"] is True
    assert trig_result["result_kind"] == "periodic_families"
    assert len(trig_result["solutions"]["families"]) == 2
    assert all(item["parameter_domain"] == "integers" for item in trig_result["solutions"]["families"])

    exact = fn("sec", div({"type": "constant", "name": "pi"}, n(3)))
    exact_result = request(m, "evaluate", [exact], "sec-eval")
    assert exact_result["representations"]["plain"] == "2"


def test_dependent_linear_system_is_a_structured_parametric_real_family() -> None:
    m = load_sidecar()
    x, y = sym("x"), sym("y")
    equations = [
        relation("eq", add(x, y), n(1)),
        relation("eq", add(mul(n(2), x), mul(n(2), y)), n(2)),
    ]
    result = request(m, "solve", equations, "dependent-system")
    assert result["ok"] is True
    assert result["result_kind"] == "parametric_system_family"
    assert result["solutions"]["parameters"] == [{"symbol": "y", "domain": "real"}]
    assert result["solutions"]["branches"][0]["assignments"][0]["symbol"] == "x"
    assert "x = 1 - y" in result["representations"]["plain"]
    assert "y ∈ ℝ" in result["representations"]["plain"]
    assert "y = y" not in result["representations"]["plain"]


def test_named_school_function_is_structured_for_algebra_but_not_fake_evaluation() -> None:
    m = load_sidecar()
    x = sym("x")
    result = request(m, "simplify", [add(call("f", x), call("f", x))], "named-call")
    assert result["ok"] is True
    assert result["math"]["expressions"][0]["type"] == "mul"
    assert result["math"]["expressions"][0]["args"][1]["type"] == "call"
    assert result["representations"]["plain"] == "2*f(x)"

    with pytest.raises(m.ProtocolError) as caught:
        request(m, "evaluate", [call("f", n(2))], "named-eval")
    assert caught.value.code == "evaluate_requires_known_expression"


def test_real_domain_errors_are_explicit_instead_of_leaking_complex_provider_values() -> None:
    m = load_sidecar()
    with pytest.raises(m.ProtocolError) as caught:
        request(m, "evaluate", [fn("sqrt", neg(n(1)))], "complex-sqrt")
    assert caught.value.code == "outside_real_domain"



def test_exact_school_arithmetic_combinatorics_and_factorial_stay_symbolic() -> None:
    m = load_sidecar()
    cases = [
        (fn("binomial", n(7), n(2)), "21"),
        (div(fn("factorial", n(5)), fn("factorial", n(3))), "20"),
        (div(n(1), n(3)), "1/3"),
        (fn("log", n(8), n(2)), "3"),
    ]
    for index, (expression, expected) in enumerate(cases):
        result = request(m, "evaluate", [expression], f"exact-school-{index}")
        assert result["ok"] is True
        assert result["representations"]["plain"] == expected


def test_godot_smoke_matrix_mentions_high_value_school_latex_regressions() -> None:
    smoke = read("tools/math_compute_input_smoke_test.gd")
    for source in (
        '\\sqrt{x+1}=3',
        '\\sqrt[3]{x}=-2',
        '\\frac12+\\frac14',
        'x^{2}-5x+6\\le0',
        '\\sin x=\\frac{1}{2}',
        '\\log_{2}x=3',
        '0,\\overline{3}',
        'C_{7}^{2}',
        'A_{5}^{2}',
        'f(x)+f(x)',
    ):
        assert source.replace('\\', '\\\\') in smoke or source in smoke
    assert "matrix/piecewise presentation-only" in smoke
