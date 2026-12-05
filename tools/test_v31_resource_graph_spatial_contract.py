import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(relative: str) -> str:
    return (ROOT / relative).read_text(encoding="utf-8")


def test_cursor_spatial_navigation_is_one_shared_motor_primitive() -> None:
    primitive = read("scripts/interaction/cursor_spatial_navigation.gd")
    spatial = read("scripts/ui/spatial_resource_library_overlay.gd")
    graph = read("scripts/notes/notes_graph_canvas.gd")
    assert "class_name CursorSpatialNavigation" in primitive
    assert "axis_mask" in primitive
    assert "deadzone_ratio" in primitive
    assert "func displacement(" in primitive
    assert "CursorSpatialNavigation.new()" in spatial
    assert "CursorSpatialNavigation.new()" in graph
    assert "configure(Vector2(0.0, 1.0)" in spatial
    assert "configure(Vector2.ONE" in graph
    assert "action_toggle_cursor_navigation" in spatial
    assert "toggle_cursor_navigation" in graph


def test_resource_graph_relations_are_not_board_connectors() -> None:
    store = read("scripts/assets/resource_relation_store.gd")
    service = read("scripts/assets/asset_library_service.gd")
    overlay = read("scripts/ui/resource_graph_overlay.gd")
    combined = "\n".join((store, service, overlay)).lower()
    assert "class_name ResourceRelationStore" in store
    assert "resource_relations.json" in store
    assert "source_id" in store and "target_id" in store
    assert "hash_sha256" not in store
    assert "connectorstore" not in combined
    assert "board_connector" not in combined
    assert "connector_store" not in combined


def test_resource_graph_uses_dense_shared_canvas_and_persisted_positions() -> None:
    model = read("scripts/notes/notes_graph_model.gd")
    limits = read("scripts/core/dense_graph_limits.gd")
    canvas = read("scripts/notes/notes_graph_canvas.gd")
    overlay = read("scripts/ui/resource_graph_overlay.gd")
    store = read("scripts/assets/resource_relation_store.gd")
    layout = read("scripts/assets/resource_graph_layout_store.gd")
    assert "DenseGraphLimits.MAX_NODES" in model
    assert "DenseGraphLimits.MAX_EDGES" in model
    assert "const MAX_NODES: int = 20000" in limits
    assert "const MAX_EDGES: int = 120000" in limits
    assert "set_external_snapshot" in canvas
    assert "NotesGraphCanvas.new()" in overlay
    assert "node_position_changed" in canvas
    assert "set_resource_graph_position" in overlay
    assert '"positions"' not in store
    assert "class_name ResourceGraphLayoutStore" in layout
    assert '"positions"' in layout
    assert "position_snapshot" in layout
    assert "Control.new()" not in overlay


def test_resource_deletion_reconciles_edges_and_layout_state() -> None:
    service = read("scripts/assets/asset_library_service.gd")
    store = read("scripts/assets/resource_relation_store.gd")
    layout = read("scripts/assets/resource_graph_layout_store.gd")
    delete_assets = service.split("func delete_assets(", 1)[1].split("\n\nfunc ", 1)[0]
    delete_asset = service.split("func delete_asset(", 1)[1].split("\n\nfunc ", 1)[0]
    cleanup_unused = service.split("func cleanup_unused()", 1)[1].split("\n\nfunc ", 1)[0]
    assert "_reconcile_resource_relations()" in delete_assets
    assert "_reconcile_resource_relations()" in delete_asset
    assert "_reconcile_resource_relations()" in cleanup_unused
    assert "valid_resource_ids.has(source_id)" in store
    assert "valid_resource_ids.has(target_id)" in store
    assert "valid_resource_ids.has(resource_id)" in layout


def test_resource_graph_snapshot_uses_logical_assets_including_notes() -> None:
    service = read("scripts/assets/asset_library_service.gd")
    block = service.split("func resource_relation_snapshot()", 1)[1].split("\n\nfunc ", 1)[0]
    assert "catalog.list_assets_readonly()" in block
    assert '"id": asset_id' in block
    assert '"kind": int(asset.get("kind", AssetKinds.OTHER))' in block
    assert "DenseGraphLimits.MAX_NODES" in block
    assert "DenseGraphLimits.MAX_EDGES" in block
    # Resource Graph deliberately includes Notes; there must be no NOTE exclusion.
    assert "AssetKinds.NOTE" not in block


def test_resource_graph_and_spatial_navigation_are_data_driven_pie_contexts() -> None:
    actions = json.loads(read("config/pie/actions.json"))["actions"]
    contexts = json.loads(read("config/pie/contexts.json"))["contexts"]
    action_ids = {item["id"] for item in actions}
    context_map = {item["surface"]: item for item in contexts}
    assert "resource_graph" in context_map
    assert "resource_graph.toggle_cursor_navigation" in action_ids
    assert "spatial.toggle_cursor_navigation" in action_ids
    assert "library.copy_markdown_reference" in action_ids
    spatial_actions = {item["action"] for item in context_map["spatial_library"]["items"]}
    graph_actions = {item["action"] for item in context_map["resource_graph"]["items"]}
    assert "spatial.toggle_cursor_navigation" in spatial_actions
    assert "group.resource_graph.spatial" in graph_actions
    graph_spatial = next(item for item in actions if item["id"] == "group.resource_graph.spatial")
    assert {"resource_graph.toggle_cursor_navigation", "resource_graph.adjust_zoom"} == set(graph_spatial["children"])
    assert "resource_graph.toggle_link_mode" in graph_actions
    assert "group.resource_graph.view" in graph_actions
    graph_view = next(item for item in actions if item["id"] == "group.resource_graph.view")
    graph_manage = next(item for item in actions if item["id"] == "group.resource_graph.manage")
    assert {
        "resource_graph.fit_all",
        "resource_graph.focus_selected",
        "resource_graph.toggle_thumbnails",
    } <= set(graph_view["children"])
    assert "resource_graph.reset_layout" in set(graph_manage["children"])
    assert "group.resource.references" in spatial_actions
    assert "group.resource.references" in graph_actions


def test_markdown_reference_reuses_note_embed_format_and_central_clipboard() -> None:
    formatter = read("scripts/interaction/resource_reference_formatter.gd")
    clipboard = read("scripts/interaction/clipboard_service.gd")
    router = read("scripts/interaction/handlers/library_action_handler.gd")
    board = read("scripts/ui/board_screen.gd")
    assert "NoteResourceEmbed.syntax_for_hash" in formatter
    assert "class_name ClipboardService" in clipboard
    assert "ResourceReferenceFormatter.markdown_embed" in router
    assert "ClipboardService.copy_text" in router
    assert "_populate_resource_identity(context, _asset_id_for_board_entity" in board


def test_new_runtime_strings_are_canonical_russian_keys() -> None:
    payload = json.loads(read("localization/core/ru.json"))["strings"]
    required = {
        "resource_graph.open",
        "resource_graph.title",
        "resource_graph.hint",
        "resource_graph.empty_title",
        "spatial_navigation.enable",
        "spatial_navigation.freeze",
        "spatial_navigation.toggle",
        "pie.action.copy_markdown_reference",
        "pie.feedback.markdown_reference_copied",
        "pie.group.resource_reference",
    }
    assert required <= set(payload)
    assert all(payload[key].strip() for key in required)


def test_resource_graph_reset_layout_persists_as_one_atomic_batch() -> None:
    canvas = read("scripts/notes/notes_graph_canvas.gd")
    overlay = read("scripts/ui/resource_graph_overlay.gd")
    service = read("scripts/assets/asset_library_service.gd")
    layout = read("scripts/assets/resource_graph_layout_store.gd")
    assert "signal layout_positions_changed(positions: Dictionary)" in canvas
    assert "layout_positions_changed.emit(_positions.duplicate(true))" in canvas
    assert "layout_positions_changed.connect(_on_layout_positions_changed)" in overlay
    assert "set_resource_graph_positions(positions)" in overlay
    assert "func set_resource_graph_positions(positions: Dictionary) -> bool:" in service
    assert "func set_positions_batch(positions: Dictionary) -> bool:" in layout
    batch = layout.split("func set_positions_batch(", 1)[1].split("\n\nfunc ", 1)[0]
    assert batch.count("_save()") == 1
