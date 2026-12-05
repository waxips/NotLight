from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def load_json(path: str) -> dict:
    return json.loads(read(path))


def test_spatial_resource_activation_has_a_real_localized_label() -> None:
    actions_data = load_json("config/pie/actions.json")
    actions = {str(item["id"]): item for item in actions_data["actions"]}
    activate = actions["spatial.activate_focus"]
    assert activate["label_policy"] == "spatial_focus_activate"
    assert activate["label_key"] == "spatial_library.preview_action"

    expected = {
        "ru": "Открыть ресурс",
        "en": "Open resource",
        "uk": "Відкрити ресурс",
        "be": "Адкрыць рэсурс",
    }
    for locale, label in expected.items():
        data = load_json(f"localization/core/{locale}.json")
        assert data["strings"]["spatial_library.preview_action"] == label


def test_selected_media_can_open_inline_or_fullscreen_and_close_player_from_one_pie_level() -> None:
    actions_data = load_json("config/pie/actions.json")
    actions = {str(item["id"]): item for item in actions_data["actions"]}
    media = actions["group.board.tools.media"]

    assert media["submenu_style"] == "side"
    assert media["children"] == [
        "board.media.toggle_playback",
        "board.media.toggle_repeat",
        "board.media.adjust_seek",
        "board.media.toggle_fullscreen",
        "board.media.adjust_volume",
        "board.media.close_player",
        "video.extract_frame",
        "video.extract_clip",
    ]
    assert actions["board.media.toggle_playback"]["availability"] == "board_primary_playable"
    assert actions["board.media.toggle_playback"]["label_policy"] == "board_media_playback"
    assert actions["board.media.toggle_fullscreen"]["availability"] == "board_primary_video"
    assert actions["board.media.toggle_fullscreen"]["label_policy"] == "board_media_fullscreen"
    assert actions["board.media.close_player"]["availability"] == "board_active_media_player"
    assert actions["board.media.close_player"]["icon"] == "res://assets/icons/close.svg"

    spec = read("scripts/interaction/pie_action_spec.gd")
    repository = read("scripts/interaction/pie_definition_repository.gd")
    catalog = read("scripts/interaction/app_action_catalog.gd")
    action_ids = read("scripts/interaction/app_action_id.gd")
    handler = read("scripts/interaction/handlers/board_action_handler.gd")
    board = read("scripts/ui/board_screen.gd")

    assert "BOARD_ACTIVE_MEDIA_PLAYER" in spec
    assert "BOARD_MEDIA_PLAYBACK" in spec
    assert '"board_active_media_player"' in repository
    assert '"board_media_playback"' in repository
    assert '"board.media.open_player"' in catalog
    assert '"board.media.open_fullscreen"' in catalog
    assert "context.board_media_player_active" in catalog
    assert "BOARD_MEDIA_CLOSE_PLAYER" in action_ids
    assert "AppActionId.BOARD_MEDIA_CLOSE_PLAYER" in handler
    assert "func action_board_media_close_player() -> bool:" in board
    assert "_video_player_pool.deactivate(entity_id)" in board
    assert "_audio_player_pool.deactivate(entity_id)" in board


def test_fullscreen_video_owns_foreground_and_hides_selection_toolbar() -> None:
    pool = read("scripts/ui/video_player_pool.gd")
    board = read("scripts/ui/board_screen.gd")

    assert "signal expanded_state_changed(entity_id: int, expanded: bool)" in pool
    assert "func has_expanded_player() -> bool:" in pool
    assert "expanded_state_changed.emit(entity_id, _expanded_entity_id == entity_id)" in pool
    assert "expanded_state_changed.emit(entity_id, false)" in pool
    assert "_video_player_pool.expanded_state_changed.connect(_on_video_expanded_state_changed)" in board
    assert "func _on_video_expanded_state_changed(_entity_id: int, _expanded: bool) -> void:" in board
    assert "var fullscreen_media_blocks_context: bool = _video_player_pool != null and _video_player_pool.has_expanded_player()" in board
    assert "and not fullscreen_media_blocks_context" in board


def test_subpie_release_and_edge_layout_never_silently_collapse() -> None:
    overlay = read("scripts/ui/pie_menu_overlay.gd")
    solver = read("scripts/interaction/pie_layout_solver.gd")

    assert "if action.has_children():" in overlay
    assert "_open_submenu(_selected_slot)" in overlay
    assert "if _submenu_parent_slot >= 0:" in overlay
    assert "_latched = true" in overlay

    assert "SIDE_VISUAL_MARGIN" in solver
    assert "SIDE_STYLE_FALLBACK_THRESHOLD" in solver
    assert "var candidates: PackedVector2Array" in solver
    assert "Vector2(min_x, min_y)" in solver
    assert "Vector2(max_x, max_y)" in solver
    assert "return half if side.score <= SIDE_STYLE_FALLBACK_THRESHOLD and half.valid else side" in solver
