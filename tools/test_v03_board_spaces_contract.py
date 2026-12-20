# SPDX-License-Identifier: GPL-3.0-or-later
"""Source contracts only; executable GDScript assertions live in board_spaces_smoke_test.gd."""
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
def read(path):
    return (ROOT / path).read_text(encoding="utf-8")

def test_group_identity_and_document_roundtrip():
    store = read('scripts/core/board_group_store.gd')
    runtime = read('scripts/core/board_runtime.gd')
    snapshot = read('scripts/core/board_entity_snapshot.gd')
    assert 'var _by_entity: Dictionary' in store and 'var _members: Dictionary' in store
    assert 'groups.deserialize(' in runtime and 'groups.serialize()' in runtime
    assert 'snapshot.group_id = runtime.groups.raw_group' in snapshot
    assert 'runtime.groups.set_member(entity_id, group_id)' in snapshot

def test_group_commands_and_copy_remap():
    command = read('scripts/core/change_board_group_command.gd')
    paste = read('scripts/core/paste_board_objects_command.gd')
    assert 'func undo(' in command and 'runtime.groups.expand' in command
    assert 'group_map[source.group_id] = runtime.model.allocator.allocate()' in paste
    assert 'set_direction(connector_id' in paste

def test_group_routes_and_selection():
    board = read('scripts/board/native_board_view.gd')
    command = read('scripts/core/transform_entities_command.gd')
    assert '_group_drill_id' in board and 'if whole_group:' in board
    assert 'BoardGroupStore.translated_routes' in board
    assert 'before_routes' in command and 'after_routes' in command and 'BoardGroupStore.apply_routes' in command

def test_navigation_checks_save_and_self_reference():
    board = read('scripts/ui/board_screen.gd')
    navigate = board.split('func _navigate_to_board(', 1)[1].split('\nfunc ', 1)[0]
    assert 'session.save_now_sync()' in navigate and navigate.index('session.save_now_sync()') < navigate.index('board_switch_requested.emit')
    assert 'board_id == session.current_board_id' in board
    assert 'runtime.board_id' in read('scripts/core/paste_board_objects_command.gd')

def test_workspace_and_nonmodal_preview():
    board = read('scripts/ui/board_screen.gd')
    assert '[KEY_J, KEY_K, KEY_L, KEY_SEMICOLON]' in board
    assert 'set_navigation_only' in board and 'func _place_workspace' in board
    assert 'MOUSE_FILTER_IGNORE' in read('scripts/transform/content_transform_panel.gd')

def test_embedded_is_bounded_and_uses_shared_native_runtime():
    state = read('scripts/core/board_space_content.gd')
    editor = read('scripts/ui/embedded_board_editor.gd')
    board = read('scripts/ui/board_screen.gd')
    assert 'MAX_STROKE_BYTES' in state and 'ModuleStore.normalize_state' in state
    assert 'NativeBoardView.new()' in editor and 'SubViewport.new()' in editor
    assert 'editor.runtime.clipboard = session.runtime.clipboard' in board
    assert 'command.merge_enabled = false' in board
    assert 'board_spaces_smoke_test.gd' in read('tools/build_windows.ps1')
