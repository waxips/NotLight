from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def test_rotation_is_one_transform_semantic_across_storage_geometry_and_history() -> None:
    transform = read("scripts/core/board_transform_store.gd")
    command = read("scripts/core/transform_entities_command.gd")
    runtime = read("scripts/core/board_runtime.gd")
    hit_test = read("scripts/core/board_hit_test_system.gd")
    view = read("scripts/board/native_board_view.gd")
    assert "var rotations: PackedFloat32Array" in transform
    assert "before_rotations: PackedFloat32Array" in command
    assert "after_rotations: PackedFloat32Array" in command
    assert "BoardTransformGeometry.enclosing_aabb" in runtime
    assert "BoardTransformGeometry.contains_point" in hit_test
    assert "ACTION_ROTATE" in view
    assert "_draw_rotation_handle" in view
    assert "ROTATION_ICON_RADIUS" in view
    assert "top_right_world" in view
    assert "draw_arc(handle_screen" in view
    assert "_corner_resize_bounds" in view
    assert "board.rotation.command" in view


def test_rotation_is_available_from_miro_handle_and_semantic_gesture_value() -> None:
    action_ids = read("scripts/interaction/app_action_id.gd")
    handler = read("scripts/interaction/handlers/board_action_handler.gd")
    board = read("scripts/ui/board_screen.gd")
    actions = json.loads(read("config/pie/actions.json"))["actions"]
    by_id = {item["id"]: item for item in actions}
    assert 'BOARD_ADJUST_ROTATION' in action_ids
    assert 'board.action_adjust_selection_rotation()' in handler
    assert 'func action_adjust_selection_rotation() -> bool:' in board
    assert 'BoardRotationGestureValueOverlay' in board
    assert '_on_rotation_previewed' in board
    assert '_on_rotation_committed' in board
    assert by_id["board.adjust_rotation"]["availability"] == "board_single_rotatable"


def test_plain_math_is_a_typed_interpretation_layer_not_more_clipboard_regex() -> None:
    parser = read("scripts/interaction/plain_math_parser.gd")
    interpretation = read("scripts/interaction/formula_text_interpretation.gd")
    interpreter = read("scripts/interaction/formula_text_input_interpreter.gd")
    board = read("scripts/ui/board_screen.gd")
    toolbar = read("scripts/ui/text_context_toolbar.gd")
    assert "class_name PlainMathParser" in parser
    assert "func _parse_comparison() -> PlainMathNode" in parser
    assert "func _parse_product() -> PlainMathNode" in parser
    assert '"\\\\begin{aligned}%s\\\\end{aligned}"' in parser
    assert "class_name FormulaTextInterpretation" in interpretation
    assert "PlainMathParser.parse" in interpreter
    assert "get_primary_text_formula_candidate" in read("scripts/board/native_board_view.gd")
    assert "FormulaTextInputInterpreter.interpret" in board
    assert "convert_formula_requested" in toolbar


def test_formula_reference_is_a_large_surface_overlay_and_supports_ui_and_motor_paths() -> None:
    catalog = read("scripts/ui/latex_reference_catalog.gd")
    panel = read("scripts/ui/formula_latex_reference_panel.gd")
    editor = read("scripts/ui/formula_editor_panel.gd")
    board = read("scripts/ui/board_screen.gd")
    handler = read("scripts/interaction/handlers/formula_action_handler.gd")
    contexts = json.loads(read("config/pie/contexts.json"))["contexts"]
    formula_context = next(item for item in contexts if item["surface"] == "formula_editor")
    assert "class_name LatexReferenceCatalog" in catalog
    insertion = read("scripts/formula/latex_source_editing.gd")
    assert 'entry.insertion_plan(selected_text)' in insertion
    assert "LatexSourceEditing.insert_reference_entry" in editor
    assert "FormulaRenderService" in panel
    assert "request_texture" in panel
    assert "NORMAL_RIGHT_ANCHOR" in panel
    assert "SPATIAL_RIGHT_ANCHOR" in panel
    assert 'theme_type_variation = "FloatingPanel"' in panel
    assert "PREVIEW_WIDTH" in panel and "PREVIEW_HEIGHT" in panel
    assert "SPATIAL_SCROLL_DEADZONE_RATIO" in panel
    assert "CursorSpatialNavigation" in panel
    assert "_on_entry_hovered" in panel
    assert "func handle_input(event: InputEvent) -> bool:" in panel
    assert "latex_reference_requested.emit(spatial_mode)" in editor
    assert "_build_latex_reference_panel()" in board
    assert "_latex_reference_panel.toggle(spatial_mode)" in board
    assert "_formula_editor.insert_reference_entry(entry_id)" in board
    assert "_latex_reference_panel" not in editor
    assert "action_formula_open_reference(true)" in handler
    assert any(item["action"] == "group.formula.input" for item in formula_context["items"])
    actions = json.loads(read("config/pie/actions.json"))["actions"]
    by_id = {item["id"]: item for item in actions}
    assert "formula.open_reference" in by_id["group.formula.input"]["children"]


def test_rotation_rendering_covers_retained_and_live_board_surfaces() -> None:
    files = [
        "scripts/render/text_block_batch_renderer.gd",
        "scripts/render/image_batch_renderer.gd",
        "scripts/render/pdf_batch_renderer.gd",
        "scripts/render/formula_batch_renderer.gd",
        "scripts/render/video_batch_renderer.gd",
        "scripts/render/audio_batch_renderer.gd",
        "scripts/render/stroke_batch_renderer.gd",
        "scripts/board/note_portal_batch_renderer.gd",
    ]
    for rel in files:
        source = read(rel)
        assert "rotation" in source, rel
    for rel in [
        "scripts/modules/module_surface_pool.gd",
        "scripts/notes/note_board_surface_pool.gd",
        "scripts/ui/video_player_pool.gd",
        "scripts/ui/audio_player_pool.gd",
    ]:
        source = read(rel)
        assert ".rotation" in source, rel
