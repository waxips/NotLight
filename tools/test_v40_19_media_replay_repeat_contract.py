from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def load_json(path: str) -> dict:
    return json.loads(read(path))


def test_shared_media_cycle_and_board_eos_replay_are_explicit() -> None:
    cycle = read("scripts/media/media_playback_cycle_state.gd")
    video = read("scripts/ui/video_board_player.gd")
    audio = read("scripts/ui/audio_board_player.gd")

    assert "class_name MediaPlaybackCycleState" in cycle
    assert "func mark_finished() -> bool:" in cycle
    assert "func resume_position(requested_position: float, duration: float) -> float:" in cycle
    assert "safe_position >= safe_duration - END_EPSILON_SECONDS" in cycle

    assert "elif _playback_started and _video.is_playing():" in video
    assert "_start_playback_from(_logical_position)" in video
    assert "_video.stream_position = resume_position" in video
    assert "_video.paused = false" in video
    assert "_cycle.mark_finished()" in video
    assert "signal flags_changed(entity_id: int, flags: int)" in video

    assert "var _cycle: MediaPlaybackCycleState" in audio
    assert "_cycle.mark_finished()" in audio
    assert "_paused_position = _cycle.resume_position(_paused_position, safe_duration)" in audio


def test_board_repeat_is_persistent_media_state_and_a_semantic_action() -> None:
    actions = {item["id"]: item for item in load_json("config/pie/actions.json")["actions"]}
    media = actions["group.board.tools.media"]
    selection_media = actions["group.board.selection.media"]

    assert "board.media.toggle_repeat" in media["children"]
    assert "board.media.toggle_repeat" in selection_media["children"]
    repeat = actions["board.media.toggle_repeat"]
    assert repeat["availability"] == "board_primary_playable"
    assert repeat["label_policy"] == "board_media_repeat"
    assert repeat["icon"] == "res://assets/icons/redo.svg"

    ids = read("scripts/interaction/app_action_id.gd")
    handler = read("scripts/interaction/handlers/board_action_handler.gd")
    board = read("scripts/ui/board_screen.gd")
    video_pool = read("scripts/ui/video_player_pool.gd")
    audio_pool = read("scripts/ui/audio_player_pool.gd")

    assert "BOARD_MEDIA_TOGGLE_REPEAT" in ids
    assert "AppActionId.BOARD_MEDIA_TOGGLE_REPEAT" in handler
    assert "func action_board_media_toggle_repeat() -> bool:" in board
    assert "VideoStore.FLAG_LOOP" in board
    assert "AudioStore.FLAG_LOOP" in board
    assert "player.flags_changed.connect(_on_player_flags_changed)" in video_pool
    assert "board_view._runtime.model.videos.set_flags(entity_id, flags)" in video_pool
    assert "func set_repeat_enabled(entity_id: int, enabled: bool) -> bool:" in video_pool
    assert "func set_repeat_enabled(entity_id: int, enabled: bool) -> bool:" in audio_pool


def test_repeat_is_visible_in_resource_preview_and_notes_embeds() -> None:
    contexts = {item["surface"]: item for item in load_json("config/pie/contexts.json")["contexts"]}
    preview_context = contexts["resource_preview"]
    assert {"action": "resource_preview.toggle_repeat", "slot": 7} in preview_context["items"]

    actions = {item["id"]: item for item in load_json("config/pie/actions.json")["actions"]}
    preview_repeat = actions["resource_preview.toggle_repeat"]
    assert preview_repeat["availability"] == "resource_preview_repeat"
    assert preview_repeat["label_policy"] == "resource_preview_repeat"

    preview = read("scripts/ui/asset_preview_overlay.gd")
    embed = read("scripts/notes/note_resource_embed_block.gd")
    resource_handler = read("scripts/interaction/handlers/resource_preview_action_handler.gd")

    assert "var _repeat_button: Button" in preview
    assert "func can_toggle_repeat() -> bool:" in preview
    assert "func action_toggle_repeat() -> bool:" in preview
    assert "_repeat_button.toggled.connect(_set_repeat_enabled)" in preview
    assert "_video_player.finished.connect(_on_media_finished)" in preview
    assert "_audio_player.finished.connect(_on_media_finished)" in preview
    assert "AppActionId.RESOURCE_PREVIEW_TOGGLE_REPEAT" in resource_handler

    assert "var _repeat_button: Button" in embed
    assert "_repeat_button = _make_repeat_button()" in embed
    assert "_video_player.finished.connect(_on_media_finished)" in embed
    assert "_audio_player.finished.connect(_on_media_finished)" in embed
    assert "func _on_repeat_toggled(enabled: bool) -> void:" in embed
    assert "func _on_media_finished() -> void:" in embed


def test_repeat_strings_are_centralized_in_russian_bundle() -> None:
    ru = load_json("localization/core/ru.json")["strings"]
    assert ru["media.repeat.enable"] == "Включить повтор"
    assert ru["media.repeat.disable"] == "Выключить повтор"

    preview = read("scripts/ui/asset_preview_overlay.gd")
    embed = read("scripts/notes/note_resource_embed_block.gd")
    catalog = read("scripts/interaction/app_action_catalog.gd")
    assert '"media.repeat.enable"' in preview
    assert '"media.repeat.disable"' in preview
    assert '"media.repeat.enable"' in embed
    assert '"media.repeat.disable"' in embed
    assert '"media.repeat.enable"' in catalog
    assert '"media.repeat.disable"' in catalog
