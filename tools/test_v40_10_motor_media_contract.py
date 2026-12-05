from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def pie_actions() -> dict[str, dict]:
    data = json.loads(read("config/pie/actions.json"))
    return {item["id"]: item for item in data["actions"]}


def pie_context(surface: str) -> dict:
    data = json.loads(read("config/pie/contexts.json"))
    return next(item for item in data["contexts"] if item["surface"] == surface)


def test_formula_preview_and_reference_cold_layout_motor_contract() -> None:
    paste = read("scripts/ui/possible_formula_paste_dialog.gd")
    reference = read("scripts/ui/formula_latex_reference_panel.gd")
    assert "_render_preview.custom_minimum_size = Vector2(360.0, 132.0)" in paste
    assert 'call_deferred("_request_formula_preview")' in paste
    assert 'call_deferred("_fit_card_to_viewport")' in paste
    assert "CursorSpatialNavigation" in reference
    assert "SPATIAL_SCROLL_DEADZONE_RATIO: float = 0.30" in reference
    assert "_spatial_scroll_navigation.displacement(mouse, rect, delta)" in reference


def test_board_media_is_a_context_tool_family_not_a_selection_replacement() -> None:
    actions = pie_actions()
    root_tools = actions["group.board.tools"]
    assert root_tools["dynamic_children"] == "board_context_tools"
    assert root_tools["label_policy"] == "board_context_tools"
    assert root_tools["submenu_style"] == "side"

    media = actions["group.board.tools.media"]
    assert media["submenu_style"] == "side"
    assert {
        "board.media.toggle_playback",
        "board.media.adjust_seek",
        "board.media.adjust_volume",
        "board.media.toggle_fullscreen",
    } <= set(media["children"])

    # Resource-backed media keeps the generic object family too. With eight
    # common entries the SIDE wheel places duplicate at north and delete south.
    selection = actions["group.board.selection.generic"]
    assert selection["submenu_style"] == "side"
    assert selection["children"][0] == "board.duplicate_selection"
    assert selection["children"][4] == "board.delete_selection"
    assert "board.clear_selection" in selection["children"]
    assert "board.adjust_rotation" in selection["children"]
    assert "board.adjust_scale" in selection["children"]


def test_video_fullscreen_and_seek_stabilization_are_semantic_actions() -> None:
    context = read("scripts/interaction/interaction_context.gd")
    catalog = read("scripts/interaction/app_action_catalog.gd")
    handler = read("scripts/interaction/handlers/board_action_handler.gd")
    board = read("scripts/ui/board_screen.gd")
    video_pool = read("scripts/ui/video_player_pool.gd")
    video = read("scripts/ui/video_board_player.gd")
    audio = read("scripts/ui/audio_board_player.gd")

    assert "var board_media_expanded: bool = false" in context
    assert "BOARD_CONTEXT_TOOLS" in catalog
    assert "BOARD_MEDIA_FULLSCREEN" in catalog
    assert "BOARD_MEDIA_TOGGLE_FULLSCREEN" in handler
    assert "func action_board_media_toggle_fullscreen() -> bool:" in board
    assert "func is_expanded(entity_id: int) -> bool:" in video_pool
    assert "func toggle_expanded(entity_id: int) -> bool:" in video_pool

    for source in (video, audio):
        assert "SEEK_MAX_APPLY_ATTEMPTS: int = 3" in source
        assert "SEEK_RETRY_INTERVAL_MSEC" in source
        assert "set_value_no_signal" in source
        assert "_pending_seek_position" in source
    assert "var _playback_started: bool = false" in video
    assert "if _video.paused" not in video.split("func toggle_play() -> void:", 1)[1].split("\n\nfunc ", 1)[0] or "_playback_started and _video.paused" in video


def test_settings_close_follows_downward_motor_grammar() -> None:
    settings = pie_context("settings")
    slots = {item["action"]: item["slot"] for item in settings["items"]}
    assert slots["settings.close"] == 4
    assert slots["settings.show_controls"] == 0


def test_video_transport_callbacks_are_declared_and_share_seek_path() -> None:
    import re

    video = read("scripts/ui/video_board_player.gd")
    declared = set(re.findall(r"^func\s+(_[A-Za-z0-9_]+)\s*\(", video, re.MULTILINE))
    connected = set(
        re.findall(
            r"\.connect\(\s*(_[A-Za-z0-9_]+)(?:\.bind\([^)]*\))?\s*\)",
            video,
        )
    )
    missing = sorted(connected - declared)
    assert not missing, f"VideoBoardPlayer signal callbacks missing: {missing}"
    assert "func _seek_relative(delta_seconds: float) -> void:" in video
    seek_relative = video.split("func _seek_relative(delta_seconds: float) -> void:", 1)[1].split("\n\nfunc ", 1)[0]
    assert "playback_position() + delta_seconds" in seek_relative
    assert "seek_to(target)" in seek_relative
