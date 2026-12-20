from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(relative: str) -> str:
    return (ROOT / relative).read_text(encoding="utf-8")


def test_hub_and_board_screens_are_retained_and_board_is_prewarmed() -> None:
    app = read("scripts/app/app_root.gd")
    board = read("scripts/ui/board_screen.gd")
    assert "var _hub_screen: HubScreen" in app
    assert "var _board_screen: BoardScreen" in app
    assert 'call_deferred("_prewarm_board_screen")' in app
    assert "Node.PROCESS_MODE_DISABLED" in app
    assert "func _activate_screen(next_screen: Control) -> void:" in app
    assert "_current_screen.queue_free()" not in app
    assert "session.board_opened.connect(_on_session_board_opened)" in board
    assert "func prepare_for_activation() -> void:" in board


def test_note_preview_can_materialize_large_notes_progressively() -> None:
    preview = read("scripts/notes/note_preview_editor.gd")
    workspace = read("scripts/notes/note_workspace_overlay.gd")
    assert "PROGRESSIVE_REBUILD_BUDGET_USEC" in preview
    assert "func set_markdown_progressive" in preview
    assert "Time.get_ticks_usec()" in preview
    assert "PROGRESSIVE_MAX_BLOCKS_PER_FRAME" in preview
    assert "_preview.set_markdown_progressive(content, false)" in workspace
    assert 'call_deferred("_finish_note_open_chrome"' in workspace
    assert 'call_deferred("_apply_cached_note_open"' in workspace


def test_history_hold_is_a_borderless_latching_time_layer() -> None:
    overlay = read("scripts/ui/command_history_overlay.gd")
    assert "TIMELINE_Y_RATIO" in overlay
    assert "_draw_time_backdrop" in overlay
    assert "_draw_time_flow_particles" in overlay
    assert "_draw_now_anchor" in overlay
    assert "history.overlay.now" in overlay
    assert "history.overlay.inspect" in overlay
    assert "history.overlay.hint_latched" in overlay
    assert "KEY_LEFT or key_event.keycode == KEY_UP" in overlay
    assert "RenderingServer.CANVAS_ITEM_Z_MAX - 1" in overlay
    assert "draw_style_box" not in overlay
    assert "PanelContainer" not in overlay
    release_block = overlay.split("if not key_event.pressed and _is_direction_key", 1)[1].split("return true", 1)[0]
    assert "_latched = true" in release_block
    assert "_commit_selected()" not in release_block


def test_hand_is_not_privileged_on_board_pie_root() -> None:
    import json
    actions = {item["id"]: item for item in json.loads(read("config/pie/actions.json"))["actions"]}
    contexts = {item["surface"]: item for item in json.loads(read("config/pie/contexts.json"))["contexts"]}
    board_items = {item["action"]: int(item["slot"]) for item in contexts["board"]["items"]}
    assert board_items["board.tool_text"] == 1
    assert board_items["board.tool_select"] == 2
    assert "board.tool_hand" not in board_items
    assert "board.tool_hand" in actions["group.board.tools"]["children"]


def test_video_service_classifies_4k_and_codec_complexity() -> None:
    media = read("scripts/media/video_media_service.gd")
    overlay = read("scripts/ui/video_player_overlay.gd")
    assert "enum PlaybackComplexity" in media
    assert "width >= 3840 or height >= 2160" in media
    assert 'codec in ["hevc", "h265", "av1", "vp9"]' in media
    assert 'pixel_format.contains("10")' in media
    assert "playback_compatibility_hint_key" in overlay
    assert "video.playback.optimize_recommended" in overlay


def test_retained_hub_defers_hidden_catalog_materialization() -> None:
    hub = read("scripts/ui/hub_screen.gd")
    assets = read("scripts/ui/asset_library_view.gd")
    modules = read("scripts/ui/module_library_view.gd")
    assert "var _boards_refresh_pending: bool = false" in hub
    assert "repository.boards_changed.connect(_on_boards_changed)" in hub
    assert "if not is_visible_in_tree() or _section != SECTION_BOARDS:\n\t\t_boards_refresh_pending = true" in hub
    assert "func resume_deferred_refresh() -> void:" in assets
    assert "var _refresh_pending: bool = false" in assets
    assert "if not is_visible_in_tree():\n\t\t_refresh_pending = true" in assets
    assert "func resume_deferred_refresh() -> void:" in modules
    assert "if not is_visible_in_tree():\n\t\t_refresh_pending = true" in modules
