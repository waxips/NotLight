import json
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(relative: str) -> str:
    return (ROOT / relative).read_text(encoding="utf-8")


def pie_payloads():
    actions = json.loads(read("config/pie/actions.json"))["actions"]
    contexts = json.loads(read("config/pie/contexts.json"))["contexts"]
    return {item["id"]: item for item in actions}, {item["surface"]: item for item in contexts}


def test_modal_gesture_confirmation_is_shared() -> None:
    primitive = read("scripts/interaction/gesture_decision_pie.gd")
    value = read("scripts/ui/gesture_value_overlay.gd")
    history = read("scripts/ui/command_history_overlay.gd")
    clipboard = read("scripts/ui/clipboard_history_overlay.gd")
    assert "class_name GestureDecisionPie" in primitive
    assert "Choice.CONFIRM if delta.y < 0.0 else Choice.CANCEL" in primitive
    for consumer in (value, history, clipboard):
        assert "GestureDecisionPie.new()" in consumer
        assert ".confirmed.connect(" in consumer
        assert ".cancelled.connect(" in consumer
        assert ".handle_input(event)" in consumer


def test_clipboard_history_is_bounded_and_reuses_board_paste_paths() -> None:
    service = read("scripts/interaction/clipboard_service.gd")
    overlay = read("scripts/ui/clipboard_history_overlay.gd")
    board = read("scripts/ui/board_screen.gd")
    actions, contexts = pie_payloads()
    assert "const MAX_HISTORY_ENTRIES: int = 12" in service
    assert "const MAX_IMAGE_HISTORY_PIXELS" in service
    assert "capture_current" in service and "history_snapshot" in service
    assert "MAX_VISIBLE_ENTRIES: int = 8" in overlay
    assert "_paste_text_payload_at(entry.text" in board
    assert "_paste_image_payload_at(entry.image" in board
    assert "board.paste_history" in actions
    board_root = {item["action"] for item in contexts["board"]["items"]}
    assert "group.board.edit" in board_root
    assert {"board.paste", "board.paste_history", "board.undo", "board.redo"} <= set(actions["group.board.edit"]["children"])


def test_graph_hover_gesture_open_link_mode_and_thumbnail_budget_are_shared() -> None:
    canvas = read("scripts/notes/notes_graph_canvas.gd")
    resource = read("scripts/ui/resource_graph_overlay.gd")
    notes = read("scripts/notes/note_workspace_overlay.gd")
    assert "signal node_hover_changed(node_id: String)" in canvas
    assert "func get_interaction_node_id() -> String:" in canvas
    assert "_gesture_open_armed" in canvas
    assert "Hold anywhere, acquire a node by hover, release to open it" in canvas
    assert "func set_link_mode_enabled(enabled: bool)" in canvas
    assert "func _handle_link_mode_click(hit: int)" in canvas
    assert "func set_thumbnail_mode_enabled(enabled: bool)" in canvas
    assert "func visible_node_ids(maximum_count: int = 96)" in canvas
    assert "THUMBNAIL_VISIBLE_BUDGET: int = 96" in resource
    assert "THUMBNAIL_REQUESTS_PER_TICK" in resource
    assert "FileAccess.file_exists(_video_media.thumbnail_path(asset_id))" in resource
    assert "node_hover_changed.connect(_on_node_hover_changed)" in resource
    assert "get_interaction_node_id()" in notes


def test_resource_thumbnail_mode_remains_dod_and_does_not_create_node_controls() -> None:
    resource = read("scripts/ui/resource_graph_overlay.gd")
    canvas = read("scripts/notes/notes_graph_canvas.gd")
    assert "NotesGraphCanvas.new()" in resource
    assert "Control.new()" not in resource
    assert "query_rect(_visible_graph_rect()" in canvas
    assert "MAX_VISIBLE_NODES" in canvas and "MAX_VISIBLE_EDGES" in canvas
    assert "_node_thumbnails: Dictionary" in canvas
    assert "_prune_node_thumbnails()" in canvas


def test_board_side_drawers_are_real_interaction_contexts() -> None:
    interaction = read("scripts/interaction/interaction_context.gd")
    catalog = read("scripts/interaction/app_action_catalog.gd")
    board = read("scripts/ui/board_screen.gd")
    modules = read("scripts/ui/module_picker_panel.gd")
    library = read("scripts/ui/asset_library_view.gd")
    actions, contexts = pie_payloads()
    assert "BOARD_LIBRARY" in interaction and "BOARD_MODULES" in interaction
    assert 'return &"board_library"' in catalog and 'return &"board_modules"' in catalog
    assert "InteractionContext.Surface.BOARD_LIBRARY" in board
    assert "InteractionContext.Surface.BOARD_MODULES" in board
    assert "mouse_entered.connect" in library
    assert "mouse_entered.connect" in modules
    assert "board_library" in contexts and "board_modules" in contexts
    assert "board.module.create_selected" in actions


def test_drawing_controls_are_gesture_actions_without_parallel_brush_state() -> None:
    palette = read("scripts/ui/drawing_tool_palette.gd")
    board = read("scripts/ui/board_screen.gd")
    router = read("scripts/interaction/handlers/board_action_handler.gd")
    actions, _contexts = pie_payloads()
    assert "func action_select_style(style_id: int) -> bool:" in palette
    assert "func action_set_width(value: float) -> bool:" in palette
    assert "_drawing_palette.action_select_style(style_id)" in board
    assert "GestureValueOverlay" in board
    assert "BOARD_DRAW_ADJUST_WIDTH" in router
    assert "group.board.tools" in actions
    children = set(actions["group.board.tools"]["children"])
    assert {
        "board.draw.pen",
        "board.draw.pencil",
        "board.draw.highlighter",
        "board.draw.spray",
        "board.draw.eraser",
        "board.draw.adjust_width",
    } <= children


def test_pie_labels_use_bounded_russian_friendly_layout() -> None:
    pie = read("scripts/ui/pie_menu_overlay.gd")
    motor = json.loads(read("config/interaction/motor.json"))
    assert motor["pie"]["root_label_width"] == 136.0
    assert "_motor.root_label_width" in pie
    assert motor["pie"]["label_max_lines"] == 3
    assert "_motor.label_max_lines" in pie
    assert "func _fit_action_label(" in pie
    assert "func _wrap_action_label(" in pie
    assert "func _ellipsize_action_label(" in pie
    label_block = pie.split("func _draw_action_label(", 1)[1].split("\n\nfunc ", 1)[0]
    assert "draw_multiline_string" not in label_block
    assert "_fit_action_label" in label_block


def test_new_ux_strings_live_in_canonical_russian_localization() -> None:
    strings = json.loads(read("localization/core/ru.json"))["strings"]
    required = {
        "gesture_decision.confirm",
        "gesture_decision.cancel",
        "clipboard_history.title",
        "clipboard_history.hint",
        "resource_graph.link_mode.enable",
        "resource_graph.link_mode.canvas_hint",
        "resource_graph.thumbnails.enable",
        "resource_graph.cursor_open_hint",
        "notes.graph.link_mode.enable",
        "notes.graph.cursor_open_hint",
        "drawing.width.gesture_title",
        "pie.action.paste_history",
        "pie.action.brush_width",
    }
    assert required <= set(strings)
    assert all(str(strings[key]).strip() for key in required)
