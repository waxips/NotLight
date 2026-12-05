from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(relative: str) -> str:
    return (ROOT / relative).read_text(encoding="utf-8")


def test_extract_uses_preferred_realtime_variant_but_original_for_stable_output() -> None:
    editor = read("scripts/ui/video_extract_editor.gd")
    preview = read("scripts/ui/asset_preview_overlay.gd")
    feed = read("scripts/ui/video_feed_overlay.gd")
    service = read("scripts/media/video_extract_service.gd")

    assert "var _source_metadata: Dictionary = {}" in editor
    assert "media.playback_plan(_asset_id, effective_metadata)" in editor
    assert 'not bool(effective_metadata.get("ok", false))' in editor
    assert "media.request_metadata(_asset_id)" in editor
    assert "media.metadata_ready.connect(_on_source_metadata_ready)" in editor
    assert 'media.needs_playback_compatibility_variant(effective_metadata)' in editor
    assert 'str(plan.get("reason", "")) == "original"' in editor
    assert "_native_source_available = false" in editor
    assert "_play_button.disabled = _busy or (not has_result() and not _native_source_available)" in editor
    assert "resolve_playback_path(asset_id, VideoMediaService.VARIANT_ORIGINAL)" not in preview
    assert "resolve_playback_path(_current_asset_id, VideoMediaService.VARIANT_ORIGINAL)" not in feed
    # Actual extraction still works from authoritative source bytes.
    assert "media.resolve_playback_path(clean_id, VideoMediaService.VARIANT_ORIGINAL)" in service


def test_extract_backdrop_is_view_independent_and_preview_is_latency_bounded() -> None:
    editor = read("scripts/ui/video_extract_editor.gd")
    service = read("scripts/media/video_extract_service.gd")
    workspace = read("scripts/ui/video_extract_workspace.gd")

    assert 'dim.color = NotLightTheme.semantic_color("background")' in editor
    assert "Color(0.0, 0.0, 0.0, 0.74)" not in editor
    assert "PREVIEW_CACHE_MAX_DIMENSION" in service
    assert "force_original_aspect_ratio=decrease" in service
    assert '"-vf", preview_filter' in service
    assert "const PREVIEW_SUPERSEDE_AFTER_MSEC: int = 110" in service
    assert "const SCRUB_PREVIEW_INTERVAL_MSEC: int = 42" in workspace


def test_resource_library_materializes_cold_cards_in_small_frame_batches() -> None:
    view = read("scripts/ui/asset_library_view.gd")

    assert "const CARD_MATERIALIZATION_BATCH: int = 10" in view
    assert "var _card_materialization_queue: Array[Dictionary] = []" in view
    assert "func _materialize_next_card_batch() -> void:" in view
    assert "func _materialize_asset_card(record: Dictionary) -> void:" in view
    assert "_materialize_next_card_batch()" in view
    assert "_update_processing_state()" in view
    assert "stagger" in view


def test_conventional_video_surfaces_share_muted_decode_scrub_assist() -> None:
    assist = read("scripts/media/video_scrub_assist.gd")
    board = read("scripts/ui/video_board_player.gd")
    preview = read("scripts/ui/asset_preview_overlay.gd")
    feed = read("scripts/ui/video_feed_overlay.gd")
    notes = read("scripts/notes/note_resource_embed_block.gd")
    player = read("scripts/ui/video_player_overlay.gd")

    assert "class_name VideoScrubAssist" in assist
    assert "const DEFAULT_PULSE_MSEC: int = 80" in assist
    assert "const SCRUB_MUTE_DB: float = -80.0" in assist
    assert "func preview(seconds: float) -> bool:" in assist
    assert "func commit(seconds: float) -> bool:" in assist
    for source in (board, preview, feed, notes, player):
        assert "VideoScrubAssist" in source
        assert ".preview(" in source
        assert ".commit(" in source


def test_cold_start_uses_durable_board_index_before_manifest_repair_scan() -> None:
    repository = read("scripts/data/board_repository.gd")

    setup_start = repository.index("func setup(")
    setup_end = repository.index("\n\nfunc get_root_directory", setup_start)
    setup = repository[setup_start:setup_end]
    assert "var existing_index: Dictionary = _read_supported_index()" in setup
    assert "if not existing_index.is_empty():" in setup
    assert "return _rebuild_index_from_manifests()" in setup
    assert setup.index("existing_index") < setup.index("_rebuild_index_from_manifests()")
