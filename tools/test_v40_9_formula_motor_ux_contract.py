from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def test_latex_reference_keeps_plain_space_for_contextual_pie_and_search_is_explicit() -> None:
    panel = read("scripts/ui/formula_latex_reference_panel.gd")
    editor = read("scripts/ui/formula_editor_panel.gd")
    context = read("scripts/interaction/interaction_context.gd")
    catalog = read("scripts/interaction/app_action_catalog.gd")
    contexts = json.loads(read("config/pie/contexts.json"))["contexts"]
    actions = {x["id"]: x for x in json.loads(read("config/pie/actions.json"))["actions"]}
    reference = next(x for x in contexts if x["surface"] == "formula_reference")

    open_block = panel.split("func open(spatial_mode: bool) -> void:", 1)[1].split("\n\nfunc ", 1)[0]
    assert "_search.grab_focus()" not in open_block
    assert "_capture_and_release_incidental_focus()" in open_block
    assert "func focus_search() -> bool:" in panel and "_search.grab_focus()" in panel
    assert "KEY_SPACE:" not in panel
    assert "Space is intentionally not" in panel
    assert "deselect_on_focus_loss_enabled = false" in editor
    assert "FORMULA_REFERENCE" in context
    assert 'return &"formula_reference"' in catalog
    assert {x["action"] for x in reference["items"]} == {
        "formula.reference.insert",
        "formula.reference.focus_search",
        "formula.reference.close",
        "formula.reference.toggle_mode",
    }
    assert actions["formula.reference.insert"]["availability"] == "formula_reference_entry"


def test_reference_is_readable_and_catalog_is_substantially_more_useful() -> None:
    panel = read("scripts/ui/formula_latex_reference_panel.gd")
    catalog = read("scripts/ui/latex_reference_catalog.gd")
    assert "const SYNTAX_FONT_SIZE: int = 18" in panel
    assert 'syntax_panel.theme_type_variation = "SoftPanel"' in panel
    assert 'NotLightL10n.text("formula.reference.syntax_caption")' in panel
    assert 'NotLightL10n.text("formula.reference.preview_caption")' in panel
    assert catalog.count("LatexReferenceEntry.make(") >= 40
    for entry in ("nth_root", "derivative", "partial", "pmatrix", "vector", "infinity", "inequalities", "implies"):
        assert f'&"{entry}"' in catalog


def test_plain_math_paste_is_a_first_class_motor_decision_with_render_preview() -> None:
    dialog = read("scripts/ui/possible_formula_paste_dialog.gd")
    board = read("scripts/ui/board_screen.gd")
    handler = read("scripts/interaction/handlers/formula_action_handler.gd")
    context = read("scripts/interaction/interaction_context.gd")
    contexts = json.loads(read("config/pie/contexts.json"))["contexts"]
    paste = next(x for x in contexts if x["surface"] == "formula_paste_decision")

    assert "FORMULA_PASTE_DECISION" in context
    assert "FormulaRenderService" in dialog
    assert "_render_service.request_texture" in dialog
    assert "_render_preview" in dialog
    assert 'call_deferred("_fit_card_to_viewport")' in dialog
    assert "get_viewport().get_visible_rect().size" in dialog
    assert "grab_focus()" in dialog
    assert 'call_deferred("grab_focus")' not in dialog
    assert "focus_mode = Control.FOCUS_NONE" in dialog
    assert {x["action"] for x in paste["items"]} == {
        "formula.paste.as_formula",
        "formula.paste.edit",
        "formula.paste.cancel",
        "formula.paste.as_text",
    }
    assert "action_formula_paste_direct()" in handler
    assert "action_formula_paste_edit()" in handler
    assert "func _create_formula_record_at(record: Dictionary, world_position: Vector2) -> bool:" in board
    assert "_create_formula_record_at(record, _possible_formula_paste_world_position)" in board


def test_every_board_selection_context_can_clear_selection() -> None:
    actions = {x["id"]: x for x in json.loads(read("config/pie/actions.json"))["actions"]}
    assert "board.clear_selection" in actions["group.board.selection.generic"]["children"]
    assert "board.clear_selection" in actions["group.board.selection.formula"]["children"]
    handler = read("scripts/interaction/handlers/board_action_handler.gd")
    board = read("scripts/ui/board_screen.gd")
    assert "AppActionId.BOARD_CLEAR_SELECTION" in handler
    assert "action_clear_board_selection()" in handler
    assert "func action_clear_board_selection() -> bool:" in board
