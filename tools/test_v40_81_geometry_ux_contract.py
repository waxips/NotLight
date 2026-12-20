# SPDX-License-Identifier: GPL-3.0-or-later
"""Static source contracts; numerical and interaction smoke checks run under Godot."""
from pathlib import Path
import json
ROOT=Path(__file__).resolve().parents[1]
def read(path): return (ROOT/path).read_text(encoding='utf-8')

def test_geometry_retains_commands_during_camera_motion():
    card=read('scripts/visual/geometry_retained_card.gd')
    assert 'if _state.is_empty() or not moving:' in card
    assert 'not is_same(_state,state)' in card
    assert 'queue_redraw()' in card and card.count('queue_redraw()')==1
    assert 'scale = Vector2.ONE * (zoom_value / density)' in card
    board=read('scripts/board/native_board_view.gd')
    assert 'not is_same(geometry.get("state"),state)' in board
    assert 'geometry["state"] = state' in board
    assert '_geometry_cache.size() >= 64' in board
    assert '_hide_unused_geometry_cards()' in board
    assert '_hide_unused_visual_paint_cards()' in board
    assert 'move_child(geometry_card,draw_index)' in board
    assert 'move_child(paint_card,draw_index)' in board
    assert 'moving or _visual_build_budget <= 0' in board

def test_geometry_grid_shared_texture_and_vector_curves():
    renderer=read('scripts/visual/geometry_renderer.gd')
    grid=renderer.split('static func draw_grid',1)[1].split('static func draw(canvas:',1)[0]
    assert 'if _grid_texture==null:' in grid
    assert 'canvas.draw_texture_rect(_grid_texture,rect,false,color)' in grid
    assert 'draw_circle(' not in grid
    assert 'canvas.draw_polyline(vertices,color,width,true)' in renderer
    assert 'path(canvas,arc,color,width,dashed)' in renderer
    assert 'hit_element(' in renderer

def test_empty_canvas_direct_construction_and_source_guard():
    editor=read('scripts/visual/geometry_editor.gd')
    assert 'editor.add_construction_point(NotLightGeometryRenderer.unproject(event.position,map))' in editor
    assert 'if count>0 and _selected.size()==count: finish(kind)' in editor
    assert 'for id: String in _pending_points: state["points"].erase(id)' in editor
    assert 'func undo_edit()' in editor and 'func cancel_pending()' in editor
    assert 'if not _source_valid and index!=2:' in editor
    assert ('InspectorTextEdit' in editor or 'NoteCodeEdit' in editor) and 'BoardColorPopover.new()' in editor
    for p in ['scripts/ui/board_screen.gd','scripts/ui/embedded_board_editor.gd','scripts/rich/rich_content_editor.gd']:
        assert 'NotLightGeometryModel.empty()' in read(p)

def test_geometry_localized_guidance_and_pager():
    keys=['build_tab','style_tab','tool','style_target','new_elements','help_circle_0','help_circle_1','help_polygon','help_projection_2','help_intersection_3','help_bisector_2','restore_source']
    for lang in ['en','ru','uk','be']:
        strings=json.loads(read(f'localization/core/{lang}.json'))['strings']
        assert all('geometry.'+key in strings for key in keys)
        assert 'hub.pager.page' in strings
    hub=read('scripts/ui/hub_screen.gd')
    assert 'HubPagerPanel' in hub and 'Control.SIZE_SHRINK_CENTER' in hub
    assert '_boards_pager.visible = page_count > 1' in hub
    assert '_boards_previous_button.disabled = _board_page_index == 0' in hub
    assert '_boards_load_more_button.disabled = _board_page_index + 1 >= page_count' in hub

def test_runtime_smoke_covers_new_paths():
    smoke=read('tools/visual_objects_smoke_test.gd')
    for label in ('Geometry pan and zoom reuse retained draw','Geometry settled zoom updates density once','Circle second click completes construction','Undo removes circle and auto-created points together','Invalid source cannot silently leave the source tab'):
        assert label in smoke
