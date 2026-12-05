from pathlib import Path
import json

ROOT = Path(__file__).resolve().parents[1]


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def test_runtime_discovery_is_local_deterministic_and_health_checked() -> None:
    locator = read("scripts/handwriting/seshat_runtime_locator.gd")
    config = read("scripts/handwriting/seshat_runtime_config.gd")
    provider = read("scripts/handwriting/seshat_handwritten_math_provider.gd")
    assert "OS.get_executable_path()" in locator
    assert "tools/runtimes/seshat" in locator
    assert "validation_error_key(candidate)" in locator
    assert "_referenced_resources_exist" in config
    assert "SeshatRuntimeLocator.new().resolve" in provider
    assert "HTTPRequest" not in locator + config + provider


def test_workspace_keeps_ink_latex_preview_and_global_motor_together() -> None:
    overlay = read("scripts/handwriting/handwritten_formula_overlay.gd")
    assert "HandwritingInkCanvas.new()" in overlay
    assert "TextEdit.new()" in overlay
    assert "request_preview_texture" in overlay
    assert "GestureDecisionPie.new()" not in overlay
    assert 'Surface.HANDWRITING' in read("scripts/ui/board_screen.gd")
    assert "draft_committed" in overlay
    assert "formula_recognized" not in overlay


def test_selected_strokes_use_adapter_and_atomic_history_command() -> None:
    board = read("scripts/ui/board_screen.gd")
    adapter = read("scripts/handwriting/board_stroke_ink_adapter.gd")
    command = read("scripts/core/create_formula_from_strokes_command.gd")
    actions = {item["id"]: item for item in json.loads(read("config/pie/actions.json"))["actions"]}
    assert "BoardStrokeInkAdapter.from_selection" in board
    assert "CreateFormulaFromStrokesCommand.new" in board
    assert "BoardTransformGeometry.rotate_points" in adapter
    assert "DeleteEntitiesCommand" in command
    assert "board.recognize_selected_strokes" in actions["group.board.selection.generic"]["children"]
    assert actions["board.recognize_selected_strokes"]["availability"] == "board_math_ink_selection"


def test_pen_has_unambiguous_math_capability_and_editor_is_adaptive() -> None:
    palette = read("scripts/ui/drawing_tool_palette.gd")
    editor = read("scripts/ui/formula_editor_panel.gd")
    actions = {item["id"]: item for item in json.loads(read("config/pie/actions.json"))["actions"]}
    assert "action_select_math_pen" not in palette
    assert "StrokeStore.STYLE_PEN" in palette
    assert "board.draw.math_pen" not in actions["group.board.tools.generic"]["children"]
    assert "handwriting.pen_math_hint" in palette
    assert "get_viewport().size_changed" in editor
    assert "PREFERRED_HEIGHT_RATIO" in editor
