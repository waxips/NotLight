from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def test_handwriting_reference_uses_shared_companion_geometry_without_overlap() -> None:
    board = read("scripts/ui/board_screen.gd")
    layout = read("scripts/ui/companion_panel_layout.gd")
    shell = read("scripts/ui/adaptive_modal_workspace_shell.gd")
    overlay = read("scripts/handwriting/handwritten_formula_overlay.gd")

    assert "CompanionPanelLayout.horizontal(" in board
    assert "workspace_min_width + safe_gap + companion_min_width" in layout
    assert "group_left + companion_width + safe_gap" in layout
    assert "return plan.configure(hidden_workspace_rect, focus_rect, false, false)" in layout
    assert "set_panel_rect_override" in shell
    assert "set_dismiss_on_scrim_enabled(false)" in overlay
    assert "clear_companion_layout" in overlay


def test_compact_reference_keeps_horizontal_rendered_examples() -> None:
    panel = read("scripts/ui/formula_latex_reference_panel.gd")
    refresh = panel.split("func _refresh_previews() -> void:", 1)[1].split("\n\nfunc ", 1)[0]

    assert "var row: HBoxContainer = HBoxContainer.new()" in panel
    assert "_preview_columns[index].visible = true" in panel
    assert "_arrows[index].visible = true" in panel
    assert "or _compact_mode" not in refresh
    assert "COMPACT_PREVIEW_MIN_WIDTH" in panel
    assert "COMPACT_PREVIEW_MAX_WIDTH" in panel
    assert "_is_card_near_viewport" in panel
    assert "render_failed.connect(_on_render_failed)" in panel


def test_reference_owns_pie_context_while_open_beside_handwriting() -> None:
    board = read("scripts/ui/board_screen.gd")
    context_block = board.split("func build_interaction_context", 1)[1].split("func ", 1)[0]
    reference_index = context_block.index("InteractionContext.Surface.FORMULA_REFERENCE")
    handwriting_index = context_block.index("InteractionContext.Surface.HANDWRITING")

    assert reference_index < handwriting_index
    assert "_update_formula_companion_layout(true)" in board
    assert "_latex_reference_panel.open_compact()" in board
    assert "_clear_formula_companion_layout()" in board
