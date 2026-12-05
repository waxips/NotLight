import json
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(relative: str) -> str:
    return (ROOT / relative).read_text(encoding="utf-8")


def json_read(relative: str):
    return json.loads(read(relative))


def function_body(source: str, name: str) -> str:
    marker = f"func {name}"
    assert marker in source
    tail = source.split(marker, 1)[1]
    return tail.split("\nfunc ", 1)[0]


def test_notes_graph_semantic_navigation_can_open_from_hidden_library_context() -> None:
    workspace = read("scripts/notes/note_workspace_overlay.gd")
    body = function_body(workspace, "action_show_graph() -> bool:")
    assert "if repository == null:" in body
    assert "open_graph(_current_note_id)" in body
    assert "if not visible" not in body

    contexts = {item["surface"]: item for item in json_read("config/pie/contexts.json")["contexts"]}
    hub_library = {item["action"] for item in contexts["hub_library"]["items"]}
    assert "notes.show_graph" in hub_library


def test_link_mode_owns_space_without_target_and_can_exit_cleanly() -> None:
    canvas = read("scripts/notes/notes_graph_canvas.gd")
    key_body = function_body(canvas, "_handle_key(event: InputEventKey) -> void:")
    assert "if _link_mode_enabled and _link_decision_pie != null:" in key_body
    gestures = json_read("config/interaction/gestures.json")
    assert gestures["binary_decision"]["trigger_physical_key"] == "Space"
    assert "gesture_bindings.matches_decision_trigger(event)" in key_body
    assert "var confirmation_ready: bool = is_link_confirmation_ready()" in key_body
    assert "set_choice_availability(confirmation_ready, true)" in key_body
    assert "not event.pressed and not confirmation_ready and _link_mode_enabled" in key_body
    assert "set_link_mode_enabled(false)" in key_body

    cancel_body = function_body(canvas, "_cancel_link_gesture() -> void:")
    assert "set_link_mode_enabled(false)" in cancel_body
    assert "elif event.keycode == KEY_ESCAPE:" in key_body


def test_graph_scope_and_depth_pie_suppress_noop_duplicate_choices() -> None:
    context = read("scripts/interaction/interaction_context.gd")
    catalog = read("scripts/interaction/app_action_catalog.gd")
    assert "var graph_local_scope_active: bool = false" in context
    assert "var graph_local_hops: int = 0" in context
    assert "return context.graph_local_scope_active" in catalog
    assert "return not context.graph_local_scope_active" in catalog
    assert "context.graph_local_hops != 1" in catalog
    assert "context.graph_local_hops != 2" in catalog
    assert "context.graph_local_hops != 3" in catalog

    actions = {item["id"]: item for item in json_read("config/pie/actions.json")["actions"]}
    assert actions["resource_graph.hops_1"]["availability"] == "graph_local_depth_1"
    assert actions["resource_graph.hops_2"]["availability"] == "graph_local_depth_2"
    assert actions["resource_graph.hops_3"]["availability"] == "graph_local_depth_3"
    assert actions["notes.graph.hops_1"]["availability"] == "graph_local_depth_1"
    assert actions["notes.graph.hops_2"]["availability"] == "graph_local_depth_2"
    assert actions["notes.graph.hops_3"]["availability"] == "graph_local_depth_3"


def test_resource_graph_view_and_manage_families_are_semantically_split() -> None:
    actions = {item["id"]: item for item in json_read("config/pie/actions.json")["actions"]}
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
    assert set(actions["group.resource_graph.manage"]["children"]) == {
        "library.rename_selected",
        "resource_graph.undo",
        "resource_graph.redo",
        "resource_graph.reset_layout",
    }
    ru = json_read("localization/core/ru.json")["strings"]
    assert ru["pie.action.graph_fit_all"] == "Уместить в экран"
    assert ru["pie.group.graph_manage"] == "Управление"


def test_pie_roots_and_subpies_have_no_exact_duplicate_russian_labels() -> None:
    actions_payload = json_read("config/pie/actions.json")["actions"]
    contexts = json_read("config/pie/contexts.json")["contexts"]
    ru = json_read("localization/core/ru.json")["strings"]
    actions = {item["id"]: item for item in actions_payload}

    def assert_unique(action_ids, owner: str) -> None:
        by_label = defaultdict(list)
        for action_id in action_ids:
            action = actions[action_id]
            label_key = action.get("label_key", "")
            label = ru.get(label_key, label_key)
            by_label[label].append(action_id)
        duplicates = {label: ids for label, ids in by_label.items() if len(ids) > 1}
        assert not duplicates, f"{owner}: duplicate visible labels {duplicates}"

    for action in actions_payload:
        if "children" in action:
            assert_unique(action["children"], action["id"])
    for context in contexts:
        assert_unique([item["action"] for item in context["items"]], context["surface"])


def test_large_text_layout_uses_prefix_widths_and_codepoints() -> None:
    layout = read("scripts/core/text_layout_utils.gd")
    assert "_build_paragraph_width_prefix" in layout
    assert "_range_width_from_prefix" in layout
    assert "_estimated_codepoint_width" in layout
    assert "paragraph.unicode_at(local_index)" in layout
    wrap_body = function_body(layout, "_wrap_paragraph_ranges(")
    assert "var width_prefix: PackedFloat32Array" in wrap_body
    assert "_range_width_from_prefix(width_prefix" in wrap_body


def test_large_plain_text_edit_and_transient_drag_have_fast_paths() -> None:
    store = read("scripts/core/text_block_store.gd")
    board = read("scripts/board/native_board_view.gd")
    assert "func _is_uniform_full_text_run" in store
    set_text = function_body(store, "set_text(entity_id: int, value: String) -> bool:")
    assert "_is_uniform_full_text_run(previous_text, previous_runs)" in set_text
    assert "normalized_value.length()" in set_text
    assert "unicode_at" in store

    assert "var _transient_text_layout_cache: Dictionary = {}" in board
    assert "func _get_cached_rich_text_screen_layout(" in board
    assert "func _shift_rich_text_screen_layout(" in board
    changed = function_body(board, "_on_text_editor_text_changed() -> void:")
    code_lines = [line.strip() for line in changed.splitlines() if not line.strip().startswith("#")]
    assert "_update_text_editor_style()" not in code_lines


def test_video_thumbnail_and_metadata_open_paths_are_nonblocking() -> None:
    service = read("scripts/media/video_media_service.gd")
    thumbnail = function_body(service, "get_thumbnail(asset_id: String) -> Texture2D:")
    assert "request_thumbnail(clean_id)" in thumbnail
    assert "_generate_thumbnail" not in thumbnail
    assert "OS.execute" not in thumbnail
    assert "func get_cached_metadata(asset_id: String) -> Dictionary:" in service
    assert "func request_metadata(asset_id: String, force_refresh: bool = false) -> bool:" in service
    assert "OS.create_process" in service

    overlay = read("scripts/ui/video_player_overlay.gd")
    board_player = read("scripts/ui/video_board_player.gd")
    preview = read("scripts/ui/asset_preview_overlay.gd")
    assert "get_cached_metadata(asset_id)" in overlay
    assert "playback_plan(asset_id, metadata)" in overlay
    assert "ensure_asset(asset_id)" not in function_body(overlay, 'open_asset(new_asset_id: String, new_display_name: String = "") -> void:')
    assert "get_cached_metadata(asset_id)" in board_player
    assert "playback_plan(asset_id, metadata)" in board_player
    assert "ensure_asset(asset_id)" not in function_body(board_player, "configure(")
    assert "playback_plan(asset_id, metadata)" in preview
    assert "call_deferred(\"_start_video_preview_playback\", generation)" in preview


def test_heavy_video_playback_has_prebuffer_and_compatibility_fallback() -> None:
    service = read("scripts/media/video_media_service.gd")
    assert "func create_playback_stream(path: String) -> VideoStream:" in service
    assert "func playback_warmup_seconds(metadata: Dictionary) -> float:" in service
    assert "func needs_playback_compatibility_variant(metadata: Dictionary) -> bool:" in service
    assert "func request_playback_compatibility_variant(asset_id: String, metadata: Dictionary) -> bool:" in service
    assert 'enqueue_optimization(clean_id, "playback")' in service
    assert 'elif profile == "playback":' in service
    assert 'max_height = 1080' in service
    assert '"-pix_fmt", "yuv420p"' in service
    assert '"-tune", "fastdecode"' in service
    assert '"-profile:v", "main"' in service
    assert '"-level:v", "4.1"' in service
    assert '"fps=30"' in service
    assert "func playback_plan(asset_id: String, metadata: Dictionary = {}) -> Dictionary:" in service
    plan = function_body(service, "playback_plan(asset_id: String, metadata: Dictionary = {}) -> Dictionary:")
    assert 'return {"ready": false, "reason": "metadata", "path": ""}' in plan
    assert 'return {"ready": false, "reason": "compatibility", "path": ""}' in plan

    overlay = read("scripts/ui/video_player_overlay.gd")
    board = read("scripts/ui/video_board_player.gd")
    preview = read("scripts/ui/asset_preview_overlay.gd")
    for source in (overlay, board, preview):
        assert "playback_warmup_seconds" in source
        assert "await get_tree().create_timer(delay).timeout" in source
    assert "playback_plan(asset_id, metadata)" in overlay
    assert "playback_plan(asset_id, metadata)" in board
    assert "playback_plan(asset_id, metadata)" in preview
    assert "create_playback_stream(path)" in overlay
    assert "create_playback_stream(path)" in board
    assert "create_playback_stream(path)" in preview


def test_video_playback_policy_avoids_parallel_4k_decode_and_transcode() -> None:
    service = read("scripts/media/video_media_service.gd")
    plan = function_body(service, "playback_plan(asset_id: String, metadata: Dictionary = {}) -> Dictionary:")
    assert 'reason": "metadata"' in plan
    assert 'reason": "compatibility"' in plan
    assert "request_playback_compatibility_variant(clean_id, effective_metadata)" in plan

    start_next = function_body(service, "_start_next() -> void:")
    assert "get_cached_metadata(_active_asset_id)" in start_next
    assert "get_metadata(_active_asset_id, true)" not in start_next

    overlay = read("scripts/ui/video_player_overlay.gd")
    completed = function_body(overlay, "_on_optimization_completed(changed_asset_id: String, _optimized_path: String, saved_bytes: int) -> void:")
    assert "request_metadata(asset_id, true)" in completed
    assert "get_metadata(asset_id, true)" not in completed

    note_embed = read("scripts/notes/note_resource_embed_block.gd")
    ensure_video = function_body(note_embed, "_ensure_video_stream() -> bool:")
    assert "_video_media.playback_plan(_asset_id)" in ensure_video
    assert "_video_media.create_playback_stream(path)" in ensure_video
    assert 'ClassDB.instantiate("FFmpegVideoStream")' not in ensure_video
