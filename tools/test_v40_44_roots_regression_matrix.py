from __future__ import annotations

import importlib.util
from pathlib import Path
from typing import Any

import pytest

ROOT = Path(__file__).resolve().parents[1]
SIDECAR = ROOT / "tools/python_compute/sidecar/notlight_math_compute_sidecar.py"


def load_sidecar() -> Any:
    spec = importlib.util.spec_from_file_location("notlight_math_compute_v44_matrix", SIDECAR)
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


def mul(*values: dict[str, Any]) -> dict[str, Any]:
    return {"type": "mul", "args": list(values)}


def power(base: dict[str, Any], exponent: dict[str, Any]) -> dict[str, Any]:
    return {"type": "pow", "base": base, "exponent": exponent}


def root(value: dict[str, Any], degree: int | float = 2) -> dict[str, Any]:
    return {"type": "root", "radicand": value, "degree": degree}


def relation(op: str, left: dict[str, Any], right: dict[str, Any]) -> dict[str, Any]:
    return {"type": "relation", "op": op, "left": left, "right": right}


def compute(module: Any, operation: str, expressions: list[dict[str, Any]], symbol: str = "") -> dict[str, Any]:
    return module._compute({
        "type": "request",
        "protocol_version": 1,
        "request_id": f"v44-matrix-{operation}",
        "operation": operation,
        "math": {
            "schema": "notlight.math",
            # Deliberately float: this mirrors a JSON peer that does not preserve
            # integer storage classes while preserving exact numeric value.
            "version": 1.0,
            "domain": "real",
            "expressions": expressions,
        },
        "symbol": symbol,
    })


@pytest.mark.parametrize(
    ("expression", "expected"),
    [
        (root(n(196), 2.0), "14"),
        (root(neg(n(216)), 3.0), "-6"),
        (root(n(81), 4.0), "3"),
        (root(n(32), 5.0), "2"),
        (root(neg(n(32)), 5.0), "-2"),
    ],
)
def test_closed_real_roots_are_exact(expression: dict[str, Any], expected: str) -> None:
    module = load_sidecar()
    result = compute(module, "evaluate", [expression])
    assert result["ok"] is True
    assert result["representations"]["plain"] == expected


def test_school_root_power_identities_use_real_semantics() -> None:
    module = load_sidecar()
    x = sym("x")
    square = compute(module, "simplify", [root(power(x, n(2)), 2.0)])
    cube = compute(module, "simplify", [root(power(x, n(3)), 3.0)])
    fourth = compute(module, "simplify", [root(power(x, n(4)), 4.0)])
    assert square["representations"]["plain"] == "Abs(x)"
    assert cube["representations"]["plain"] == "x"
    assert fourth["representations"]["plain"] == "Abs(x)"
    fourth_multiple = compute(module, "simplify", [root(power(x, n(8)), 4.0)])
    odd_multiple = compute(module, "simplify", [root(power(x, n(6)), 3.0)])
    assert fourth_multiple["representations"]["plain"] == "x**2"
    assert odd_multiple["representations"]["plain"] == "x**2"


@pytest.mark.parametrize(
    ("equation", "expected"),
    [
        (relation("eq", root(add(sym("x"), n(7)), 2.0), n(5)), "x = 18"),
        (relation("eq", root(sym("x"), 4.0), n(2)), "x = 16"),
        (relation("eq", root(add(sym("x"), n(1)), 3.0), neg(n(2))), "x = -9"),
        (relation("eq", root(add(mul(n(2), sym("x")), n(3)), 2.0), sym("x")), "x = 3"),
        (relation("eq", add(root(add(sym("x"), n(4))), neg(root(sym("x")))), n(2)), "x = 0"),
    ],
)
def test_radical_equations_generate_then_verify_candidates(equation: dict[str, Any], expected: str) -> None:
    module = load_sidecar()
    result = compute(module, "solve", [equation], "x")
    assert result["ok"] is True
    assert result["representations"]["plain"] == expected


def test_square_root_polynomial_zero_keeps_all_valid_roots() -> None:
    module = load_sidecar()
    x = sym("x")
    polynomial = add(power(x, n(2)), mul(neg(n(5)), x), n(6))
    result = compute(module, "solve", [relation("eq", root(polynomial), n(0))], "x")
    assert result["representations"]["plain"].splitlines() == ["x = 2", "x = 3"]


def test_even_root_negative_rhs_returns_empty_set_not_extraneous_solution() -> None:
    module = load_sidecar()
    result = compute(module, "solve", [relation("eq", root(sym("x"), 4.0), neg(n(2)))], "x")
    assert result["result_kind"] == "empty_set"
    assert result["representations"]["plain"] == "∅"


@pytest.mark.parametrize(
    ("condition", "expected"),
    [
        (relation("le", root(sym("x"), 2.0), n(3)), "0 <= x <= 9"),
        (relation("lt", root(sym("x"), 3.0), n(2)), "x < 8"),
        (relation("le", root(sym("x"), 4.0), n(2)), "0 <= x <= 16"),
    ],
)
def test_root_inequalities_keep_school_real_domain(condition: dict[str, Any], expected: str) -> None:
    module = load_sidecar()
    result = compute(module, "solve", [condition], "x")
    assert result["representations"]["plain"] == expected


def test_system_with_square_root_rejects_extraneous_branch() -> None:
    module = load_sidecar()
    x = sym("x")
    y = sym("y")
    equations = [
        relation("eq", root(x), y),
        relation("eq", add(x, y), n(6)),
    ]
    result = compute(module, "solve", equations)
    assert result["ok"] is True
    assert "x = 4" in result["representations"]["plain"]
    assert "y = 2" in result["representations"]["plain"]
    assert "-3" not in result["representations"]["plain"]


def test_root_simplification_extracts_perfect_factors() -> None:
    module = load_sidecar()
    x = sym("x")
    square = compute(module, "simplify", [root(n(50), 2.0)])
    cube = compute(module, "simplify", [root(n(54), 3.0)])
    fourth = compute(module, "simplify", [root(mul(n(16), power(x, n(4))), 4.0)])
    assert square["representations"]["latex"] == r"5 \sqrt{2}"
    assert cube["representations"]["latex"] == r"3 \sqrt[3]{2}"
    assert fourth["representations"]["latex"] == r"2 \left|{x}\right|"
