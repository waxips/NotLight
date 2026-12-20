# SPDX-License-Identifier: GPL-3.0-or-later
"""Offline asset and integration contracts. Godot executes the smoke tests on build."""
from pathlib import Path
import hashlib, struct, json
import pytest
ROOT=Path(__file__).resolve().parents[1]
def read(p): return (ROOT/p).read_text(encoding='utf-8-sig')
@pytest.mark.parametrize('name',[s+p for s in 'wb' for p in 'pnbrqk'])
def test_original_raster_resource(name):
    p=ROOT/f'assets/chess/{name}.png'; raw=p.read_bytes()
    assert raw[:8]==b'\x89PNG\r\n\x1a\n'
    assert struct.unpack_from('>IIBB',raw,16)==(320,320,8,6)
    assert f'preload("res://assets/chess/{name}.png")' in read('scripts/visual/chess_renderer.gd')

def test_unique_asset_set():
    paths=list((ROOT/'assets/chess').glob('*.png'))
    assert len(paths)==12 and len({hashlib.sha256(p.read_bytes()).digest() for p in paths})==12
    assert '.svg' not in read('scripts/visual/chess_renderer.gd')

def test_shared_quick_flip_uses_command_and_state():
    src=read('scripts/visual/visual_context_tools.gd')
    assert '_chess_flip.visible = kind == NotLightVisualObjects.CHESS_ID' in src
    assert 'NotLightChessModel.flipped(_view.visual_state(_id))' in src
    assert '_view.apply_visual_state(_id,state)' in src
    for p in ['scripts/ui/embedded_context_toolbar.gd','scripts/ui/board_screen.gd']:
        assert 'NotLightVisualContextTools.new()' in read(p)
    assert 'NotLightRichEditCommand.new' in read('scripts/board/native_board_view.gd').split('func apply_visual_state',1)[1].split('\nfunc ',1)[0]
    assert '63-i if flip else i' in read('scripts/visual/chess_renderer.gd')
    for loc in ['be','en','ru','uk']:
        strings=json.loads(read(f'localization/core/{loc}.json'))['strings']
        assert all(k in strings for k in ['chess.flip_board','geometry.right_only'])

def test_geometry_draw_and_hit_share_live_angles():
    r=read('scripts/visual/geometry_renderer.gd')
    assert r.count('angle_geometry(ps,item,ui)')==2
    assert 'if only_right and not right: return {}' in r
    assert 'atan2(' in r and 'layout.reserve_path(vertices,width)' in r
    assert 'layout.reserve_path(chevron,width)' in r
    assert 'shortest*0.52' in r
    m=read('scripts/visual/geometry_model.gd')
    assert 'func angle_right_only' in m and '"right_only"' in m
    assert 'geometry.right_only' in read('scripts/visual/geometry_editor.gd')

def test_local_label_limit_no_margin_fallback():
    r=read('scripts/visual/diagram_label_layout.gd')
    assert r.count('edge.distance_to(origin)>_max_leader')==2
    assert 'extent*0.16' in r and 'float(_fs)*4.0' in r
    assert 'lerpf(lo.x,hi.x,t)' not in r
    assert 'MAX_STROKE_PIECES: int = 12000' in r
