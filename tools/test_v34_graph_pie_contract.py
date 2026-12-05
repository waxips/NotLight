import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(relative: str) -> str:
    return (ROOT / relative).read_text(encoding="utf-8")


def payloads():
    actions = json.loads(read("config/pie/actions.json"))["actions"]
    contexts = json.loads(read("config/pie/contexts.json"))["contexts"]
    return {item["id"]: item for item in actions}, {item["surface"]: item for item in contexts}


def test_notes_graph_is_a_first_class_pie_surface() -> None:
    interaction = read("scripts/interaction/interaction_context.gd")
    catalog = read("scripts/interaction/app_action_catalog.gd")
    hub = read("scripts/ui/hub_screen.gd")
    board = read("scripts/ui/board_screen.gd")
    actions, contexts = payloads()
    assert "NOTES_GRAPH" in interaction
    assert 'return &"notes_graph"' in catalog
    assert "InteractionContext.Surface.NOTES_GRAPH if context.notes_graph_active" in hub
    assert "InteractionContext.Surface.NOTES_GRAPH if context.notes_graph_active" in board
    root = {item["action"] for item in contexts["notes_graph"]["items"]}
    assert {
        "notes.create",
        "group.notes_graph.note",
        "notes.toggle_link_mode",
        "notes.close",
        "group.notes_graph.view",
        "notes.show_browser",
        "group.notes_graph.spatial",
    } <= root
    spatial = set(actions["group.notes_graph.spatial"]["children"])
    assert {"notes.toggle_cursor_navigation", "notes.graph.adjust_zoom"} == spatial
    note_actions = set(actions["group.notes_graph.note"]["children"])
    assert {"notes.show_preview", "notes.show_hybrid", "notes.show_source", "resource.add_to_board"} == note_actions
    view = set(actions["group.notes_graph.view"]["children"])
    assert {
        "notes.graph.fit_all",
        "notes.graph.focus_selected",
        "notes.graph.reset_layout",
        "notes.graph.scope_global",
        "notes.graph.scope_local",
        "notes.graph.hops_1",
        "notes.graph.hops_2",
        "notes.graph.hops_3",
    } == view


def test_resource_graph_pie_covers_node_and_space_actions() -> None:
    actions, contexts = payloads()
    root = {item["action"] for item in contexts["resource_graph"]["items"]}
    assert {
        "resource_graph.toggle_link_mode",
        "library.preview_selected",
        "group.resource.references",
        "resource_graph.close",
        "group.resource_graph.manage",
        "group.resource_graph.view",
        "group.resource_graph.spatial",
    } <= root
    spatial = set(actions["group.resource_graph.spatial"]["children"])
    assert {"resource_graph.toggle_cursor_navigation", "resource_graph.adjust_zoom"} == spatial
    view = set(actions["group.resource_graph.view"]["children"])
    assert {
        "resource_graph.fit_all",
        "resource_graph.focus_selected",
        "resource_graph.toggle_thumbnails",
        "resource_graph.scope_global",
        "resource_graph.scope_local",
        "resource_graph.hops_1",
        "resource_graph.hops_2",
        "resource_graph.hops_3",
    } == view
    manage = set(actions["group.resource_graph.manage"]["children"])
    assert {
        "library.rename_selected",
        "resource_graph.undo",
        "resource_graph.redo",
        "resource_graph.reset_layout",
    } == manage


def test_every_new_graph_pie_action_has_typed_dispatch_and_surface_handler() -> None:
    ids = read("scripts/interaction/app_action_id.gd")
    resource_router = read("scripts/interaction/handlers/resource_graph_action_handler.gd")
    notes_router = read("scripts/interaction/handlers/notes_action_handler.gd")
    resource = read("scripts/ui/resource_graph_overlay.gd")
    notes = read("scripts/notes/note_workspace_overlay.gd")
    required_resource = {
        "RESOURCE_GRAPH_FIT_ALL": "action_fit_all",
        "RESOURCE_GRAPH_FOCUS_SELECTED": "action_focus_selected",
        "RESOURCE_GRAPH_RESET_LAYOUT": "action_reset_layout",
    }
    required_notes = {
        "NOTES_GRAPH_FIT_ALL": "action_graph_fit_all",
        "NOTES_GRAPH_FOCUS_SELECTED": "action_graph_focus_selected",
        "NOTES_GRAPH_RESET_LAYOUT": "action_graph_reset_layout",
        "NOTES_GRAPH_SCOPE_GLOBAL": "action_graph_scope_global",
        "NOTES_GRAPH_SCOPE_LOCAL": "action_graph_scope_local",
        "NOTES_GRAPH_HOPS_1": "action_graph_set_hops",
        "NOTES_GRAPH_HOPS_2": "action_graph_set_hops",
        "NOTES_GRAPH_HOPS_3": "action_graph_set_hops",
    }
    for constant, method in required_resource.items():
        assert f"const {constant}:" in ids
        assert f"AppActionId.{constant}" in resource_router
        assert f"func {method}(" in resource
    for constant, method in required_notes.items():
        assert f"const {constant}:" in ids
        assert f"AppActionId.{constant}" in notes_router
        assert f"func {method}(" in notes


def test_board_notes_graph_can_place_selected_note_through_common_resource_action() -> None:
    board = read("scripts/ui/board_screen.gd")
    actions, contexts = payloads()
    note_group = set(actions["group.notes_graph.note"]["children"])
    assert "resource.add_to_board" in note_group
    assert "func _apply_notes_board_context(context: InteractionContext)" in board
    assert "context.can_add_selected_resource_to_board = not context.selected_resource_id.is_empty()" in board
    assert actions["resource.add_to_board"]["availability"] == "resource_can_add_to_board"


def test_graph_pie_strings_are_canonical_russian() -> None:
    strings = json.loads(read("localization/core/ru.json"))["strings"]
    required = {
        "pie.action.graph_fit_all",
        "pie.action.graph_focus_selected",
        "pie.action.graph_reset_layout",
        "pie.action.graph_scope_global",
        "pie.action.graph_scope_local",
        "pie.action.graph_depth_1",
        "pie.action.graph_depth_2",
        "pie.action.graph_depth_3",
        "pie.group.graph_view",
        "pie.group.note_actions",
    }
    assert required <= set(strings)
    assert all(str(strings[key]).strip() for key in required)


def test_link_action_prearms_current_hovered_or_selected_node() -> None:
    canvas = read("scripts/notes/notes_graph_canvas.gd")
    resource = read("scripts/ui/resource_graph_overlay.gd")
    notes = read("scripts/notes/note_workspace_overlay.gd")
    assert "func start_link_from_node(node_id: String) -> bool:" in canvas
    assert "_link_source_index = index" in canvas
    assert "_canvas.start_link_from_node(source_id)" in resource
    assert "_graph.start_link_from_node(source_id)" in notes
