from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def test_hybrid_switch_binds_deferred_focus_commit_to_the_editor_that_lost_focus() -> None:
    preview = read("scripts/notes/note_preview_editor.gd")
    assert "editor.focus_exited.connect(_on_inline_editor_focus_exited.bind(editor))" in preview
    assert 'call_deferred("_commit_active_inline_if_focus_left", editor)' in preview
    assert "if editor != _active_inline_editor or not _has_active_inline_editor():" in preview
    assert "_pending_inline_shell = shell" in preview
    assert "direct_shell.is_inside_tree()" in preview
    assert "direct_shell.get_parent() == _stack" in preview
    assert "editor.grab_focus()" in preview


def test_display_math_children_do_not_steal_hybrid_pointer_ownership() -> None:
    formula = read("scripts/notes/note_formula_block.gd")
    preview = read("scripts/notes/note_preview_editor.gd")
    assert "mouse_filter = Control.MOUSE_FILTER_PASS" in formula
    assert "stack.mouse_filter = Control.MOUSE_FILTER_IGNORE" in formula
    assert "_status.mouse_filter = Control.MOUSE_FILTER_IGNORE" in formula
    assert "_layout_host.mouse_filter = Control.MOUSE_FILTER_IGNORE" in formula
    assert 'formula.set_meta("notlight_hybrid_caret_offset"' in preview


def test_main_notes_workspace_persists_tabs_but_not_navigation_history() -> None:
    store = read("scripts/notes/note_workspace_state_store.gd")
    overlay = read("scripts/notes/note_workspace_overlay.gd")
    history = read("scripts/notes/note_workspace_tab_history.gd")
    assert 'const STATE_ROOT: String = "user://notlight"' in store
    assert 'return "%s/notes_workspace_%s.json" % [STATE_ROOT, _workspace_key]' in store
    assert '"tabs": tabs' in store and '"active_index":' in store
    assert '"back"' not in store and '"forward"' not in store
    assert "_restore_workspace_state()" in overlay
    assert "_persist_workspace_state()" in overlay
    assert "History is deliberately" in history
    assert '"hub"' in read("scripts/ui/hub_screen.gd")
    assert '"board"' in read("scripts/ui/board_screen.gd")


def test_each_tab_has_transient_back_forward_navigation() -> None:
    session = read("scripts/notes/note_workspace_tab_session.gd")
    tab_bar = read("scripts/notes/note_workspace_tab_bar.gd")
    overlay = read("scripts/notes/note_workspace_overlay.gd")
    board = read("scripts/notes/note_board_workspace_surface.gd")
    assert "Array[NoteWorkspaceTabHistory]" in session
    assert "func can_go_back() -> bool:" in session
    assert "func go_back() -> bool:" in session
    assert "func go_forward() -> bool:" in session
    assert "signal history_back_requested" in tab_bar
    assert "signal history_forward_requested" in tab_bar
    assert "_navigate_tab_history_back" in overlay and "_navigate_tab_history_forward" in overlay
    assert "_navigate_tab_history_back" in board and "_navigate_tab_history_forward" in board


def test_notes_default_to_hybrid_without_removing_reading_or_markdown_modes() -> None:
    overlay = read("scripts/notes/note_workspace_overlay.gd")
    board = read("scripts/notes/note_board_workspace_surface.gd")
    assert "var _mode: int = MODE_HYBRID" in overlay
    assert "func open_note(note_id: String, mode: int = MODE_HYBRID)" in overlay
    assert "_set_mode(MODE_HYBRID if not _current_note_id.is_empty() else MODE_GRAPH)" in overlay
    assert "var _mode: int = MODE_HYBRID" in board
    for source in (overlay, board):
        assert "MODE_PREVIEW: int = NoteWorkspaceMode.READING" in source
        assert "MODE_SOURCE: int = NoteWorkspaceMode.MARKDOWN" in source
        assert "MODE_HYBRID: int = NoteWorkspaceMode.HYBRID" in source


def test_history_tooltips_are_centralized_in_russian_locale() -> None:
    ru = json.loads(read("localization/core/ru.json"))["strings"]
    tab_bar = read("scripts/notes/note_workspace_tab_bar.gd")
    assert ru["notes.tabs.history_back"] == "Назад в этой вкладке"
    assert ru["notes.tabs.history_forward"] == "Вперёд в этой вкладке"
    assert '"notes.tabs.history_back"' in tab_bar
    assert '"notes.tabs.history_forward"' in tab_bar
