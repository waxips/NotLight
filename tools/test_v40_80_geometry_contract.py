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
