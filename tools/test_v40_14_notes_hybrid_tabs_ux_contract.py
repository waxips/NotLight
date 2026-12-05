from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def load_json(path: str) -> dict:
    return json.loads(read(path))


def test_notes_workspace_uses_shared_tab_and_mode_primitives() -> None:
    mode = read("scripts/notes/note_workspace_mode.gd")
    tabs = read("scripts/notes/note_workspace_tab_session.gd")
    tab_bar = read("scripts/notes/note_workspace_tab_bar.gd")
    view_memory = read("scripts/notes/note_workspace_view_memory.gd")
    main = read("scripts/notes/note_workspace_overlay.gd")
    board = read("scripts/notes/note_board_workspace_surface.gd")

    assert "const READING: int = 0" in mode
    assert "const MARKDOWN: int = 1" in mode
    assert "const HYBRID: int = 2" in mode
    assert "static func is_rendered(value: int) -> bool:" in mode

    contract = read("scripts/core/note_workspace_contract.gd")
    assert "class_name NoteWorkspaceContract" in contract
    assert "const MAX_TABS: int = 12" in contract

    assert "class_name NoteWorkspaceTabSession" in tabs
    assert "NoteWorkspaceContract.MAX_TABS" in tabs
    assert "func open(note_id: String, new_tab: bool) -> int:" in tabs
    assert "func activate_relative(delta: int) -> bool:" in tabs
    assert "func retain(valid_note_ids: PackedStringArray) -> bool:" in tabs

    assert "class_name NoteWorkspaceTabBar" in tab_bar
    assert "tab_activated(index: int)" in tab_bar
    assert "tab_closed(index: int)" in tab_bar
    assert "_on_tab_gui_input.bind(index, tab)" in tab_bar
    assert "_scroll.ensure_control_visible(active)" in tab_bar
    assert "not _scroll.is_ancestor_of(active)" in tab_bar

    assert "class_name NoteWorkspaceViewMemory" in view_memory
    assert "func capture(note_id: String, preview: NotePreviewEditor, source: CodeEdit) -> void:" in view_memory
    assert "func restore(note_id: String, preview: NotePreviewEditor, source: CodeEdit) -> void:" in view_memory
    assert "preview.request_scroll_restore" in view_memory
    assert "source.get_caret_line()" in view_memory

    for surface in (main, board):
        assert "NoteWorkspaceTabSession.new()" in surface
        assert "NoteWorkspaceTabBar.new()" in surface
        assert "NoteWorkspaceViewMemory.new()" in surface
        assert "NoteWorkspaceMode.HYBRID" in surface
        assert "_preview.set_hybrid_editing_enabled(_mode == MODE_HYBRID)" in surface
        assert "NoteWorkspaceMode.is_rendered" in surface


def test_main_notes_tabs_support_parallel_navigation_without_replacing_note_identity() -> None:
    main = read("scripts/notes/note_workspace_overlay.gd")
    navigation = read("scripts/notes/notes_navigation_tree.gd")
    preview = read("scripts/notes/note_preview_editor.gd")

    assert "func _on_navigation_note_open_requested(note_id: String, open_in_new_tab: bool) -> void:" in main
    assert "_open_note_in_tab(note_id, open_in_new_tab)" in main
    assert "key.ctrl_pressed and key.keycode == KEY_TAB" in main
    assert "key.ctrl_pressed and key.keycode == KEY_W" in main
    assert "func _open_wikilink_target(target: String, open_in_new_tab: bool) -> void:" in main
    assert "signal note_open_requested(note_id: String, open_in_new_tab: bool)" in navigation
    assert "signal note_link_requested(target: String, open_in_new_tab: bool)" in preview
    assert "Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META)" in preview


def test_hybrid_is_block_editing_over_the_retained_markdown_renderer() -> None:
    preview = read("scripts/notes/note_preview_editor.gd")

    assert "func set_hybrid_editing_enabled(enabled: bool) -> void:" in preview
    assert "func _open_inline_editor(shell: PanelContainer, block: Dictionary, caret_source_offset: int = -1) -> void:" in preview
    assert "_active_inline_editor: TextEdit" in preview
    assert "func _commit_active_inline() -> void:" in preview
    assert 'editor.theme_type_variation = "NoteHybridInlineEdit"' in preview
    assert '_request_inline_edit(shell, block, int(block.get("start", 0)))' in preview
    assert 'edit_button: Button' not in preview
    assert "key.keycode == KEY_ESCAPE" in preview
    assert "key.ctrl_pressed and (key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER)" in preview
    assert "NoteMarkdownBlocks.TYPE_CODE" in preview
    assert "return _code_block(block)" in preview
    assert "editor.editable = false" in preview
    assert "content_replace_requested.emit(start, end, replacement, true, expected_source)" in preview
    assert "func request_scroll_restore(value: int) -> void:" in preview


def test_hybrid_patches_reject_stale_source_in_both_notes_surfaces() -> None:
    main = read("scripts/notes/note_workspace_overlay.gd")
    board = read("scripts/notes/note_board_workspace_surface.gd")

    expected_signature = "expected_source: String) -> void:"
    for surface in (main, board):
        assert expected_signature in surface
        assert "_current_content.substr(start_offset, end_offset - start_offset) != expected_source" in surface
        assert 'NotLightL10n.text("notes.error.stale_edit")' in surface


def test_board_workspace_keeps_persisted_tabs_but_reuses_shared_state() -> None:
    board = read("scripts/notes/note_board_workspace_surface.gd")

    assert "session.runtime.model.note_portals.set_workspace_state(entity_id, _tabs.tabs(), _tabs.active_index())" in board
    assert "_tabs.configure(stored_tabs, session.runtime.model.note_portals.get_workspace_active_index(entity_id))" in board
    assert "_tabs_row" not in board
    assert "_deduplicate_tabs" not in board
    assert "_set_mode(MODE_HYBRID)" in board


def test_hybrid_is_a_first_class_pie_action() -> None:
    actions_data = load_json("config/pie/actions.json")
    actions = {str(item["id"]): item for item in actions_data["actions"]}
    contexts = load_json("config/pie/contexts.json")
    action_ids = read("scripts/interaction/app_action_id.gd")
    handler = read("scripts/interaction/handlers/notes_action_handler.gd")

    assert actions["notes.show_hybrid"]["label_key"] == "notes.mode.hybrid"
    assert actions["notes.show_hybrid"]["icon"] == "res://assets/icons/edit.svg"
    assert "NOTES_SHOW_HYBRID" in action_ids
    assert "AppActionId.NOTES_SHOW_HYBRID" in handler
    assert '"notes.show_hybrid"' in json.dumps(contexts)


def test_notes_hybrid_strings_are_canonical_russian_localization() -> None:
    ru = load_json("localization/core/ru.json")["strings"]

    assert ru["notes.mode.preview"] == "Чтение"
    assert ru["notes.mode.source"] == "Markdown"
    assert ru["notes.mode.hybrid"] == "Гибрид"
    assert ru["notes.hybrid.edit_block"]
    assert ru["notes.hybrid.inline_hint"]
    assert ru["notes.tabs.hint"]


def test_resource_embed_header_exposes_kind_without_changing_embed_identity() -> None:
    embed = read("scripts/notes/note_resource_embed_block.gd")

    assert "var _kind_label: Label" in embed
    assert 'AssetKinds.short_label(_kind)' in embed
    assert 'NotLightL10n.text("ui.format.kind_symbol")' in embed
    preview = read("scripts/notes/note_preview_editor.gd")
    assert "NoteResourceEmbed.parse_exact" in preview
