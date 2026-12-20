# SPDX-License-Identifier: GPL-3.0-or-later
"""Offline contract/fixture validation. Actual GDScript is tested separately."""
from pathlib import Path
import copy
import json
import math
import pytest
from validate_portable_board import validate_stereometry, validate_geometry

ROOT=Path(__file__).resolve().parents[1]
EXAMPLES=ROOT/'examples/stereometry_objects'

def load(name): return json.loads((EXAMPLES/name).read_text(encoding='utf-8'))['state']

def test_fixtures():
    files=list(EXAMPLES.glob('*.json'))
    assert len(files)==9
    for f in files:
        raw=json.loads(f.read_text(encoding='utf-8'))
        assert raw['schema']=='notlight.object' and raw['version']==1
        assert f.stat().st_size<120000
        (validate_stereometry if raw['module_id']=='notlight.native.stereometry' else validate_geometry)(raw['state'])

def test_nmt_prism_exact_geometry():
    p=load('01_NMT21_prism.json')['points']
    d1,d2,h=math.dist(p['A'],p['C']),math.dist(p['B'],p['D']),math.dist(p['A'],p['A1'])
    assert math.isclose(d1,30) and math.isclose(d2,10*math.sqrt(3)) and math.isclose(h,8*math.sqrt(3))
    assert math.isclose(d1*h,240*math.sqrt(3)) and math.isclose(d1*d2*h/2,3600)
    a,b,d=p['A'],p['B'],p['D']; ab=[v-u for u,v in zip(a,b)]; ad=[v-u for u,v in zip(a,d)]
    assert math.isclose(sum(x*y for x,y in zip(ab,ad))/(math.dist(a,b)*math.dist(a,d)),0.5)

def test_ce_sphere_exact_geometry():
    p=load('10_CE_B20_sphere.json')['points']
    assert all(math.isclose(math.dist(p[a],p[b]),n) for a,b,n in [('A','B',13),('A','C',14),('B','C',15),('O','M',3)])
    assert all(math.isclose(math.dist(p['M'],p[k]),65/8) and math.isclose(64*math.dist(p['O'],p[k])**2,4801) for k in ['A','B','C'])

def test_vector_and_cube_geometry():
    p=load('07_NMT08_vector.json')['points']
    assert [b-a for a,b in zip(p['K'],p['L'])]==[-4,0,-4]
    p=load('08_cube_section.json')['points']
    assert math.isclose(math.dist(p['A'],p['C1']),6*math.sqrt(3))
    assert math.isclose(math.dist(p['A'],p['B'])*math.dist(p['A'],p['D1']),36*math.sqrt(2))

def test_invalid_fixtures():
    base=load('01_NMT21_prism.json')
    for mutate in [lambda s:s['points'].update(A=[math.inf,0,0]),lambda s:s['elements'][0].update(refs=['A','A','B']),lambda s:s['elements'][0].update(refs=['A','B','missing']),lambda s:s.update(pitch=float('nan')),lambda s:s.update(hidden_labels=['missing']),lambda s:s.update(version=2)]:
        raw=copy.deepcopy(base); mutate(raw)
        with pytest.raises(ValueError): validate_stereometry(raw)

def test_integration():
    for name in ['scripts/visual/visual_objects.gd','scripts/visual/visual_editor.gd','scripts/ui/board_screen.gd','scripts/ui/embedded_board_editor.gd','scripts/ui/module_picker_panel.gd','scripts/visual/visual_context_tools.gd','scripts/board/native_board_view.gd']:
        assert 'STEREOMETRY_ID' in (ROOT/name).read_text()
    r=(ROOT/'scripts/visual/stereometry_retained_card.gd').read_text()
    assert 'not is_same(_stereo_state,state)' in r and 'not moving' in r and 'queue_redraw()' in r
    assert 'SubViewport' not in r and 'func _process' not in r
    assert 'stereometry_smoke_test.gd' in (ROOT/'tools/build_windows.ps1').read_text()
