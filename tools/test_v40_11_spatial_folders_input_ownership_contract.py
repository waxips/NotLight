from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def test_cursor_spatial_navigation_has_non_destructive_input_suspension() -> None:
    source = read("scripts/interaction/cursor_spatial_navigation.gd")
    assert "var input_suspended: bool = false" in source
    assert "func set_input_suspended(suspended: bool) -> void:" in source
    assert "func is_input_active() -> bool:" in source
    assert "return enabled and not input_suspended" in source
    assert "if not is_input_active()" in source


def test_board_and_other_spatial_surfaces_share_input_ownership_boundary() -> None:
    board = read("scripts/ui/board_screen.gd")
    native = read("scripts/board/native_board_view.gd")
    library = read("scripts/ui/asset_library_view.gd")
    modules = read("scripts/ui/module_picker_panel.gd")
    notes = read("scripts/notes/note_workspace_overlay.gd")
    hub = read("scripts/ui/hub_screen.gd")
    root = read("scripts/app/app_root.gd")
    reference = read("scripts/ui/formula_latex_reference_panel.gd")

    assert "func _sync_spatial_input_ownership() -> void:" in board
    assert "func _bind_spatial_input_ownership_control(control: Control) -> void:" in board
    assert "func _bind_spatial_input_ownership_window(window: Window) -> void:" in board
    assert "_bind_spatial_input_ownership_window(_microphone_permission_dialog)" in board
    assert "_bind_spatial_input_ownership_control(_microphone_permission_dialog)" not in board
    assert "_board_view.set_spatial_input_suspended(board_blocked)" in board
    assert "_spatial_library.set_navigation_suspended(not spatial_owns_pointer)" in board
    assert "_resource_graph.set_navigation_suspended(not graph_owns_pointer)" in board
    assert "_notes_workspace.set_spatial_input_suspended(not notes_owns_pointer)" in board
    assert "_asset_view.set_spatial_input_suspended(not library_owns_pointer)" in board
    assert "_module_picker.set_spatial_input_suspended(not modules_own_pointer)" in board

    assert "func set_spatial_input_suspended(suspended: bool) -> void:" in native
    assert "func set_spatial_input_suspended(suspended: bool) -> void:" in library
    assert "func set_spatial_input_suspended(suspended: bool) -> void:" in modules
    assert "func set_spatial_input_suspended(suspended: bool) -> void:" in notes
    assert "func set_global_spatial_input_suspended(suspended: bool) -> void:" in board
    assert "func set_global_spatial_input_suspended(suspended: bool) -> void:" in hub
    assert "func _sync_spatial_input_ownership() -> void:" in hub
    assert "_settings_dialog != null and _settings_dialog.visible" in hub
    assert "func set_spatial_input_suspended(suspended: bool) -> void:" in reference
    assert "_pie_menu.visibility_changed.connect(_sync_global_spatial_input_ownership)" in root
    assert "_board_screen.set_global_spatial_input_suspended" in root
    assert "_hub_screen.set_global_spatial_input_suspended" in root


def test_spatial_folders_are_a_projection_over_existing_folder_identity() -> None:
    overlay = read("scripts/ui/spatial_resource_library_overlay.gd")
    portal = read("scripts/ui/spatial_folder_portal.gd")

    assert "var _current_folder_id: String = AssetLibraryService.FOLDER_ANY" in overlay
    assert "library.list_folders()" in overlay
    assert "library.query_assets(" in overlay
    assert "_current_folder_id," in overlay
    assert "func _enter_folder(folder_id: String) -> bool:" in overlay
    assert "func _navigate_folder_up() -> bool:" in overlay
    assert "func action_open_selected_folder() -> bool:" in overlay
    assert "class_name SpatialFolderPortal" in portal
    assert "signal open_requested(folder_id: String)" in portal
    assert 'load("res://assets/icons/folder.svg") as Texture2D' in portal


def test_continuous_value_pie_actions_use_semantic_icons() -> None:
    data = json.loads(read("config/pie/actions.json"))
    actions = {str(item["id"]): item for item in data["actions"]}
    expected = {
        "board.adjust_rotation": "res://assets/icons/rotate.svg",
        "board.adjust_scale": "res://assets/icons/scale.svg",
        "formula.adjust_scale": "res://assets/icons/scale.svg",
        "board.media.adjust_seek": "res://assets/icons/seek.svg",
        "board.pdf.adjust_page": "res://assets/icons/pages.svg",
    }
    for action_id, icon in expected.items():
        assert actions[action_id]["icon"] == icon
        assert (ROOT / icon.removeprefix("res://")).is_file()


def test_spatial_focus_uses_one_dynamic_activation_action_for_folders_and_resources() -> None:
    actions_data = json.loads(read("config/pie/actions.json"))
    actions = {str(item["id"]): item for item in actions_data["actions"]}
    contexts_data = json.loads(read("config/pie/contexts.json"))
    spatial = next(item for item in contexts_data["contexts"] if item["surface"] == "spatial_library")
    entries = [(item["action"], item["slot"]) for item in spatial["items"]]

    activate = actions["spatial.activate_focus"]
    assert activate["availability"] == "spatial_focus"
    assert activate["label_policy"] == "spatial_focus_activate"
    assert activate["icon"] == "res://assets/icons/enter.svg"
    assert entries.count(("spatial.activate_focus", 2)) == 1
    assert len({slot for _, slot in entries}) == len(entries)

    context = read("scripts/interaction/interaction_context.gd")
    catalog = read("scripts/interaction/app_action_catalog.gd")
    handler = read("scripts/interaction/handlers/library_action_handler.gd")
    assert 'var selected_folder_id: String = ""' in context
    assert "PieActionSpec.LabelPolicy.SPATIAL_FOCUS_ACTIVATE" in catalog
    assert '"spatial_folders.open_action" if not context.selected_folder_id.is_empty()' in catalog
    assert "AppActionId.SPATIAL_ACTIVATE_FOCUS" in handler
    assert "if not context.selected_folder_id.is_empty():" in handler
