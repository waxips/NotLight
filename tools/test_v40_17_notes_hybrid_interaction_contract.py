from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def test_hybrid_one_click_switch_is_deferred_focus_safe() -> None:
    preview = read("scripts/notes/note_preview_editor.gd")
    assert "func _request_inline_edit(shell: PanelContainer, block: Dictionary, caret_source_offset: int) -> void:" in preview
    assert 'call_deferred("_commit_active_inline_if_focus_left", editor)' in preview
    assert 'if editor != _active_inline_editor or not _has_active_inline_editor():' in preview
    assert "_pending_inline_source_offset" in preview
    assert "if shell == _active_inline_shell:" in preview
    assert "_restore_active_rendered_block()" in preview
    assert "rendered.visible = false" in preview
    assert "_active_inline_rendered.visible = true" in preview


def test_hybrid_full_block_targets_cover_table_tasks_code_math_and_rule() -> None:
    preview = read("scripts/notes/note_preview_editor.gd")
    assert "func _bind_hybrid_edit_targets(control: Control, shell: PanelContainer, block: Dictionary) -> void:" in preview
    assert "if control is BaseButton:" in preview
    assert "if control is RichTextLabel:" in preview
    assert "elif control is TextEdit:" in preview
    assert "control.mouse_filter = Control.MOUSE_FILTER_PASS" in preview
    assert "return _editable_shell(separator, block, true)" in preview
    for token in (
        "NoteMarkdownBlocks.TYPE_TASKS",
        "NoteMarkdownBlocks.TYPE_TABLE",
        "NoteMarkdownBlocks.TYPE_CODE",
        "NoteMarkdownBlocks.TYPE_MATH",
    ):
        assert token in preview


def test_hybrid_optimistic_patch_rerenders_latex_without_waiting_for_save() -> None:
    preview = read("scripts/notes/note_preview_editor.gd")
    main = read("scripts/notes/note_workspace_overlay.gd")
    board = read("scripts/notes/note_board_workspace_surface.gd")
    assert "_markdown = next_markdown" in preview
    assert "_blocks = NoteMarkdownBlocks.parse(_markdown)" in preview
    assert "_rebuild(true)" in preview
    assert "content_replace_requested.emit(start, end, replacement, true, expected_source)" in preview
    assert "return _math_block(block)" in preview
    assert "if not keep_live_editor:" in main
    assert "if not keep_live_editor:" in board
    assert "_preview.set_markdown(_current_content)" in main  # authoritative rollback remains
    assert "_preview.set_markdown(_current_content)" in board


def test_task_interaction_cannot_discard_an_active_hybrid_edit() -> None:
    preview = read("scripts/notes/note_preview_editor.gd")
    task = preview.split("func _toggle_task", 1)[1].split("\n\nfunc ", 1)[0]
    assert "if _has_active_inline_editor():" in task
    assert "_commit_active_inline()" in task
    assert "_current_equivalent_block(block)" in task


def test_note_context_menu_includes_rename_through_existing_tree_path() -> None:
    tree = read("scripts/notes/notes_navigation_tree.gd")
    ru = json.loads(read("localization/core/ru.json"))["strings"]
    assert "MENU_RENAME" in tree
    assert 'load("res://assets/icons/edit.svg")' in tree
    assert 'call_deferred("_begin_note_rename", _context_note_id)' in tree
    assert "edit_selected(true)" in tree
    assert ru["notes.navigation.rename"] == "Переименовать"


def test_hovered_note_pie_can_override_stale_text_focus_without_weakening_text_rule_globally() -> None:
    app = read("scripts/app/app_root.gd")
    block = app.split("func _input(event: InputEvent) -> void:", 1)[1].split("\n\nfunc ", 1)[0]
    assert "context.surface == InteractionContext.Surface.NOTES_NOTE_TARGET" in block
    assert "context.surface == InteractionContext.Surface.NOTES_TABS" in block
    assert "not pointer_motor_target" in block
    assert "pie_text_input_requires_command_modifier" in block
