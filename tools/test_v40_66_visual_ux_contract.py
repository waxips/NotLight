# SPDX-License-Identifier: GPL-3.0-or-later
"""Static source integration guards; actual input/render tests require Godot."""
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]

def read(name):
    return (ROOT / name).read_text(encoding='utf-8')

def test_drag_creation_and_modifiers():
    board = read('scripts/board/native_board_view.gd')
    assert 'func begin_shape_placement' in board and '_shape_drag_state()' in board
    assert 'event.shift_pressed' in board and 'event.alt_pressed' in board
    assert 'CreateModuleCommand.new(bounds, NotLightVisualObjects.SHAPE_ID' in board
    assert 'begin_shape_placement' in read('scripts/ui/embedded_board_editor.gd')

def test_shared_shape_context_and_centered_label():
    for path in ('scripts/ui/board_screen.gd', 'scripts/ui/embedded_context_toolbar.gd'):
        assert 'NotLightVisualContextTools.new()' in read(path)
    assert 'NotLightEmbeddedContextToolbar.new()' in read('scripts/ui/embedded_board_editor.gd')
    renderer = read('scripts/visual/visual_renderer.gd')
    assert 'paragraph.alignment = HORIZONTAL_ALIGNMENT_CENTER' in renderer
    assert 'box.get_center().y - paragraph.get_size().y * 0.5' in renderer
    assert '_label_layouts.size() >= 96' in renderer

def test_local_camera_and_undo_coalescing():
    board = read('scripts/board/native_board_view.gd')
    assert 'func _zoom_graph' in board and 'func _pan_graph' in board
    assert '_graph_wheel_idle >= 0.20' in board
    assert 'NotLightRichEditCommand.new(id, old, next' in board
    assert 'Rect2(-limits.size * 0.5, limits.size)' in read('scripts/visual/visual_objects.gd')

def test_adaptive_geometry_is_bounded():
    graph = read('scripts/visual/function_graph.gd')
    assert 'depth < 6 and _sample_budget >= 2' in graph
    assert '_sample_budget = 384 if interactive else 3072' in graph
    assert '_clip_segment' in graph and 'is_finite(mid)' in graph

def test_embedded_graph_transport_and_editor():
    visual = read('scripts/visual/visual_objects.gd')
    assert 'encoded.length() <= 4096' in visual and 'encoded.hex_decode()' in visual
    assert 'notlight://graph/' in read('scripts/rich/rich_markup.gd')
    editor = read('scripts/rich/rich_content_editor.gd')
    assert 'func _paste_cell_graph' in editor and 'func _remove_cell_graph' in editor
    assert 'func _write_cell_graph' in editor
    layout = read('scripts/rich/rich_content_layout.gd')
    assert 'MAX_GRAPHS: int = 8' in layout and 'NotLightVisualRenderer.draw_graph' in layout

def test_runtime_regression_scenarios_present():
    smoke = read('tools/visual_objects_smoke_test.gd')
    for scenario in ('Centered proportional drag','Centered shape label','Center preserves zoom','Graph state transport','Graph layout operation'):
        assert scenario in smoke
