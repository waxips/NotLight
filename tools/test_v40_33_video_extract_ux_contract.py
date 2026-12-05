import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(relative: str) -> str:
    return (ROOT / relative).read_text(encoding="utf-8")


def json_read(relative: str):
    return json.loads(read(relative))


def test_scrubbing_uses_reliable_coalesced_sidecar_frames() -> None:
    service = read("scripts/media/video_extract_service.gd")
    editor = read("scripts/ui/video_extract_editor.gd")
    workspace = read("scripts/ui/video_extract_workspace.gd")

    assert "signal preview_frame_ready(request_id: int, timestamp_seconds: float, image: Image)" in service
    assert "func request_preview_frame(" in service
    assert "var _preview_pending: Dictionary = {}" in service
    assert "_preview_pending = request" in service
    assert 'return TEMP_ROOT.path_join("preview_%d_%d.jpg"' in service
    assert '"-q:v", "5"' in service
    assert "func cancel_preview_requests() -> void:" in service
    assert "const PREVIEW_CACHE_QUANTUM_SECONDS: float = 0.04" in service
    assert "const PREVIEW_CACHE_CAPACITY: int = 18" in service
    assert "func _store_preview_cache(" in service
    assert "func _resize_preview_image(" in service
    assert "const SCRUB_PREVIEW_INTERVAL_MSEC: int = 42" in workspace

    assert "signal source_preview_requested(timestamp_seconds: float)" in editor
    assert "_source_scrub_image.texture = ImageTexture.create_from_image(image)" in editor
    assert "_source_video.is_playing() and not _source_video.paused" in editor
    assert "_source_video.paused = true" in editor
    assert "_request_source_preview()" in editor
    assert "_range_control.handle_previewed.connect(_on_range_handle_previewed)" in editor
    assert "_range_control.playhead_requested.connect(_on_range_playhead_requested)" in editor

    # Starting the actual extraction cancels stale preview work so the final operation
    # does not compete with a scrub-only FFmpeg process.
    assert workspace.count("extract_service.cancel_preview_requests()") >= 3
    assert "request_id != _latest_preview_request_id" in workspace


def test_clip_trim_is_one_track_with_handles_selection_and_playhead() -> None:
    control = read("scripts/ui/video_extract_range_control.gd")
    editor = read("scripts/ui/video_extract_editor.gd")

    assert "const TRACK_HEIGHT: float = 18.0" in control
    assert "const HANDLE_HIT_RADIUS: float = 20.0" in control
    assert "selected_rect" in control
    assert "_draw_trim_handle(start_x" in control
    assert "_draw_trim_handle(end_x" in control
    assert "playhead_requested.emit(_playhead_seconds)" in control
    assert "return Handle.NONE" in control
    assert "handle_previewed.emit(int(_drag_handle), value)" in control
    assert "invalid_range_requested.emit()" in control

    assert "_on_range_handle_previewed" in editor
    assert "_seek.visible = _mode == Mode.FRAME or has_result()" in editor
    assert "_seek_to(seconds)" in editor
    assert "_clip_end - _clip_start >= MIN_CLIP_SECONDS" in editor
    assert "extract.error.range" in editor


def test_transient_result_has_explicit_preview_phase_and_pie_actions() -> None:
    editor = read("scripts/ui/video_extract_editor.gd")
    actions = {x["id"]: x for x in json_read("config/pie/actions.json")["actions"]}
    contexts = {x["surface"]: x for x in json_read("config/pie/contexts.json")["contexts"]}

    assert 'NotLightL10n.text("extract.phase.result")' in editor
    assert 'NotLightL10n.text("extract.status.preview_result")' in editor
    assert "_result_image.visible = true" in editor
    assert "_result_video.play()" in editor
    assert "_save_button.visible = has_result()" in editor
    assert "_reset_button.visible = has_result()" in editor

    result_group = actions["group.extract.result"]
    assert result_group["availability"] == "extract_has_result"
    assert result_group["children"] == [
        "extract.save_result",
        "extract.place_result",
        "extract.edit_again",
    ]
    assert {"extract.save_result", "extract.place_result", "extract.edit_again"} <= actions.keys()
    editor_items = contexts["extract_editor"]["items"]
    assert {x["slot"] for x in editor_items} == {0, 1, 2, 3, 4, 5, 6}
    assert {x["action"] for x in editor_items} >= {"group.extract.result", "extract.execute"}


def test_extract_is_reused_across_feed_preview_board_and_notes() -> None:
    feed = read("scripts/ui/video_feed_overlay.gd")
    preview = read("scripts/ui/asset_preview_overlay.gd")
    board = read("scripts/ui/board_screen.gd")
    board_player = read("scripts/ui/video_board_player.gd")
    notes_block = read("scripts/notes/note_resource_embed_block.gd")
    note_preview = read("scripts/notes/note_preview_editor.gd")
    note_workspace = read("scripts/notes/note_workspace_overlay.gd")

    assert "VideoExtractWorkspace.new()" in feed
    assert "VideoExtractWorkspace.new()" in preview
    assert "open_video_extract_at(" in preview
    assert "close_preview_after: bool = false" in preview
    assert "_close_preview_after_extract" in preview
    assert "open_video_extract_at(extract_mode, position_seconds, true)" in board
    assert "_open_selected_board_video_extract" in board
    assert "video_extract_requested" in board_player
    assert "video_extract_requested" in notes_block
    assert "video_extract_requested" in note_preview
    assert "video_extract_requested" in note_workspace

    # Derived clips are normal video resources after promotion; there is no provenance-based
    # exclusion that would prevent Video -> Clip -> Clip -> Frame chains.
    service = read("scripts/media/video_extract_service.gd")
    assert "artifact.provenance_manifest()" in service
    assert "derived_from" not in feed.lower()  # no view-level special casing


def test_feed_actions_are_small_high_resolution_safe_and_idle_clean() -> None:
    feed = read("scripts/ui/video_feed_overlay.gd")
    for icon in ("heart.svg", "heart_filled.svg", "share.svg", "extract.svg"):
        svg = read(f"assets/icons/{icon}")
        assert 'width="96"' in svg and 'height="96"' in svg

    assert "const SIDE_ACTION_HIT_SIZE: float = 44.0" in feed
    assert "const SIDE_ACTION_ICON_SIZE: float = 25.0" in feed
    assert "const SIDE_ACTION_RIGHT_INSET: float = 22.0" in feed
    assert "func _layout_side_actions() -> void:" in feed
    assert "button.clip_contents = true" in feed
    assert '_chrome_tween.tween_property(_side_actions, "modulate:a", 0.0, 0.18)' in feed
    assert "_side_actions.mouse_filter = Control.MOUSE_FILTER_IGNORE" in feed


def test_feed_ambient_tracks_live_video_with_bounded_sampling_and_smooth_blend() -> None:
    feed = read("scripts/ui/video_feed_overlay.gd")
    assert "const AMBIENT_SAMPLE_INTERVAL_SECONDS: float = 0.72" in feed
    assert "const AMBIENT_BLEND_SPEED: float = 3.4" in feed
    assert "func _update_dynamic_ambient(delta: float, texture: Texture2D) -> void:" in feed
    assert "VideoPaletteExtractor.from_texture(texture)" in feed
    assert "1.0 - exp(-AMBIENT_BLEND_SPEED" in feed
    assert "_ambient_current_palette[index].lerp(_ambient_target_palette[index], blend)" in feed
    assert "_update_dynamic_ambient(delta, texture)" in feed


def test_new_gdscript_files_do_not_repeat_same_indent_local_declarations() -> None:
    # Lightweight regression guard for a class of parse error contract tests do not otherwise
    # see: duplicate `var texture` declarations in one GDScript scope.
    files = [
        "scripts/media/video_extract_service.gd",
        "scripts/ui/video_extract_editor.gd",
        "scripts/ui/video_extract_workspace.gd",
        "scripts/ui/video_extract_range_control.gd",
        "scripts/notes/note_resource_embed_block.gd",
    ]
    declaration = re.compile(r"^(\t+)var\s+([A-Za-z_][A-Za-z0-9_]*)\s*[:=]")
    for relative in files:
        current_func = "<top>"
        seen: set[tuple[str, int, str]] = set()
        for line_number, line in enumerate(read(relative).splitlines(), 1):
            if line.startswith("func "):
                current_func = line.split("(", 1)[0].removeprefix("func ")
            match = declaration.match(line)
            if not match:
                continue
            key = (current_func, len(match.group(1)), match.group(2))
            assert key not in seen, f"{relative}:{line_number}: duplicate local declaration {key}"
            seen.add(key)
