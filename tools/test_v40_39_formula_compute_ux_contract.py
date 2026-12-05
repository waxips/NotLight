from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def test_legacy_formula_semantics_are_resolved_without_mutating_core_store() -> None:
    resolver = read("scripts/interaction/formula_math_semantics.gd")
    toolbar = read("scripts/ui/formula_context_toolbar.gd")
    board = read("scripts/ui/board_screen.gd")

    assert "class_name FormulaMathSemantics" in resolver
    assert "FormulaTextInputInterpreter.interpret(normalized_source)" in resolver
    assert "Persisted semantic data wins" in resolver
    assert "FormulaMathSemantics.document_for_record(record)" in toolbar
    assert "FormulaMathSemantics.record_with_resolved_semantics(" in board
    assert "FormulaMathSemantics.document_for_record(formula_record)" in board
    # Core FormulaStore must remain a storage layer; on-demand semantic recovery belongs
    # to the interaction/math boundary, not to persistence side effects.
    assert "FormulaTextInputInterpreter" not in read("scripts/core/formula_store.gd")


def test_formula_context_toolbar_keeps_compute_discoverable() -> None:
    toolbar = read("scripts/ui/formula_context_toolbar.gd")
    assert '_compute_button.visible = true' in toolbar
    assert '_compute_button.disabled = not valid' in toolbar
    assert '"formula.compute.no_semantics_help"' in toolbar
    assert "MathComputationOperation.preferred(_math_document)" in toolbar
    for token in ("SOLVE", "SIMPLIFY", "FACTOR", "EXPAND", "EVALUATE"):
        assert f"MathComputationOperation.{token}" in toolbar


def test_formula_editor_computes_current_unsaved_draft_inline() -> None:
    editor = read("scripts/ui/formula_editor_panel.gd")
    board = read("scripts/ui/board_screen.gd")

    assert "signal compute_requested(operation: StringName, record: Dictionary)" in editor
    assert "func current_math_document() -> Dictionary:" in editor
    assert "func action_compute(operation: StringName) -> bool:" in editor
    assert "compute_requested.emit(operation, record)" in editor
    assert "func show_compute_pending(operation: StringName) -> void:" in editor
    assert "func show_compute_result(result: MathComputationResult) -> void:" in editor
    assert "func _on_editor_compute_use_pressed() -> void:" in editor
    assert 'NotLightL10n.bind_text(title, "formula.compute.editor_title")' in editor
    assert 'NotLightL10n.bind_text(hint, "formula.compute.editor_hint")' in editor
    # Compute is a primary editor capability: it sits directly after the source
    # field, before secondary reference/input tools and the render preview.
    source_pos = editor.index("root.add_child(_source_edit)")
    compute_pos = editor.index("_build_compute_section(root)", source_pos)
    reference_pos = editor.index("var reference_actions: HFlowContainer", compute_pos)
    assert source_pos < compute_pos < reference_pos

    assert "_formula_editor.compute_requested.connect(_on_formula_editor_compute_requested)" in board
    assert "_formula_editor.compute_cancel_requested.connect(_on_formula_editor_compute_cancel_requested)" in board
    assert "if _formula_editor != null and _formula_editor.visible:" in board
    assert "return _formula_editor.action_compute(operation)" in board
    assert "FormulaComputeOrigin.EDITOR" in board
    assert "_formula_editor.show_compute_result(result)" in board


def test_selected_formula_pie_still_uses_one_compute_family() -> None:
    actions = json.loads(read("config/pie/actions.json"))["actions"]
    by_id = {item["id"]: item for item in actions}
    assert by_id["group.formula.compute"]["children"] == [
        "formula.solve",
        "formula.simplify",
        "formula.factor",
        "formula.expand",
        "formula.evaluate",
    ]
    catalog = read("scripts/interaction/app_action_catalog.gd")
    assert 'group_id = &"group.formula.compute"' in catalog
    assert 'definition.label_key = "formula.compute.group"' in catalog


def test_formula_editor_pie_exposes_compute_as_one_family_without_overcrowding() -> None:
    contexts = json.loads(read("config/pie/contexts.json"))["contexts"]
    formula_context = next(item for item in contexts if item["surface"] == "formula_editor")
    slots = {item["slot"]: item["action"] for item in formula_context["items"]}
    assert slots == {
        0: "formula.apply",
        1: "formula.focus_source",
        2: "formula.copy_latex",
        3: "group.formula.compute",
        4: "formula.cancel",
        5: "group.formula.input",
        6: "group.formula.display",
    }

    actions = json.loads(read("config/pie/actions.json"))["actions"]
    by_id = {item["id"]: item for item in actions}
    assert by_id["group.formula.compute"]["children"] == [
        "formula.solve",
        "formula.simplify",
        "formula.factor",
        "formula.expand",
        "formula.evaluate",
    ]
    assert by_id["group.formula.input"]["children"] == [
        "formula.recognize_clipboard",
        "formula.open_reference",
        "formula.open_handwriting",
    ]


def test_new_compute_ux_localization_is_complete() -> None:
    required = {
        "formula.compute.editor_title",
        "formula.compute.editor_hint",
        "formula.compute.editor_ready",
        "formula.compute.editor_no_semantics",
        "formula.compute.editor_pending",
        "formula.compute.editor_done",
        "formula.compute.use_result",
        "formula.compute.copied_result",
        "formula.compute.no_semantics_help",
        "pie.group.formula_input",
    }
    for locale in ("ru", "uk", "be", "en"):
        strings = json.loads(read(f"localization/core/{locale}.json"))["strings"]
        assert required <= set(strings)
