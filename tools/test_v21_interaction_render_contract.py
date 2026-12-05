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
    assert 'key_event.keycode != KEY_SPACE' in app_root
    assert "_pie_menu.handle_input(event)" in app_root
    assert "get_viewport().set_input_as_handled()" in app_root
    assert 'Input.is_action_pressed("board_pan")' not in board_view
    assert 'Input.is_action_pressed("board_pan")' not in notes_graph


def test_pie_uses_context_actions_and_only_reserves_north_for_creation() -> None:
    catalog = read("scripts/interaction/app_action_catalog.gd")
    overlay = read("scripts/ui/pie_menu_overlay.gd")
    context = read("scripts/interaction/interaction_context.gd")
    assert "class_name InteractionContext" in context
    assert "const SLOT_NORTH: int = 0" in catalog
    assert "AppActionId.HUB_CREATE_BOARD" in catalog
    assert "AppActionId.LIBRARY_IMPORT_RESOURCE" in catalog
    assert "AppActionId.MODULES_INSTALL_PACKAGE" in catalog
    assert "AppActionId.BOARD_CREATE_TEXT" in catalog
    assert "const SLOT_COUNT: int = 8" in overlay
    assert "NotLightL10n.text(action.label_key)" in overlay
    assert "NotLightTheme.semantic_color" in overlay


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
