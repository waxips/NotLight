from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def test_spatial_resource_activation_is_local_not_overlay_wide() -> None:
    overlay = read("scripts/ui/spatial_resource_library_overlay.gd")
    cell = read("scripts/ui/spatial_resource_cell.gd")

    assert "var _selection_armed" not in overlay
    assert "event is not InputEventMouseButton" not in overlay.split("func _input(event: InputEvent) -> void:", 1)[1].split("func _process", 1)[0]
    assert "signal activate_requested(asset_id: String)" in cell
    assert "gui_input.connect(_on_gui_input)" in cell
    assert "activate_requested.emit(asset_id)" in cell
    assert "cell.activate_requested.connect(_preview_asset_from_cell)" in overlay
    assert "func _preview_asset_from_cell(asset_id: String) -> void:" in overlay


def test_spatial_folder_back_is_sticky_contextual_and_preserves_orientation() -> None:
    overlay = read("scripts/ui/spatial_resource_library_overlay.gd")

    assert "var _folder_header_panel: PanelContainer" in overlay
    assert "add_child(_folder_header_panel)" in overlay
    assert "_folder_header_panel.position =" in overlay
    assert "_scroll.position = Vector2(field_x, 80.0)" in overlay
    assert "func action_back() -> bool:" in overlay
    assert "if action_back():" in overlay
    assert "var exited_folder_id: String = _current_folder_id" in overlay
    assert "_set_selected_folder(exited_folder_id)" in overlay
    assert "var _folder_scroll_memory: Dictionary = {}" in overlay
    assert "func _remember_current_folder_scroll() -> void:" in overlay
    assert "func _restore_folder_scroll(folder_id: String) -> void:" in overlay


def test_spatial_pie_south_is_back_in_folders_and_close_at_root() -> None:
    actions_data = json.loads(read("config/pie/actions.json"))
    actions = {str(item["id"]): item for item in actions_data["actions"]}
    contexts_data = json.loads(read("config/pie/contexts.json"))
    spatial = next(item for item in contexts_data["contexts"] if item["surface"] == "spatial_library")
    entries = {(item["action"], item["slot"]) for item in spatial["items"]}

    back = actions["spatial.close"]
    assert back["label_policy"] == "spatial_back"
    assert back["icon"] == "res://assets/icons/arrow_left.svg"
    assert ("spatial.close", 4) in entries  # south = back/close grammar

    context = read("scripts/interaction/interaction_context.gd")
    spec = read("scripts/interaction/pie_action_spec.gd")
    repository = read("scripts/interaction/pie_definition_repository.gd")
    catalog = read("scripts/interaction/app_action_catalog.gd")
    handler = read("scripts/interaction/handlers/library_action_handler.gd")
    hub = read("scripts/ui/hub_screen.gd")
    board = read("scripts/ui/board_screen.gd")

    assert "var spatial_can_go_up: bool = false" in context
    assert "result.spatial_can_go_up = spatial_can_go_up" in context
    assert "SPATIAL_BACK" in spec
    assert '"spatial_back"' in repository
    assert '"spatial_folders.up_action" if context.spatial_can_go_up else "spatial_library.close"' in catalog
    assert "action_spatial_back()" in handler
    assert "func action_spatial_back() -> bool:" in hub
    assert "func action_spatial_back() -> bool:" in board


def test_spatial_library_sidebar_title_is_contained_and_sections_are_explicit() -> None:
    overlay = read("scripts/ui/spatial_resource_library_overlay.gd")
    assert '_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART' in overlay
    assert "_title_label.clip_text = true" in overlay
    assert "_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS" in overlay
    assert '"spatial_folders.folders_section"' in overlay
    assert '"spatial_folders.resources_section"' in overlay
    assert "_section_divider.visible = has_folders and has_resources" in overlay
