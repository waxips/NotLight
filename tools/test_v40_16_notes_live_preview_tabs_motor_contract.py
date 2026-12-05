from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def test_hybrid_is_click_to_edit_without_per_block_button_chrome() -> None:
    preview = read("scripts/notes/note_preview_editor.gd")
    theme = read("scripts/ui/notlight_theme.gd")
    assert 'editor.theme_type_variation = "NoteHybridInlineEdit"' in preview
    assert '_request_inline_edit(shell, block, int(block.get("start", 0)))' in preview
    assert 'func _find_preview_block_shell(control: Control) -> PanelContainer:' in preview
    assert 'editor.set_caret_line(caret_line)' in preview
    assert 'editor.set_caret_column(caret_column)' in preview
    assert 'edit_button: Button' not in preview
    assert "NoteMarkdownBlocks.TYPE_CODE" in preview
    assert "return _code_block(block)" in preview
    assert "func _bind_hybrid_edit_targets(control: Control, shell: PanelContainer, block: Dictionary) -> void:" in preview
    assert "editor.editable = false" in preview
    assert '&"NoteHybridInlineEdit"' in theme
    assert 'var note_hybrid_inline: StyleBoxFlat = _box(Color.TRANSPARENT, Color.TRANSPARENT, 0' in theme


def test_note_context_menu_has_open_and_copy_actions() -> None:
    tree = read("scripts/notes/notes_navigation_tree.gd")
    ru = json.loads(read("localization/core/ru.json"))["strings"]
    for token in ("MENU_OPEN_CURRENT", "MENU_OPEN_NEW_TAB", "MENU_COPY_WIKILINK", "MENU_COPY_RESOURCE_ID"):
        assert token in tree
    assert 'ClipboardService.copy_text("[[%s]]" % title)' in tree
    assert 'ClipboardService.copy_text(_context_note_id)' in tree
    assert ru["notes.navigation.copy_wikilink"]
    assert ru["notes.navigation.copy_resource_id"]


def test_tab_strip_has_dedicated_motor_surface_and_reuses_gesture_value_overlay() -> None:
    overlay = read("scripts/notes/note_workspace_overlay.gd")
    context = read("scripts/interaction/interaction_context.gd")
    gesture = read("scripts/ui/gesture_value_overlay.gd")
    actions = json.loads(read("config/pie/actions.json"))["actions"]
    contexts = json.loads(read("config/pie/contexts.json"))["contexts"]
    assert "NOTES_TABS" in context
    assert "func is_tab_strip_target_active() -> bool:" in overlay
    assert 'open_discrete_labels("notes.tabs.spatial_title"' in overlay
    assert "func open_discrete_labels(" in gesture
    ids = {item["id"] for item in actions}
    assert {"notes.switch_tab_spatial", "notes.close_tab", "group.notes.tabs.close"} <= ids
    tab_context = next(item for item in contexts if item["surface"] == "notes_tabs")
    assert tab_context["items"] == [
        {"action": "notes.switch_tab_spatial", "slot": 0},
        {"action": "group.notes.tabs.close", "slot": 4},
    ]


def test_tab_close_button_is_integrated_into_tab_chip() -> None:
    tab_bar = read("scripts/notes/note_workspace_tab_bar.gd")
    theme = read("scripts/ui/notlight_theme.gd")
    assert 'chip.theme_type_variation = "NoteActiveTabChip" if index == _active_index else "NoteTabChip"' in tab_bar
    assert 'close.theme_type_variation = "NoteTabCloseButton"' in tab_bar
    assert 'close.custom_minimum_size = Vector2(22.0, 22.0)' in tab_bar
    assert '&"NoteTabChip"' in theme and '&"NoteActiveTabChip"' in theme


def test_media_motor_slider_formats_long_seek_as_clock_time() -> None:
    board = read("scripts/ui/board_screen.gd")
    gesture = read("scripts/ui/gesture_value_overlay.gd")
    assert '_interaction_value_overlay.open_media_time("board.media.seek_title", duration, current, 0.25)' in board
    assert "func open_media_time(" in gesture
    assert 'NotLightL10n.text("ui.format.time_hms")' in gesture
    assert 'NotLightL10n.text("ui.format.time_ms")' in gesture


def test_pie_icons_keep_svg_color_without_contrast_badge() -> None:
    pie = read("scripts/ui/pie_menu_overlay.gd")
    assert 'var icon_modulate: Color = Color(1.0, 1.0, 1.0, color.a)' in pie
    assert 'draw_circle(icon_rect.get_center(), icon_extent * 0.64' not in pie
