from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(relative: str) -> str:
    return (ROOT / relative).read_text(encoding="utf-8")


def test_space_is_reserved_for_modal_pie_and_board_pan_is_explicit() -> None:
    project = read("project.godot")
    app_root = read("scripts/app/app_root.gd")
    board_view = read("scripts/board/native_board_view.gd")
    notes_graph = read("scripts/notes/notes_graph_canvas.gd")
    assert "board_pan" not in project
    gestures = __import__("json").loads(read("config/interaction/gestures.json"))
    assert gestures["pie"]["trigger_physical_key"] == "Space"
    assert gestures["pie"]["text_input_requires_command_modifier"] is True
    assert "_gesture_bindings.matches_pie_trigger(key_event)" in app_root
    assert "pie_text_input_requires_command_modifier" in app_root
    assert "_pie_menu.handle_input(event)" in app_root
    assert "get_viewport().set_input_as_handled()" in app_root
    assert 'Input.is_action_pressed("board_pan")' not in board_view
    assert 'Input.is_action_pressed("board_pan")' not in notes_graph


def test_pie_is_typed_contextual_modal_and_supports_motor_semantics() -> None:
    import json
    catalog = read("scripts/interaction/app_action_catalog.gd")
    overlay = read("scripts/ui/pie_menu_overlay.gd")
    definition = read("scripts/interaction/app_action_definition.gd")
    context = read("scripts/interaction/interaction_context.gd")
    actions = json.loads(read("config/pie/actions.json"))["actions"]
    contexts = json.loads(read("config/pie/contexts.json"))["contexts"]
    action_ids = {item["id"] for item in actions}
    assert "class_name InteractionContext" in context
    assert "PieDefinitionRepository" in catalog
    assert {"hub.create_board", "library.import_resource", "modules.install_package",
            "group.board.create", "group.board.tools", "group.board.panels", "group.board.selection"} <= action_ids
    board = next(item for item in contexts if item["surface"] == "board")
    assert all(0 <= int(item["slot"]) <= 7 for item in board["items"])
    assert "enum SubmenuStyle" in definition
    assert "const SLOT_COUNT: int = 8" in overlay
    motor = json.loads(read("config/interaction/motor.json"))
    assert motor["pie"]["tap_threshold_ms"] == 160
    assert "_motor.tap_threshold_ms" in overlay
    assert "_latched = true" in overlay
    assert "_submenu_dwell_ms" in overlay
    assert "PieLayoutSolver.solve" in overlay
    assert "_half_arc_span" in overlay
    assert "action.display_label()" in overlay
    assert "AppActionInvocation.make" in overlay
    assert "NotLightTheme.semantic_color" in overlay


def test_interaction_feel_is_persisted_independently_from_render_capacity() -> None:
    settings = read("scripts/settings/app_settings_store.gd")
    dialog = read("scripts/ui/settings_dialog.gd")
    motion = read("scripts/interaction/pie_motion_profile.gd")
    assert "const SETTINGS_SCHEMA_VERSION: int =" in settings
    assert "enum InteractionFeel" in settings
    assert "DEFAULT_PIE_SUBMENU_DWELL_MS: int = 120" in settings
    assert '"interaction_feel"' in settings
    assert '"pie_reactivity"' in settings
    assert '"pie_submenu_dwell_ms"' in settings
    assert "const PAGE_FEEL: int = 3" in dialog
    assert "_build_feel_page" in dialog
    assert "class_name PieMotionProfile" in motion
    assert "InteractionFeel.WHY" in motion


def test_hub_section_switch_does_not_focus_search_implicitly() -> None:
    hub = read("scripts/ui/hub_screen.gd")
    section_body = hub.split("func _set_section(section: int) -> void:", 1)[1].split("\n\nfunc ", 1)[0]
    assert "focus_search" not in section_body
    assert 'call_deferred("_focus_section_context")' in section_body
    assert "func action_focus_search() -> bool:" in hub


def test_board_text_lod_and_closeup_connector_renderer_are_independent() -> None:
    policy = read("scripts/core/board_render_policy.gd")
    board_view = read("scripts/board/native_board_view.gd")
    connector = read("scripts/render/connector_batch_renderer.gd")
    assert "func text_lod_for_zoom_hysteretic" in policy
    assert "custom_text_lod_full_zoom" in read("scripts/settings/app_settings_store.gd")
    assert "_current_text_lod_level(render_zoom)" in board_view
    assert "draw_polyline(curve" in connector
    assert "connector_closeup_zoom" in connector
    assert "connector_curve_pixel_step" in connector


def test_tt_reuses_typed_board_command_path() -> None:
    board_screen = read("scripts/ui/board_screen.gd")
    board_view = read("scripts/board/native_board_view.gd")
    assert "TEXT_DOUBLE_TAP_MSEC" in board_screen
    assert "func _handle_text_shortcut() -> void:" in board_screen
    assert "create_text_block_at" in board_screen
    assert "func create_text_block_at(world_position: Vector2, begin_editing: bool = true) -> int:" in board_view
    assert "CreateTextBlockCommand.new" in board_view


def test_clipboard_formula_detection_and_semantic_copy_are_explicit() -> None:
    board = read("scripts/ui/board_screen.gd")
    heuristic = read("scripts/interaction/latex_clipboard_heuristics.gd")
    interpreter = read("scripts/interaction/formula_text_input_interpreter.gd")
    dialog = read("scripts/ui/possible_formula_paste_dialog.gd")
    assert "class_name LatexClipboardHeuristics" in heuristic
    assert "FormulaTextInputInterpreter.interpret" in board
    assert "LatexClipboardHeuristics.looks_like_formula" in interpreter
    assert "PossibleFormulaPasteDialog" in board
    assert "paste_as_formula_requested" in dialog
    assert "BoardEntityTypes.TEXT" in board and "ClipboardService.copy_text" in board
    assert "BoardEntityTypes.FORMULA" in board
    assert "BOARD_COPY_OBJECTS" in read("scripts/interaction/app_action_id.gd")


def test_hold_history_uses_read_only_command_labels_and_modal_overlay() -> None:
    history = read("scripts/core/board_command_history.gd")
    overlay = read("scripts/ui/command_history_overlay.gd")
    board = read("scripts/ui/board_screen.gd")
    assert "func get_recent_undo_labels" in history
    assert "func get_recent_redo_labels" in history
    assert "class_name CommandHistoryOverlay" in overlay
    assert "const MAX_VISIBLE_ENTRIES: int = 5" in overlay
    assert "_command_history_overlay.handle_input(event)" in board
    assert "HISTORY_HOLD_SECONDS" in board
    assert "session.undo()" in board and "session.redo()" in board

def test_modal_overlays_respect_godot_canvas_item_z_range() -> None:
    pie = read("scripts/ui/pie_menu_overlay.gd")
    history_overlay = read("scripts/ui/command_history_overlay.gd")
    assert "z_index = RenderingServer.CANVAS_ITEM_Z_MAX" in pie
    assert "z_index = RenderingServer.CANVAS_ITEM_Z_MAX - 1" in history_overlay
    assert "z_index = 10000" not in pie
    assert "z_index = 9500" not in history_overlay

