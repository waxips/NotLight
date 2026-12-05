import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(relative: str) -> str:
    return (ROOT / relative).read_text(encoding="utf-8")


def json_read(relative: str):
    return json.loads(read(relative))


def test_extract_backend_is_typed_async_and_resolution_preserving() -> None:
    service = read("scripts/media/video_extract_service.gd")
    artifact = read("scripts/data/transient_artifact.gd")

    assert "class_name TransientArtifact" in artifact
    assert "func provenance_manifest() -> Dictionary:" in artifact
    assert "class_name VideoExtractService" in service
    assert "SidecarProcessRunner.new()" in service
    assert "FFmpegTools.ffmpeg_path()" in service
    assert "FFmpegTools.ffprobe_path()" in service
    assert "media.get_metadata(clean_id)" not in service
    assert "OS.execute" not in service

    # Stable Frame/Clip outputs keep source pixel geometry. The transient scrub
    # preview lane may downscale a JPEG for latency; it is not a derived Resource.
    assert '"-frames:v", "1"' in service
    assert '"-c:v", "libx264"' in service
    assert '"yuv420p"' in service
    assert '"yuv444p"' in service
    assert "_should_retry_clip_geometry" in service
    assert "_retry_clip_with_exact_geometry" in service
    frame_section = service[service.index("func extract_frame"):service.index("func extract_clip")]
    clip_section = service[service.index("func _build_clip_arguments"):service.index("func _preferred_clip_pixel_format")]
    for forbidden in ('"-vf"', 'scale=', 'crop=', 'pad='):
        assert forbidden not in frame_section
        assert forbidden not in clip_section

    assert "end_seconds - start_seconds < MIN_CLIP_SECONDS" in service
    assert "artifact.provenance_manifest()" in service
    assert "library.import_files" in service
    assert "func cancel_active(silent: bool = false) -> void:" in service


def test_extract_editor_supports_conventional_and_motor_range_editing() -> None:
    editor = read("scripts/ui/video_extract_editor.gd")
    range_control = read("scripts/ui/video_extract_range_control.gd")
    gesture = read("scripts/ui/gesture_value_overlay.gd")

    assert "AspectRatioContainer.new()" in editor
    assert "_preview_aspect.ratio = float(width) / float(height)" in editor
    assert "VideoExtractRangeControl.new()" in editor
    assert "motor_value_requested" in editor
    assert "artifact_discard_requested" in editor
    assert "func get_artifact() -> TransientArtifact:" in editor
    assert "_reset_button.disabled = _busy" in editor

    assert "class_name VideoExtractRangeControl" in range_control
    assert "enum Handle" in range_control
    assert "START" in range_control and "END" in range_control
    assert "invalid_range_requested.emit()" in range_control
    assert "range_changed.emit(_start_seconds, _end_seconds)" in range_control
    assert "handle_previewed.emit(int(_drag_handle), value)" in range_control
    assert "handle_previewed.emit(int(_keyboard_handle), preview_value)" in range_control
    assert "func set_start_time(" in range_control
    assert "func set_end_time(" in range_control
    assert "func get_start_time(" in range_control
    assert "func get_end_time(" in range_control
    # Control already owns set_end(Vector2)/get_end(). Warnings are errors in the project.
    assert "func set_end(" not in range_control
    assert "func get_end(" not in range_control
    assert "KEY_TAB" not in range_control
    assert "_on_range_handle_previewed" in editor
    assert "KEY_I" in editor and "KEY_O" in editor
    assert "_seek.set_value_no_signal(_position)" in editor
    assert "_range_control.set_playhead(_position)" in editor

    assert "func open_media_time_range(" in gesture
    assert "minimum_seconds" in gesture and "maximum_seconds" in gesture


def test_feed_and_extract_use_shared_semantic_pie_actions() -> None:
    actions = {item["id"]: item for item in json_read("config/pie/actions.json")["actions"]}
    contexts = {item["surface"]: item for item in json_read("config/pie/contexts.json")["contexts"]}
    ids = read("scripts/interaction/app_action_id.gd")
    handler = read("scripts/interaction/handlers/video_extract_action_handler.gd")
    feed = read("scripts/ui/video_feed_overlay.gd")

    for action_id in (
        "feed.adjust_seek",
        "video.extract_frame",
        "video.extract_clip",
        "group.video.extract",
        "extract.adjust_position",
        "extract.adjust_start",
        "extract.adjust_end",
        "extract.toggle_playback",
        "extract.execute",
        "extract.close",
    ):
        assert action_id in actions

    feed_actions = {item["action"] for item in contexts["feed"]["items"]}
    assert "feed.adjust_seek" in feed_actions
    assert "group.video.extract" in feed_actions

    preview_actions = {item["action"] for item in contexts["resource_preview"]["items"]}
    assert "group.video.extract" in preview_actions

    editor_actions = {item["action"] for item in contexts["extract_editor"]["items"]}
    assert {"extract.execute", "extract.adjust_position", "extract.adjust_start", "extract.adjust_end", "extract.close"} <= editor_actions

    assert "const FEED_ADJUST_SEEK:" in ids
    feed_handler = read("scripts/interaction/handlers/video_feed_action_handler.gd")
    assert "AppActionId.FEED_ADJUST_SEEK" in feed_handler
    for constant in (
        "VIDEO_EXTRACT_FRAME",
        "VIDEO_EXTRACT_CLIP",
        "EXTRACT_ADJUST_POSITION",
        "EXTRACT_ADJUST_START",
        "EXTRACT_ADJUST_END",
        "EXTRACT_EXECUTE",
    ):
        assert f"const {constant}:" in ids
        assert f"AppActionId.{constant}" in handler

    assert 'open_media_time("feed.seek"' in feed
    assert 'context.video_extract_available = extract_service != null and extract_service.is_available()' in feed

    preview = read("scripts/ui/asset_preview_overlay.gd")
    context = read("scripts/interaction/interaction_context.gd")
    catalog = read("scripts/interaction/app_action_catalog.gd")
    repository = read("scripts/interaction/pie_definition_repository.gd")
    assert 'context.video_extract_available = video_extract != null and video_extract.is_available()' in preview
    assert 'var video_extract_available: bool = false' in context
    assert 'result.video_extract_available = video_extract_available' in context
    assert 'VIDEO_EXTRACTABLE_RESOURCE' in catalog
    assert 'context.video_extract_available' in catalog
    assert '"video_extractable_resource"' in repository
    for action_id in ("video.extract_frame", "video.extract_clip", "group.video.extract"):
        assert actions[action_id]["availability"] == "video_extractable_resource"

    workspace = read("scripts/ui/video_extract_workspace.gd")
    assert 'open_media_time_range("extract.motor.end"' in workspace


def test_feed_and_resource_preview_share_one_extract_workspace_contract() -> None:
    feed = read("scripts/ui/video_feed_overlay.gd")
    preview = read("scripts/ui/asset_preview_overlay.gd")
    board = read("scripts/ui/board_screen.gd")

    assert "VideoExtractWorkspace.new()" in feed
    assert "VideoExtractWorkspace.new()" in preview
    assert "_extract_workspace.open_editor(" in feed
    assert "_extract_workspace.open_editor(" in preview
    assert "not place_resource_requested.get_connections().is_empty()" not in feed
    assert "_can_place_extracted_resource" in feed
    assert "_feed.configure(asset_library, video_media, video_extract, true)" in board
    assert "_asset_preview.configure(asset_library, image_cache, video_media, audio_media, pdf_media, video_extract, true)" in board


def test_extract_russian_copy_and_feed_name_are_canonical_localization() -> None:
    ru = json_read("localization/core/ru.json")["strings"]
    assert ru["feed.open"] == "Лента"
    assert ru["feed.title"] == "Лента видео"
    assert ru["extract.frame.action"] == "Извлечь кадр"
    assert ru["extract.clip.action"] == "Извлечь клип"
    assert "Конец клипа должен быть позже начала" in ru["extract.error.range"]


def test_feed_action_svgs_have_high_resolution_intrinsic_canvas() -> None:
    for relative in ("assets/icons/heart.svg", "assets/icons/heart_filled.svg", "assets/icons/share.svg"):
        svg = read(relative)
        assert 'width="96"' in svg
        assert 'height="96"' in svg
        assert 'viewBox="0 0 24 24"' in svg
