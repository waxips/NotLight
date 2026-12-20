# SPDX-License-Identifier: GPL-3.0-or-later
"""Static integration contracts; executable behavior is covered in rich_content_smoke_test.gd."""
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]

def read(name):
    return (ROOT / name).read_text(encoding='utf-8')

def test_transformations_have_no_ai_dependency():
    for path in (ROOT / 'scripts/transform').glob('*.gd'):
        assert 'NotLightAi' not in path.read_text(encoding='utf-8')
    wire = read('scripts/ai/notlight_ai_plan.gd')
    assert 'NotLightContentPlan' in wire
    assert 'MAX_ITEMS: int = 12' in wire

def test_extraction_respects_structure_and_code():
    parser = read('scripts/transform/content_transformations.gd')
    assert 'for block: NotLightRichContent.Block in doc.blocks' in parser
    assert 'NotLightRichMarkup.cell_segments(cell)' in parser
    assert 'seen.has(content)' in parser
    assert 'content.begins_with("```")' in parser
    assert 'MAX_LOCAL_ITEMS' in parser and 'MAX_LOCAL_TOTAL_CHARS' in parser

def test_preview_and_transaction_share_dimensions():
    for file in ('content_plan', 'content_preview'):
        assert 'document.apply_dimensions(item.dimensions)' in read(f'scripts/transform/{file}.gd')
    command = read('scripts/transform/content_create_command.gd')
    assert 'copied.dimensions = item.dimensions.duplicate(true)' in command
    assert 'item.kind == &"table", item.dimensions' in command
    panel = read('scripts/transform/content_transform_panel.gd')
    assert panel.index('_plan.is_space_free(_runtime)') < panel.index('_session.execute_command(command)')
    assert '_source_snapshot' in panel and '_preview.show_plan(_board, null)' in panel

def test_special_paste_keeps_plain_native_and_history():
    board = read('scripts/ui/board_screen.gd')
    assert 'NativeBoardView.INTERNAL_CLIPBOARD_MARKER' in board
    assert 'make_paste_command_at(world_position)' in board
    assert '_transform_panel.history_requested.connect' in board
    assert 'key_event.alt_pressed and key_event.shift_pressed and key_event.keycode == KEY_V' in board
    assert 'item.literal = true' in read('scripts/transform/content_transformations.gd')

def test_table_editor_has_no_native_window_and_centers_preview():
    editor = read('scripts/rich/rich_content_editor.gd')
    assert 'extends Control' in editor and 'CenterContainer.new()' in editor
    assert 'SettingsModalPanel' in editor and '_warmup.schedule' in editor
    assert editor.index('header.add_child(close)') > editor.index('header.add_child(heading)')
    assert 'popup_centered' not in editor

def test_hub_exit_preserves_normal_save_path():
    board = read('scripts/ui/board_screen.gd')
    settings = read('scripts/ui/settings_dialog.gd')
    assert '_settings_dialog.hub_requested.connect(_request_back)' in board
    assert 'var allow_hub_exit: bool = false' in settings and 'if allow_hub_exit:' in settings
    assert 'if not session.close_board(true):' in read('scripts/app/app_root.gd')
