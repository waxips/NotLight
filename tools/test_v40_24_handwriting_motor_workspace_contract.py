from pathlib import Path
import json

ROOT = Path(__file__).resolve().parents[1]


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def test_handwriting_is_a_first_class_global_pie_surface() -> None:
    contexts = json.loads(read("config/pie/contexts.json"))["contexts"]
    surfaces = {item["surface"]: item for item in contexts}
    ids = {item["action"] for item in surfaces["handwriting"]["items"]}
    assert len(ids) == 8
    assert "handwriting.recognize" in ids
    assert "handwriting.toggle_reference" in ids
    assert "handwriting.commit" in ids
    formula_editor_ids = {item["action"] for item in surfaces["formula_editor"]["items"]}
    assert "group.formula.input" in formula_editor_ids
    actions = json.loads(read("config/pie/actions.json"))["actions"]
    by_id = {item["id"]: item for item in actions}
    assert "formula.open_handwriting" in by_id["group.formula.input"]["children"]


def test_selected_pen_strokes_auto_recognize() -> None:
    board = read("scripts/ui/board_screen.gd")
    assert "_selection_contains_only_math_ink" in board
    assert "open_draft(draft, true)" in board
    assert "get_style_id(entity_id) != StrokeStore.STYLE_PEN" in board


def test_reference_and_latex_insertion_are_reused() -> None:
    reference = read("scripts/ui/formula_latex_reference_panel.gd")
    editor = read("scripts/ui/formula_editor_panel.gd")
    overlay = read("scripts/handwriting/handwritten_formula_overlay.gd")
    assert "open_compact" in reference
    assert "LatexSourceEditing.insert_reference_entry" in editor
    assert "LatexSourceEditing.insert_reference_entry" in overlay


def test_modal_shell_uses_motor_graphics_not_edge_vignette() -> None:
    shell = read("scripts/ui/adaptive_modal_workspace_shell.gd")
    assert "draw_arc" in shell
    assert "horizon_y" in shell
    assert "_add_edge_layer" not in shell
