from pathlib import Path
import json

ROOT = Path(__file__).resolve().parents[1]


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def test_handwriting_is_removable_provider_capability_not_formula_storage() -> None:
    service = read("scripts/handwriting/handwritten_math_recognition_service.gd")
    provider = read("scripts/handwriting/seshat_handwritten_math_provider.gd")
    ink = read("scripts/handwriting/ink_expression.gd")
    formula_store = read("scripts/core/formula_store.gd")
    board = read("scripts/ui/board_screen.gd")

    assert "SeshatHandwrittenMathProvider.new()" in service
    assert "HandwrittenMathRecognitionProvider" in provider
    assert "SCG_INK" in ink
    assert "SidecarProcessRunner" in provider
    assert "request_expression" in service
    assert "open_handwritten_draft" in board
    assert "handwrit" not in formula_store.lower()


def test_seshat_integration_is_explicit_local_and_has_no_hidden_network_path() -> None:
    provider = read("scripts/handwriting/seshat_handwritten_math_provider.gd")
    runtime = read("scripts/handwriting/seshat_runtime_config.gd")
    overlay = read("scripts/handwriting/handwritten_formula_overlay.gd")
    docs = read("tools/seshat/README.md")

    assert '"-c"' in provider and '"-i"' in provider
    assert "Config/CONFIG" in runtime
    assert "FILE_MODE_OPEN_DIR" in overlay
    assert "set_runtime_root" in overlay
    combined = "\n".join([provider, runtime, overlay]).lower()
    assert "httprequest" not in combined
    assert "download" not in combined
    assert "No handwriting data is uploaded" in docs


def test_spatial_move_reuses_board_transform_history_and_decision_pie() -> None:
    board_view = read("scripts/board/native_board_view.gd")
    overlay = read("scripts/ui/board_spatial_move_overlay.gd")
    board = read("scripts/ui/board_screen.gd")
    handler = read("scripts/interaction/handlers/board_action_handler.gd")

    assert "begin_spatial_move" in board_view
    assert "_start_move()" in board_view
    assert "_begin_live_transform()" in board_view
    assert "_finish_transform_action()" in board_view
    assert "TransformEntitiesCommand" in board_view
    assert "GestureDecisionPie.new()" in overlay
    assert "commit_spatial_move" in board
    assert "cancel_spatial_move" in board
    assert "BOARD_MOVE_SELECTION_SPATIAL" in handler


def test_edge_pan_is_one_primitive_for_mouse_drag_and_spatial_move() -> None:
    edge = read("scripts/interaction/viewport_edge_pan.gd")
    board_view = read("scripts/board/native_board_view.gd")
    assert "class_name ViewportEdgePan" in edge
    assert "_edge_pan.displacement" in board_view
    assert "_pointer_action == ACTION_MOVE and _action_started" in board_view
    # Spatial move deliberately enters the same ACTION_MOVE state as ordinary drag,
    # so the process-level edge-pan path serves both inputs without a second engine.
    spatial = board_view.split("func begin_spatial_move", 1)[1].split("func update_spatial_move_pointer", 1)[0]
    assert "_start_move()" in spatial
    assert "_pointer_action" not in spatial or "ACTION_MOVE" not in spatial


def test_pie_exposes_handwriting_and_move_without_nested_feature_specific_business_logic() -> None:
    actions = {item["id"]: item for item in json.loads(read("config/pie/actions.json"))["actions"]}
    assert "board.create_handwritten_formula" in actions["group.board.create"]["children"]
    assert "board.move_selection_spatial" in actions["group.board.selection.generic"]["children"]
    assert "board.move_selection_spatial" in actions["group.board.selection.formula"]["children"]
    assert actions["board.move_selection_spatial"]["availability"] == "board_movable_selection"
