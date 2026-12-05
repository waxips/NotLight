import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(relative: str) -> str:
    return (ROOT / relative).read_text(encoding="utf-8")


def pie_payloads():
    actions = json.loads(read("config/pie/actions.json"))["actions"]
    contexts = json.loads(read("config/pie/contexts.json"))["contexts"]
    return {item["id"]: item for item in actions}, {item["surface"]: item for item in contexts}


def test_graph_linking_has_gesture_confirmation_and_expert_chaining() -> None:
    canvas = read("scripts/notes/notes_graph_canvas.gd")
    assert "GestureDecisionPie.new()" in canvas
    assert "func is_link_confirmation_ready() -> bool:" in canvas
    assert "func _confirm_link_gesture() -> void:" in canvas
    assert "_link_source_index = target_index" in canvas
    assert "func _cancel_link_gesture() -> void:" in canvas
    assert "_pending_link_target_index = candidate if candidate >= 0 and candidate != _link_source_index else -1" in canvas


def test_graph_relations_share_contextual_undo_timewheel_primitive() -> None:
    controller = read("scripts/interaction/contextual_history_controller.gd")
    history = read("scripts/interaction/interaction_command_history.gd")
    resource = read("scripts/ui/resource_graph_overlay.gd")
    notes = read("scripts/notes/note_workspace_overlay.gd")
    assert "CommandHistoryOverlay.new()" in controller
    assert "history.redo() if key.shift_pressed else history.undo()" in controller
    assert "_hold_timer.timeout.connect(_on_hold_timeout)" in controller
    assert "InteractionCommandHistory.new()" in resource
    assert "InteractionCommandHistory.new()" in notes
    assert "resource_graph.history.linked" in resource
    assert "notes.graph.history.linked" in notes
    assert "func action_undo() -> bool:" in resource
    assert "func action_graph_undo() -> bool:" in notes
    assert "func get_recent_undo_labels" in history


def test_resource_graph_local_dive_is_relation_only_and_bounded() -> None:
    service = read("scripts/assets/asset_library_service.gd")
    overlay = read("scripts/ui/resource_graph_overlay.gd")
    assert "func resource_relation_snapshot_local(center_id: String, hops: int = 2) -> Dictionary:" in service
    assert "DenseGraphLimits.MAX_NODES" in service
    assert "resource_relation_snapshot()" in service
    assert "func action_scope_local(hops: int = -1) -> bool:" in overlay
    assert "func action_set_local_hops(hops: int) -> bool:" in overlay
    # Board connector storage must not participate in resource relation traversal.
    local_body = service.split("func resource_relation_snapshot_local", 1)[1].split("\nfunc ", 1)[0]
    assert "connector" not in local_body.lower()


def test_graph_pies_cover_history_local_dive_and_major_views() -> None:
    actions, contexts = pie_payloads()
    resource_root = {item["action"] for item in contexts["resource_graph"]["items"]}
    assert {
        "resource_graph.toggle_link_mode",
        "library.preview_selected",
        "resource.add_to_board",
        "group.resource.references",
        "resource_graph.close",
        "group.resource_graph.manage",
        "group.resource_graph.view",
        "group.resource_graph.spatial",
    } <= resource_root
    assert set(actions["group.resource_graph.spatial"]["children"]) == {
        "resource_graph.toggle_cursor_navigation",
        "resource_graph.adjust_zoom",
    }
    assert set(actions["group.resource_graph.view"]["children"]) == {
        "resource_graph.fit_all",
        "resource_graph.focus_selected",
        "resource_graph.toggle_thumbnails",
        "resource_graph.scope_global",
        "resource_graph.scope_local",
        "resource_graph.hops_1",
        "resource_graph.hops_2",
        "resource_graph.hops_3",
    }
    assert {"resource_graph.undo", "resource_graph.redo", "library.rename_selected", "resource_graph.reset_layout"} <= set(
        actions["group.resource_graph.manage"]["children"]
    )
    notes_root = {item["action"] for item in contexts["notes_graph"]["items"]}
    assert "group.notes_graph.history" in notes_root
    assert "group.notes_graph.spatial" in notes_root
    assert set(actions["group.notes_graph.spatial"]["children"]) == {"notes.toggle_cursor_navigation", "notes.graph.adjust_zoom"}
    assert set(actions["group.notes_graph.history"]["children"]) == {"notes.graph.undo", "notes.graph.redo"}


def test_graph_actions_are_typed_and_routed() -> None:
    ids = read("scripts/interaction/app_action_id.gd")
    router = read("scripts/interaction/handlers/resource_graph_action_handler.gd") + read("scripts/interaction/handlers/notes_action_handler.gd")
    required = [
        "RESOURCE_GRAPH_UNDO",
        "RESOURCE_GRAPH_REDO",
        "RESOURCE_GRAPH_SCOPE_GLOBAL",
        "RESOURCE_GRAPH_SCOPE_LOCAL",
        "RESOURCE_GRAPH_HOPS_1",
        "RESOURCE_GRAPH_HOPS_2",
        "RESOURCE_GRAPH_HOPS_3",
        "NOTES_GRAPH_UNDO",
        "NOTES_GRAPH_REDO",
    ]
    for constant in required:
        assert f"const {constant}:" in ids
        assert f"AppActionId.{constant}" in router


def test_hub_library_pie_can_open_notes_graph() -> None:
    _, contexts = pie_payloads()
    root = {item["action"] for item in contexts["hub_library"]["items"]}
    assert "notes.show_graph" in root


def test_library_preview_sequence_is_reusable_and_library_scoped() -> None:
    sequence = read("scripts/interaction/resource_preview_sequence.gd")
    preview = read("scripts/ui/asset_preview_overlay.gd")
    hub = read("scripts/ui/hub_screen.gd")
    board = read("scripts/ui/board_screen.gd")
    assert "class_name ResourcePreviewSequence" in sequence
    assert "func move(delta: int) -> String:" in sequence
    assert "func open_asset_with_sequence" in preview
    assert "func action_resource_previous() -> bool:" in preview
    assert "func action_resource_next() -> bool:" in preview
    assert "_library_preview_sequence" in hub
    assert "_library_preview_sequence" in board
    assert "_resource_graph.is_open()" in hub and "return PackedStringArray()" in hub
    assert "_resource_graph.is_open()" in board and "return PackedStringArray()" in board


def test_board_side_libraries_have_selection_clear_filters_and_cursor_scroll() -> None:
    actions, contexts = pie_payloads()
    board = read("scripts/ui/board_screen.gd")
    asset_view = read("scripts/ui/asset_library_view.gd")
    modules = read("scripts/ui/module_picker_panel.gd")
    resource_root = {item["action"] for item in contexts["board_library"]["items"]}
    assert {"group.board_library.resource", "group.library.filters", "board.library.toggle_cursor_navigation"} <= resource_root
    assert "library.clear_selection" in actions["group.board_library.resource"]["children"]
    assert "func action_reset_filters() -> bool:" in asset_view
    assert "CursorSpatialNavigation.new()" in asset_view
    assert "func clear_interaction_selection() -> bool:" in asset_view
    module_root = {item["action"] for item in contexts["board_modules"]["items"]}
    assert {"modules.clear_selection", "board.modules.toggle_cursor_navigation"} <= module_root
    assert "CursorSpatialNavigation.new()" in modules
    assert "func clear_interaction_selection() -> bool:" in modules
    assert "func action_clear_board_selection() -> bool:" in board


def test_spatial_board_placement_supports_stay_or_return() -> None:
    actions, contexts = pie_payloads()
    board = read("scripts/ui/board_screen.gd")
    assert "group.spatial.board" in {item["action"] for item in contexts["spatial_library"]["items"]}
    assert set(actions["group.spatial.board"]["children"]) == {"resource.add_to_board", "resource.add_to_board_and_return"}
    assert "func action_add_current_resource_to_board_and_return" in board
    assert "_spatial_library.close_library()" in board


def test_clipboard_history_is_snapshot_safe_and_uses_single_flavor_precedence() -> None:
    service = read("scripts/interaction/clipboard_service.gd")
    entry = read("scripts/interaction/clipboard_history_entry.gd")
    board = read("scripts/ui/board_screen.gd")
    assert "if current_text.begins_with(INTERNAL_MARKER_PREFIX):" in service
    image_pos = service.index("if has_image():")
    text_pos = service.index("if not current_text.is_empty():")
    assert image_pos < text_pos
    assert "result.append(entry.duplicate_entry())" in service
    assert "func duplicate_entry() -> ClipboardHistoryEntry:" in entry
    assert "_paste_image_payload_at(entry.image, world_position)" in board
    assert "_paste_text_payload_at(entry.text, world_position)" in board


def test_resource_rename_is_a_reused_cross_surface_controller() -> None:
    controller = read("scripts/interaction/resource_rename_controller.gd")
    router = read("scripts/interaction/handlers/library_action_handler.gd")
    hub = read("scripts/ui/hub_screen.gd")
    board = read("scripts/ui/board_screen.gd")
    spatial = read("scripts/ui/spatial_resource_library_overlay.gd")
    assert "class_name ResourceRenameController" in controller
    assert "_note_repository.rename_note" in controller
    assert "_library.rename_asset" in controller
    assert "action_rename_interaction_resource" in router
    assert "func action_rename_interaction_resource" in hub
    assert "func action_rename_interaction_resource" in board
    assert "ResourceRenameController.new()" in spatial
