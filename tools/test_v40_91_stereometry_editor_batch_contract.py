# SPDX-License-Identifier: GPL-3.0-or-later
"""Offline data + integration assertions. Godot smoke test is separate."""
from pathlib import Path
import copy
import json
import math
import hashlib
import pytest
from validate_portable_board import validate_geometry, validate_stereometry, canonical_dependencies, HEADER
from migrate_v40_90_native_stereometry import migrate_bytes, OLD, NEW
ROOT=Path(__file__).resolve().parents[1]
EX=ROOT/'examples/stereometry_batch'

def read(name):return (ROOT/name).read_text(encoding='utf-8')
def bundle():return json.loads((EX/'Pyramid_6_objects_UK.json').read_text(encoding='utf-8'))

def test_namespace_preserves_external_sdk():
    assert f'"{NEW}"' in read('scripts/visual/visual_objects.gd')
    assert f'"{NEW}"' in read('scripts/visual/stereometry_model.gd')
    assert json.loads(read('sdk/notlight_module_api_v1.json'))['module_id_example']==OLD
    assert 'not NotLightVisualObjects.is_native("notlight.stereometry")' in read('tools/stereometry_smoke_test.gd')

def test_three_batch_transports_and_math():
    entries=bundle()['objects']; assert len(entries)==6
    decoder=json.JSONDecoder(); text=(EX/'Pyramid_6_objects_consecutive_UK.txt').read_text(); stream=[]
    while text.strip():
        item,end=decoder.raw_decode(text.lstrip()); stream.append(item); text=text.lstrip()[end:]
    assert stream==entries
    assert json.loads((EX/'Pyramid_2_models_array_UK.json').read_text())==entries[:2]
    for item in entries:
        if item.get('module_id')==NEW:validate_stereometry(item['state'])
        if item.get('module_id')=='notlight.geometry':validate_geometry(item['state'])
    p=entries[0]['state']['points']; dist=lambda a,b:math.dist(p[a],p[b])
    assert math.isclose(dist('A','B'),6*math.sqrt(2)) and math.isclose(dist('A','C'),12)
    assert math.isclose(dist('A','O'),6) and math.isclose(dist('A','S'),10) and math.isclose(dist('S','O'),8)
    assert math.isclose(dist('A','B')**2*dist('S','O')/3,192)
    assert '192' in entries[4]['state']['source'] and '192' in entries[5]['state']['source_latex']

def test_editor_and_retained_contracts():
    editor=read('scripts/visual/stereometry_editor.gd')
    for key in ['_build_bodies','_build_points','_build_constructions','_build_appearance','_duplicate_body','_delete_body','_apply_body','_undo_edit','_pick','_zoom_by','_tab_changed','_source_changed']:
        assert 'func '+key in editor
    assert '-delta.x*0.5' in editor and '+delta.y*0.5' in editor
    assert 'fit_to_longest_item=false' in editor and 'TabContainer.new()' in editor
    renderer=read('scripts/visual/stereometry_renderer.gd'); planar=read('scripts/visual/geometry_renderer.gd')
    assert 'NotLightDiagramLabelLayout' in renderer and 'NotLightDiagramLabelLayout' in planar
    assert 'layout.reserve_path(vertices,width)' in planar
    assert 'bounds.get_center()' in renderer and 'edge["smooth"]' in renderer
    retained=read('scripts/visual/stereometry_retained_card.gd')
    assert 'func _process' not in retained and 'SubViewport' not in retained

def test_batch_contract():
    for path in ('scripts/ui/board_screen.gd','scripts/ui/embedded_board_editor.gd'):
        text=read(path)
        assert 'NotLightVisualObjects.clipboard_objects(text)' in text
        assert 'NotLightPasteJsonObjectsCommand.new' in text
        assert 'selection.set_many(batch.created_ids)' in text
    command=read('scripts/core/paste_json_objects_command.gd')
    assert 'row_height=maxf' in command and 'cursor.x+=sizes[i].x+32.0' in command
    assert 'completed[i].undo(runtime)' in command and 'func undo(' in command
    parser=read('scripts/visual/visual_objects.gd')
    assert 'MAX_CLIPBOARD_BATCH: int = 32' in parser and 'MAX_CLIPBOARD_BATCH_CHARS: int = 1048576' in parser
    assert '_split_object_stream' in parser and 'if item.is_empty(): return []' in parser

def test_migration_only_native_shaped_records():
    item=copy.deepcopy(bundle()['objects'][0]); item['module_id']=OLD
    experimental={'schema':'notlight.object','version':1,'module_id':OLD,'state':{'experimental':True}}
    result,count=migrate_bytes(json.dumps([item,experimental]).encode())
    objects=json.loads(result)
    assert count==1 and objects[0]['module_id']==NEW and objects[1]==experimental

def test_package_migration_preserves_payload_and_hash():
    native=bundle()['objects'][0]['state']; record={'module_id':OLD,'state_schema_version':1,'instance_state':native}
    child={'schema':'notlight.board','schema_version':13,'content':{'module_objects':[copy.deepcopy(record)]}}
    doc={'schema':'notlight.board','schema_version':13,'content':{'module_objects':[record,{'module_id':'notlight.embedded_board','state_schema_version':1,'instance_state':{'document':child}}]}}
    blob=b'notlight test payload'; manifest={'schema':'notlight.portable_package','schema_version':2,'container_version':1,'package_type':'board','board':{'document':doc,'module_dependencies':canonical_dependencies(doc)},'payloads':[{'byte_size':len(blob),'sha256':hashlib.sha256(blob).hexdigest()}]}
    raw=json.dumps(manifest).encode(); package=HEADER.pack(b'NLTPKG01',1,len(raw),hashlib.sha256(raw).digest())+raw+blob
    result,count=migrate_bytes(package); _,_,size,digest=HEADER.unpack_from(result); raw2=result[HEADER.size:HEADER.size+size]
    assert count==2 and hashlib.sha256(raw2).digest()==digest and result[HEADER.size+size:]==blob
    new=json.loads(raw2)['board']; assert new['module_dependencies']==canonical_dependencies(new['document'])
    assert new['document']['content']['module_objects'][1]['instance_state']['document']['content']['module_objects'][0]['module_id']==NEW
    with pytest.raises(ValueError):migrate_bytes(package[:-1]+b'x')
