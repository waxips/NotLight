#!/usr/bin/env python3
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


failures: list[str] = []
feed = read("scripts/ui/video_feed_overlay.gd")
queue = read("scripts/core/resource_shuffle_queue.gd")


def require(text: str, needles: list[str], label: str) -> None:
    missing = [needle for needle in needles if needle not in text]
    if missing:
        failures.append(f"{label} missing: {missing}")


require(feed, [
    "_video.loop = true",
    "func _on_video_finished() -> void:",
    "_video.stream_position = 0.0",
    "_video.play()",
    "func _seed_queue_for_open() -> void:",
    "Time.get_unix_time_from_system()",
    "Time.get_ticks_usec()",
    "_open_serial << 17",
    "_orders_match(_queue.snapshot(), _last_open_order)",
    "_queue.rotate_order(_random.randi_range(1, _queue.size() - 1))",
    "LIKE_COLOR: Color = Color(\"#ff3158\")",
    'const ICON_HEART_FILLED: Texture2D = preload("res://assets/icons/heart_filled.svg")',
    'const ICON_SHARE: Texture2D = preload("res://assets/icons/share.svg")',
    "_like_icon.modulate = LIKE_COLOR if liked else FEED_ICON_COLOR",
    'theme_type_variation = "VideoOverlayLabel"',
    'theme_type_variation = "VideoOverlayMutedLabel"',
    'theme_type_variation = "VideoOverlayButton"',
    'theme_type_variation = "VideoOverlayPrimaryButton"',
], "Feed v40.30 behavior")

# Completion must never navigate; navigation remains an explicit input concern.
finished_block = feed.split("func _on_video_finished() -> void:", 1)[1].split("func _on_metadata_ready", 1)[0]
if "_request_navigation" in finished_block or "_queue.next" in finished_block:
    failures.append("end-of-video still navigates instead of looping the current item")

# Like/share controls must be icon-only in the side action builder.
side_block = feed.split("func _build_side_actions() -> void:", 1)[1].split("func _build_empty_state", 1)[0]
for forbidden in ["_like_caption", "share_caption", "bind_text(_like_button", "bind_text(_share_button"]:
    if forbidden in side_block:
        failures.append(f"Feed side actions are not icon-only: found {forbidden}")

require(queue, [
    "func rotate_order(offset: int) -> void:",
    "_current_index = 0",
    "posmod(index + shift, _resource_ids.size())",
], "shuffle anti-repeat support")

for icon in [
    "assets/icons/feed_back.svg",
    "assets/icons/feed_play.svg",
    "assets/icons/feed_pause.svg",
    "assets/icons/feed_volume.svg",
    "assets/icons/feed_muted.svg",
    "assets/icons/heart.svg",
    "assets/icons/heart_filled.svg",
    "assets/icons/share.svg",
]:
    path = ROOT / icon
    if not path.exists():
        failures.append(f"Feed SVG missing: {icon}")

if failures:
    raise SystemExit("v40.30 Feed runtime/visual contract failed:\n- " + "\n- ".join(failures))
print("v40.30 Feed visual contrast, per-video loop and fresh-shuffle contract passed.")
