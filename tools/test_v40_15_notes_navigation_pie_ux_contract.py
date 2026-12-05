from pathlib import Path
import json

ROOT = Path(__file__).resolve().parents[1]


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def test_notes_tree_exposes_discoverable_current_and_new_tab_opening() -> None:
    source = read("scripts/notes/notes_navigation_tree.gd")
    assert "PopupMenu.new()" in source
    assert 'notes.navigation.open_current' in source
    assert 'notes.navigation.open_new_tab' in source
    assert "MOUSE_BUTTON_RIGHT" in source
    assert "MOUSE_BUTTON_MIDDLE" in source
    assert "mouse.ctrl_pressed or mouse.meta_pressed" in source
    assert "get_hovered_note_id" in source
    assert "allow_rmb_select = false" in source


def test_hovered_note_gets_a_narrow_semantic_pie_surface() -> None:
    context_source = read("scripts/interaction/interaction_context.gd")
    catalog_source = read("scripts/interaction/app_action_catalog.gd")
    actions = json.loads(read("config/pie/actions.json"))["actions"]
    contexts = json.loads(read("config/pie/contexts.json"))["contexts"]
    assert "NOTES_NOTE_TARGET" in context_source
    assert 'return &"notes_note_target"' in catalog_source
    ids = {item["id"] for item in actions}
    assert {"notes.open_current", "notes.open_new_tab"}.issubset(ids)
    target = next(item for item in contexts if item["surface"] == "notes_note_target")
    assert [entry["action"] for entry in target["items"]] == ["notes.open_current", "notes.open_new_tab"]


def test_note_open_actions_reuse_workspace_tab_session_path() -> None:
    overlay = read("scripts/notes/note_workspace_overlay.gd")
    handler = read("scripts/interaction/handlers/notes_action_handler.gd")
    assert "func action_open_note_current(note_id: String) -> bool:" in overlay
    assert "func action_open_note_new_tab(note_id: String) -> bool:" in overlay
    assert "_open_note_in_tab(clean_id, new_tab)" in overlay
    assert "AppActionId.NOTES_OPEN_CURRENT" in handler
    assert "AppActionId.NOTES_OPEN_NEW_TAB" in handler


def test_hybrid_placeholder_and_pie_icons_keep_explicit_contrast() -> None:
    theme = read("scripts/ui/notlight_theme.gd")
    pie = read("scripts/ui/pie_menu_overlay.gd")
    assert 'font_placeholder_color", "NoteInlineMarkdownEdit"' in theme
    assert 'var icon_modulate: Color = Color(1.0, 1.0, 1.0, color.a)' in pie
    assert 'draw_circle(icon_rect.get_center(), icon_extent * 0.64, plate, true)' not in pie
    assert 'give selected icons a small neutral contrast plate' not in pie


def test_new_notes_strings_are_centralized_in_russian_catalog() -> None:
    ru = json.loads(read("localization/core/ru.json"))["strings"]
    assert ru["notes.navigation.open_current"] == "Открыть вместо текущей"
    assert ru["notes.navigation.open_new_tab"] == "Открыть в новой вкладке"
    assert "notes.navigation.note_tooltip" in ru
