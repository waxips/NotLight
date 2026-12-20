# SPDX-License-Identifier: GPL-3.0-or-later
"""Static integration contracts. Geometry and UI commands are tested in Godot smoke scripts."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

def read(name):
    return (ROOT / name).read_text(encoding='utf-8')

def test_cell_ink_box_centered_both_axes():
    layout = read('scripts/rich/rich_content_layout.gd')
    assert 'content_bounds.merge(ops[index].rect)' in layout
    assert 'ops[start].rect.position.x = pos.x + 10.0' in layout
    assert 'ops[start].rect.size.x = cell_width - 20.0' in layout
    assert 'backgrounds[col].rect.get_center().y - cell_content_bounds[col].get_center().y' in layout
    assert 'Formula not centered in actual cell' in read('tools/rich_content_smoke_test.gd')

def test_local_overlay_does_not_change_subviewport_layout():
    editor = read('scripts/ui/embedded_board_editor.gd')
    assert '_surface.add_child(_container)' in editor
    assert '_surface.add_child(_context_toolbar)' in editor
    assert 'board_view.context_anchor_changed.connect(_context_toolbar.set_selection_anchor)' in editor
    assert '_surface.visible = not show_picker' in editor
    assert '_context_toolbar.has_open_popup()' in editor

def test_context_local_commands_and_guard():
    toolbar = read('scripts/ui/embedded_context_toolbar.gd')
    for cmd in ('UpdateStrokeStyleCommand', 'UpdateTextPropertiesCommand', 'UpdateFormulaCommand', 'UpdateConnectorCommand', 'ChangeBoardGroupCommand'):
        assert cmd in toolbar
    assert '_runtime.selection.get_selected_ids() == _built_ids' in toolbar
    assert 'not _runtime.model.transforms.is_locked(id)' in toolbar
    assert '_runtime.commands.execute(' in toolbar
    assert 'BoardScreen' not in toolbar
    assert 'Local group serialized' in read('tools/board_spaces_smoke_test.gd')

def test_grouping_via_buttons_and_shortcuts():
    toolbar = read('scripts/ui/embedded_context_toolbar.gd')
    for key in ('spaces.group', 'spaces.ungroup', 'spaces.detach'):
        assert key in toolbar
    editor = read('scripts/ui/embedded_board_editor.gd')
    assert 'KEY_G:' in editor and 'ChangeBoardGroupCommand.new' in editor
    assert '_context_toolbar.refresh()' in editor

def test_vertical_drawing_palette_horizontal_stroke_and_preset_preservation():
    palette = read('scripts/ui/drawing_tool_palette.gd')
    assert '_content = VBoxContainer.new()' in palette
    assert 'PANEL_MAX_WIDTH: float = 388.0' in palette
    assert 'ScrollContainer.SCROLL_MODE_AUTO' in palette
    assert 'save_user_drawing_preset' in palette and 'delete_user_drawing_preset' in palette
    toolbar = read('scripts/ui/stroke_context_toolbar.gd')
    assert 'var row: HBoxContainer' in toolbar
    assert 'assets/icons/copy.svg' in toolbar and 'assets/icons/trash.svg' in toolbar
