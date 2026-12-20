# SPDX-License-Identifier: GPL-3.0-or-later
"""Offline checks; actual drawing and theme layout require Godot 4.4.1."""
from pathlib import Path
import json, math
from validate_portable_board import validate_geometry, validate_stereometry
ROOT=Path(__file__).resolve().parents[1]
def read(p): return (ROOT/p).read_text(encoding='utf-8')
def test_shared_stroke_and_leader_contract():
    layout=read('scripts/visual/diagram_label_layout.gd')
    for key in ['reserve_segment','reserve_path','_stroke_free','_leader_free','_draw_leader','_edge_of_box']:
        assert 'func '+key in layout
    assert 'MAX_STROKE_PIECES' in layout and 'feature[0].lerp(feature[1],t)' in layout
    for name in ['geometry_renderer','stereometry_renderer']:
        source=read('scripts/visual/'+name+'.gd')
        assert 'layout.reserve_segment' in source and 'layout.reserve_path' in source
        assert 'item.get("feature",PackedVector2Array())' in source
    assert 'layout.reserve_path(vertices,width)' in read('scripts/visual/geometry_renderer.gd')
def test_editor_layout_and_theme():
    editor=read('scripts/visual/stereometry_editor.gd')
    assert editor.index('add_child(tab_strip)')<editor.index('add_child(_controls_scroll)')<editor.index('add_child(_canvas)')
    assert 'tabs_visible=false' in editor and 'StyleBoxEmpty.new()' in editor
    assert 'BoardColorPopover.new()' in editor and 'StereoColorButton extends Button' in editor
    assert 'func _set_expanded' in editor and '_controls_scroll.visible=not value' in editor
    assert '0.01,100,0.01,1' in editor
    assert '_stereo.setup(_state,self)' in read('scripts/visual/visual_editor.gd')
    theme=read('scripts/ui/notlight_theme.gd')
    assert '_configure_tabs_and_color(result)' in theme and '"PopupPanel"' in theme
    assert 'button.get_popup().theme=inherited' in read('scripts/ui/notlight_color_picker_style.gd')
def test_box_five_objects():
    bundle=json.loads(read('examples/stereometry_batch/Box_5_objects_UK.json'))
    items=bundle['objects']; assert len(items)==5 and bundle['schema']=='notlight.objects'
    state=items[0]['state']; validate_stereometry(state)
    for i in [1,2]: validate_geometry(items[i]['state'])
    p=state['points']; assert math.dist(p['A'],p['C'])==5
    assert math.dist(p['C'],p['C1'])==12 and math.dist(p['A'],p['C1'])==13
    assert math.dist(p['A'],p['C'])*math.dist(p['C'],p['C1'])==60
    assert '12}{13' in items[-1]['state']['source_latex']
