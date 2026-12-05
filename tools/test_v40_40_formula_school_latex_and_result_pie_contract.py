from __future__ import annotations

import importlib.util
import json
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[1]


def read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def load_sidecar() -> Any:
    path = ROOT / "tools/python_compute/sidecar/notlight_math_compute_sidecar.py"
    spec = importlib.util.spec_from_file_location("notlight_compute_v40_40", path)
    assert spec is not None and spec.loader is not None
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def number(value: int | str) -> dict[str, Any]:
    return {"type": "number", "value": str(value)}


def symbol(name: str) -> dict[str, Any]:
    return {"type": "symbol", "name": name}


def neg(arg: dict[str, Any]) -> dict[str, Any]:
    return {"type": "neg", "arg": arg}


def add(left: dict[str, Any], right: dict[str, Any]) -> dict[str, Any]:
    return {"type": "add", "args": [left, right]}


def mul(left: dict[str, Any], right: dict[str, Any]) -> dict[str, Any]:
    return {"type": "mul", "args": [left, right]}


def power(base: dict[str, Any], exponent: dict[str, Any]) -> dict[str, Any]:
    return {"type": "pow", "base": base, "exponent": exponent}


def equation(left: dict[str, Any], right: dict[str, Any]) -> dict[str, Any]:
    return {"type": "relation", "op": "eq", "left": left, "right": right}


def test_formula_source_semantics_has_explicit_plain_then_school_latex_then_presentation_fallback() -> None:
    interpreter = read("scripts/interaction/formula_text_input_interpreter.gd")
    plain_pos = interpreter.index("PlainMathParser.parse(source)")
    latex_pos = interpreter.index("SchoolMathLatexParser.parse(source)")
    fallback_pos = interpreter.index("LatexClipboardHeuristics.looks_like_formula(source)")
    assert plain_pos < latex_pos < fallback_pos
    assert "school_latex.has_semantic_math" not in interpreter  # recognized adapter result already carries validated math

    resolver = read("scripts/interaction/formula_math_semantics.gd")
    editor = read("scripts/ui/formula_editor_panel.gd")
    assert "FormulaTextInputInterpreter.interpret(normalized_source)" in resolver
    assert "FormulaTextInputInterpreter.interpret(editor_source)" in editor
    assert "SchoolMathLatexParser" not in read("scripts/core/formula_store.gd")


def test_school_latex_adapter_covers_the_user_reported_ingress_and_common_school_notation() -> None:
    parser = read("scripts/interaction/school_math_latex_parser.gd")
    for token in (
        '"frac", "dfrac", "tfrac"',
        '"sqrt"',
        '"left", "right"',
        '"cdot", "times"',
        '"le", "leq", "leqslant"',
        '"ge", "geq", "geqslant"',
        '"log"',
        '"binom", "binomial"',
        '"arcctg": "acot"',
        'text = text.replace("\\\\lvert", "|")',
        'text = text.replace("\\\\\\\\", "\\n")',
        '"*pi/180"',
    ):
        assert token in parser
    assert "PlainMathParser.parse(plain)" in parser
    assert '\t\t"text":' in parser
    assert "semantic prose/units" in parser
    assert "This is deliberately not a general TeX parser" in parser
    # Raw LaTeX is presentation data; semantics are converted before the provider.
    assert "import sympy" not in parser.lower()
    assert "sympify(" not in parser.lower()
    assert "parse_expr(" not in parser.lower()


def test_plain_math_contract_now_supports_postfix_factorial_indexed_symbols_and_inverse_cotangent() -> None:
    parser = read("scripts/interaction/plain_math_parser.gd")
    contract = read("scripts/math/math_contract_v1.gd")
    sidecar = read("tools/python_compute/sidecar/notlight_math_compute_sidecar.py")
    assert "PlainMathToken.Kind.BANG" in parser
    assert '"root"' in parser
    assert '"acot"' in parser
    assert 'replace("π", "pi")' in parser
    assert '"acot"' in contract
    assert '"acot": sp.acot' in sidecar


def test_result_panel_is_a_foreground_pie_surface_and_reuses_panel_actions() -> None:
    context = read("scripts/interaction/interaction_context.gd")
    board = read("scripts/ui/board_screen.gd")
    panel = read("scripts/ui/formula_computation_result_panel.gd")
    handler = read("scripts/interaction/handlers/formula_action_handler.gd")
    catalog = read("scripts/interaction/app_action_catalog.gd")
    contexts = json.loads(read("config/pie/contexts.json"))["contexts"]

    assert "FORMULA_COMPUTE_RESULT" in context
    compute_surface = next(item for item in contexts if item["surface"] == "formula_compute_result")
    by_slot = {item["slot"]: item["action"] for item in compute_surface["items"]}
    assert by_slot == {
        0: "formula.compute_result.place",
        1: "formula.compute_result.cancel",
        2: "formula.compute_result.copy",
        4: "formula.compute_result.close",
        6: "formula.compute_result.replace",
    }
    paste_pos = board.index("InteractionContext.Surface.FORMULA_PASTE_DECISION")
    result_pos = board.index("InteractionContext.Surface.FORMULA_COMPUTE_RESULT")
    reference_pos = board.index("InteractionContext.Surface.FORMULA_REFERENCE", result_pos)
    assert paste_pos < result_pos < reference_pos
    assert "_formula_compute_panel.can_place_result()" in board
    assert "_formula_compute_panel.can_replace_result()" in board
    assert "_formula_compute_panel.can_cancel_request()" in board
    assert "_bind_spatial_input_ownership_control(_formula_compute_panel)" in board
    assert "(_formula_compute_panel != null and _formula_compute_panel.visible)" in board
    for method in ("action_place", "action_replace", "action_copy", "action_cancel", "action_close"):
        assert f"func {method}() -> bool:" in panel
    for action in (
        "FORMULA_COMPUTE_RESULT_PLACE",
        "FORMULA_COMPUTE_RESULT_REPLACE",
        "FORMULA_COMPUTE_RESULT_COPY",
        "FORMULA_COMPUTE_RESULT_CANCEL",
        "FORMULA_COMPUTE_RESULT_CLOSE",
    ):
        assert f"AppActionId.{action}" in handler
    assert 'return &"formula_compute_result"' in catalog
    assert '"formula.compute.result_motor_hint"' in panel


def test_python_provider_solves_the_two_user_reported_equations_once_semantics_reach_it() -> None:
    sidecar = load_sidecar()
    x = symbol("x")
    quadratic = equation(
        add(add(power(x, number(2)), mul(number(3), x)), neg(number(10))),
        number(0),
    )
    arithmetic = equation(
        add(mul(neg(number(4)), x), mul(neg(number(4)), number(2))),
        neg(number(20)),
    )
    expected = ((quadratic, {"x = -5", "x = 2"}), (arithmetic, {"x = 3"}))
    for index, (ast, lines) in enumerate(expected):
        request = {
            "type": "request",
            "protocol_version": 1,
            "request_id": f"reported-{index}",
            "operation": "solve",
            "math": sidecar._math_document([ast]),
        }
        result = sidecar._compute(request)
        assert result["ok"] is True
        assert set(result["representations"]["plain"].splitlines()) == lines


def test_compute_protocol_still_accepts_only_math_contract_not_raw_latex() -> None:
    provider = read("scripts/math/sympy_math_computation_provider.gd")
    request = read("scripts/math/math_computation_request.gd")
    sidecar = read("tools/python_compute/sidecar/notlight_math_compute_sidecar.py")
    assert "MathContractV1.to_protocol_document(document)" in request
    assert '"math": protocol_document' in request
    assert "MathComputeWireV1.encode_request(request)" in provider
    assert "MathComputeWireV1.encode_request(request)" in provider
    assert '"latex"' not in request.lower()
    assert "sympify(" not in sidecar
    assert "parse_expr(" not in sidecar
    assert "eval(" not in sidecar


def test_godot_runtime_smoke_covers_exact_reported_latex_sources() -> None:
    smoke = read("tools/math_compute_input_smoke_test.gd")
    assert '"x^{2} + 3x - 10 = 0"' in smoke
    assert '"-4x + \\\\left(-4\\\\right) \\\\cdot 2 = -20"' in smoke
    assert "FormulaTextInputInterpreter.interpret(source)" in smoke
    assert "MathContractV1.is_single_equation" in smoke
    assert "\\\\begin{aligned}" in smoke
    assert "presentation-only LaTeX" in smoke
