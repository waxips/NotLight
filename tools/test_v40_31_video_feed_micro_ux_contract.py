#!/usr/bin/env python3
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
feed = (ROOT / "scripts/ui/video_feed_overlay.gd").read_text(encoding="utf-8")
failures: list[str] = []


def require(needles: list[str], label: str) -> None:
    missing = [needle for needle in needles if needle not in feed]
    if missing:
        failures.append(f"{label} missing: {missing}")


require([
    "const CHROME_IDLE_SECONDS: float = 2.35",
    "var _bottom_chrome: PanelContainer",
    "var _chrome_hide_timer: Timer",
    "func _note_chrome_activity() -> void:",
    "func _on_chrome_hide_timeout() -> void:",
    "_bottom_chrome.mouse_filter = Control.MOUSE_FILTER_IGNORE",
    'tween_property(_bottom_chrome, "modulate:a", 0.0, 0.20)',
    "set_process_input(true)",
], "auto-hiding bottom chrome")

require([
    "const SIDE_ACTION_HIT_SIZE: float = 44.0",
    "const SIDE_ACTION_ICON_SIZE: float = 25.0",
    "const SIDE_ACTION_RIGHT_INSET: float = 22.0",
    "func _make_floating_icon_button(tooltip_key: String) -> Button:",
    "button.clip_contents = true",
    "var empty_style: StyleBoxEmpty = StyleBoxEmpty.new()",
    "func _attach_floating_icon(button: Button, texture: Texture2D) -> TextureRect:",
    "icon_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)",
    "icon_view.pivot_offset = Vector2(icon_extent, icon_extent)",
    "func _layout_side_actions() -> void:",
    "_like_icon.texture = ICON_HEART_FILLED if liked else ICON_HEART",
    "_like_icon.modulate = LIKE_COLOR if liked else FEED_ICON_COLOR",
], "safe compact transparent side icons")

if "_make_round_icon_button" in feed:
    failures.append("legacy black circular side-button implementation still exists")

side_block = feed.split("func _build_side_actions() -> void:", 1)[1].split("func _build_share_panel", 1)[0]
for forbidden in ["bind_text(_like_button", "bind_text(_share_button"]:
    if forbidden in side_block:
        failures.append(f"side action unexpectedly has visible text: {forbidden}")

require([
    "var _share_panel: PanelContainer",
    "func _toggle_share_panel() -> void:",
    "_share_panel.visible = not _share_panel.visible",
    "func _hide_share_panel() -> bool:",
    "if _hide_share_panel() or _hide_extract_panel():",
    "_pending_single_click = false",
    "_click_timer.stop()",
    "return",
], "share toggle and video-click dismissal")

# The old PopupMenu path made dismissal semantics platform-dependent. The Feed now
# owns its share surface so clicking the video can deterministically close it.
for forbidden in ["PopupMenu.new()", "_share_menu.popup()", "func _open_share_menu()"]:
    if forbidden in feed:
        failures.append(f"legacy PopupMenu share path still exists: {forbidden}")

if failures:
    raise SystemExit("v40.31 Feed micro-UX contract failed:\n- " + "\n- ".join(failures))
print("v40.31 Feed centered actions, share dismissal and idle chrome contract passed.")
