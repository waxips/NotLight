from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(relative: str) -> str:
    return (ROOT / relative).read_text(encoding="utf-8")


def test_connector_direction_controls_are_explicit_and_render_atomically() -> None:
    toolbar = read("scripts/ui/connector_context_toolbar.gd")
    board = read("scripts/ui/board_screen.gd")
    view = read("scripts/board/native_board_view.gd")
    geometry = read("scripts/core/connector_geometry.gd")
    assert "_on_direction_button_toggled.bind(direction)" in toolbar
    assert "func _on_direction_button_toggled(enabled: bool, direction: int)" in toolbar
    assert "refresh_connector_visuals_now()" in board
    assert "func refresh_connector_visuals_now() -> void:" in view
    highlight = view.split("func _draw_connector_highlight", 1)[1].split("func refresh_connector_visuals_now", 1)[0]
    assert "ConnectorStore.DIRECTION_NONE" in highlight
    assert "direction_has_source_arrow" in geometry
    assert "direction_has_target_arrow" in geometry


def test_connector_runtime_smoke_covers_all_four_direction_modes() -> None:
    smoke = read("tools/core_smoke_test.gd")
    assert "ConnectorStore.DIRECTION_NONE" in smoke
    assert "ConnectorStore.DIRECTION_FORWARD" in smoke
    assert "ConnectorStore.DIRECTION_REVERSE" in smoke
    assert "ConnectorStore.DIRECTION_BOTH" in smoke
    assert "connector direction mode was not stored" in smoke


def test_pie_light_cell_outline_is_a_persisted_independent_setting() -> None:
    settings = read("scripts/settings/app_settings_store.gd")
    dialog = read("scripts/ui/settings_dialog.gd")
    pie = read("scripts/ui/pie_menu_overlay.gd")
    app = read("scripts/app/app_root.gd")
    assert "const SETTINGS_SCHEMA_VERSION: int =" in settings
    assert "DEFAULT_PIE_CELL_LIGHT_OUTLINE" in settings
    assert '"pie_cell_light_outline"' in settings
    assert "set_pie_cell_light_outline" in settings
    assert "settings.feel.cell_outline" in dialog
    assert "_cell_outline_color" in pie
    assert "surface.lightened(0.16)" in pie
    assert "pie_cell_light_outline" in app


def test_history_time_layer_has_no_dialog_frame_and_keeps_explicit_commit() -> None:
    overlay = read("scripts/ui/command_history_overlay.gd")
    assert "draw_style_box" not in overlay
    assert "PanelContainer" not in overlay
    assert "_draw_time_flow_particles" in overlay
    assert "_selection_visual_index" in overlay
    assert "SELECTED_SPRING_FREQUENCY" in overlay
    release_block = overlay.split("if not key_event.pressed and _is_direction_key", 1)[1].split("return true", 1)[0]
    assert "_latched = true" in release_block
    assert "_commit_selected()" not in release_block
