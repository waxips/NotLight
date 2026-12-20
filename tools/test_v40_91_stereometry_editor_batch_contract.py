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

def test_namespace_preserves_external_sdk():
    assert f'"{NEW}"' in read('scripts/visual/visual_objects.gd')
    assert f'"{NEW}"' in read('scripts/visual/stereometry_model.gd')
    assert json.loads(read('sdk/notlight_module_api_v1.json'))['module_id_example']==OLD
    assert 'not NotLightVisualObjects.is_native("notlight.stereometry")' in read('tools/stereometry_smoke_test.gd')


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


