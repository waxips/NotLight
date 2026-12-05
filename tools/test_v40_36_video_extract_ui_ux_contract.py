from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(relative: str) -> str:
    return (ROOT / relative).read_text(encoding="utf-8")


def test_feed_side_actions_keep_hi_res_artwork_inside_safe_compact_targets() -> None:
    feed = read("scripts/ui/video_feed_overlay.gd")
    assert "const SIDE_ACTION_HIT_SIZE: float = 44.0" in feed
    assert "const SIDE_ACTION_ICON_SIZE: float = 25.0" in feed
    assert "const SIDE_ACTION_RIGHT_INSET: float = 22.0" in feed
    assert "button.clip_contents = true" in feed
    assert "icon_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)" in feed
    assert "icon_view.pivot_offset = Vector2(icon_extent, icon_extent)" in feed
    assert "func _layout_side_actions() -> void:" in feed
    assert "_side_actions.offset_right = -safe_right" in feed
    assert 'tween_property(_side_actions, "modulate:a", 0.0, 0.18)' in feed
    for icon in ("heart.svg", "heart_filled.svg", "share.svg", "extract.svg"):
        svg = read(f"assets/icons/{icon}")
        assert 'width="96"' in svg and 'height="96"' in svg


def test_extract_and_notes_media_chrome_use_shared_notlight_light_surface_styles() -> None:
    theme = read("scripts/ui/notlight_theme.gd")
    editor = read("scripts/ui/video_extract_editor.gd")
    note = read("scripts/notes/note_resource_embed_block.gd")
    preview = read("scripts/ui/asset_preview_overlay.gd")
    for variation in ("MediaIconButton", "MediaPrimaryIconButton", "MediaTransportPanel", "MediaScrubPill"):
        assert variation in theme
    assert '_play_button.theme_type_variation = "MediaPrimaryIconButton"' in editor
    assert '_motor_position_button.theme_type_variation = "MediaIconButton"' in editor
    assert '_transport_panel.theme_type_variation = "MediaTransportPanel"' in editor
    assert '_scrub_badge_panel.theme_type_variation = "MediaScrubPill"' in editor
    assert 'transport_panel.theme_type_variation = "MediaTransportPanel"' in note
    assert '_video_play_button.theme_type_variation = "MediaPrimaryIconButton"' in note
    assert '_video_extract_menu.theme_type_variation = "MediaIconButton"' in note
    assert 'button.theme_type_variation = "MediaIconButton"' in note
    assert 'button.size_flags_vertical = Control.SIZE_SHRINK_CENTER' in note
    assert 'func _set_play_button_state(button: Button, playing: bool) -> void:' in note
    assert '_video_play_button.text = "▶"' not in note
    assert '_audio_play_button.text = "▶"' not in note
    assert "_video_extract_menu = null" in note
    assert '_transport_panel.theme_type_variation = "MediaTransportPanel"' in preview
    assert '_play_button.theme_type_variation = "MediaPrimaryIconButton"' in preview
    assert '_extract_frame_button.theme_type_variation = "MediaIconButton"' in preview


def test_clip_timeline_is_not_a_default_gray_slider_and_has_editor_affordances() -> None:
    control = read("scripts/ui/video_extract_range_control.gd")
    assert "const TRACK_HEIGHT: float = 18.0" in control
    assert "const HANDLE_HEIGHT: float = 42.0" in control
    assert "NotLightTheme.semantic_color(\"surface_alt\")" in control
    assert "NotLightTheme.semantic_color(\"accent\")" in control
    assert "_draw_trim_handle(start_x" in control
    assert "_draw_trim_handle(end_x" in control
    assert "_hover_handle" in control
    assert "Control.CURSOR_HSIZE" in control
    assert "playhead_requested.emit(_playhead_seconds)" in control


def test_board_selected_video_exposes_extract_to_the_existing_media_pie() -> None:
    board = read("scripts/ui/board_screen.gd")
    actions = read("config/pie/actions.json")
    assert "context.video_extract_available = video_extract != null and video_extract.is_available()" in board
    assert '"group.board.tools.media"' in actions
    assert '"video.extract_frame"' in actions
    assert '"video.extract_clip"' in actions


def test_live_scrub_hides_stale_frame_and_uses_bounded_reusable_preview_lane() -> None:
    editor = read("scripts/ui/video_extract_editor.gd")
    workspace = read("scripts/ui/video_extract_workspace.gd")
    service = read("scripts/media/video_extract_service.gd")
    assert "_source_scrub_image.visible = false" in editor
    assert "_scrub_badge_label.text = _format_time(_position)" in editor
    assert "absf(timestamp_seconds - _position) > 0.18" in editor
    assert "const SCRUB_PREVIEW_INTERVAL_MSEC: int = 42" in workspace
    assert "_preview_pending_timestamp = timestamp_seconds" in workspace
    assert "const PREVIEW_CACHE_CAPACITY: int = 18" in service
    assert "_preview_cache_order" in service
    assert "_preview_pending = request" in service
    assert "_preview_runner.cancel()" in service
    assert "PREVIEW_SUPERSEDE_AFTER_MSEC" in service
    assert "const NATIVE_SCRUB_PULSE_MSEC: int = 90" in editor
    assert "const NATIVE_SCRUB_MUTE_DB: float = -80.0" in editor
    assert "func _start_native_scrub_pulse() -> void:" in editor
    assert "func _cancel_native_scrub_pulse() -> void:" in editor
    assert "_source_video.volume_db = NATIVE_SCRUB_MUTE_DB" in editor
    assert "and not _native_scrub_pulse_active" in editor
