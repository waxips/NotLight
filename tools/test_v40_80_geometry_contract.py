# SPDX-License-Identifier: GPL-3.0-or-later
"""Static integration and binary fixture checks, not a Godot runtime test."""
from pathlib import Path
import hashlib, json, re, struct
ROOT=Path(__file__).resolve().parents[1]
def read(path): return (ROOT/path).read_text(encoding='utf-8')
def test_shared_geometry_model_and_renderer():
    model=read('scripts/visual/geometry_model.gd')
    assert 'MAX_POINTS: int = 64' in model and 'MAX_ELEMENTS: int = 96' in model
    for x in ('midpoint','projection','intersection','bisector','normalize','resolve','from_token'):
        assert x in model
    for path in ('scripts/board/native_board_view.gd','scripts/rich/rich_content_layout.gd','scripts/visual/geometry_editor.gd'):
        assert 'NotLightGeometryRenderer.draw' in read(path)
    assert 'or module_id == GEOMETRY_ID' in read('scripts/visual/visual_objects.gd')
def test_all_editor_paths():
    for path in ('scripts/ui/board_screen.gd','scripts/ui/embedded_board_editor.gd','scripts/ui/module_picker_panel.gd'):
        assert 'NotLightVisualObjects.GEOMETRY_ID' in read(path)
    rich=read('scripts/rich/rich_content_editor.gd')
    assert 'NotLightVisualEditor.new()' in rich and '_write_visual_embed' in rich
    assert 'notlight://geometry/' in read('scripts/rich/rich_markup.gd')
def test_demo_header_dependencies_and_rich_tokens():
    data=(ROOT/'examples/NotLight_Native_Geometry_Demo_UK.notlight-board').read_bytes()
    magic,v,n,h=struct.unpack_from('<8sIQ32s',data)
    assert magic==b'NLTPKG01' and v==1 and n==len(data)-52 and hashlib.sha256(data[52:]).digest()==h
    b=json.loads(data[52:])['board']; d=b['document']; records=d['content']['module_objects']
    assert b['module_dependencies']==[{'module_id':mid,'state_schema_versions':[1]} for mid in sorted({r['module_id'] for r in records})]
    assert len({x['id'] for x in d['core']['entities']})==len(d['core']['entities'])
    for r in records:
        s=r['instance_state']
        if r['module_id']=='notlight.geometry':
            assert all(p in s['points'] for item in s['elements'] for p in item['refs'])
        if r['module_id'].startswith('notlight.rich-'):
            tokens=re.findall(r'!\[(graph|geometry)\]\(notlight://\1/([0-9a-f]+)\)',s['source'])
            assert {k for k,_ in tokens}=={'graph','geometry'}
            for k,t in tokens:
                assert len(t)<=(16000 if k=='geometry' else 4096)
                assert json.loads(bytes.fromhex(t))
