# SPDX-License-Identifier: GPL-3.0-or-later
"""Scanner checks and source contracts; runtime assertions are in the Godot smoke test."""
import json
import re
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]

def read(name):
    return (ROOT / name).read_text(encoding='utf-8')

def test_image_reference_scanner_does_not_consume_math_or_code():
    source = read('scripts/rich/rich_markup.gd')
    pattern = re.compile(json.loads(re.search(r'pattern\.compile\(("(?:\\.|[^"\\])*")\)', source).group(1)))
    token = '![Plot](notlight://asset/image-1)'
    hits = list(pattern.finditer(f'`{token}` $x^2$ {token} ![x](https://example.com/a.png)'))
    assert len(hits) == 3
    assert hits[0].group() == f'`{token}`'
    assert hits[1].group(4) == 'x^2'
    assert hits[2].group() == token
    assert not pattern.search('![x](notlight://asset/../../file)')

def test_resource_closure_and_remap_are_explicit():
    source = read('scripts/core/board_document_schema.gd')
    assert 'NotLightRichContent.asset_references' in source
    assert 'NotLightRichContent.remap_image_references' in source
    assert '_embedded_contents(content)' in source
    assert 'NotLightRichContent.is_builtin' in source

def test_rich_image_geometry_and_decode_are_bounded():
    layout = read('scripts/rich/rich_content_layout.gd')
    assert 'const MAX_IMAGES: int = 24' in layout
    assert 'cache.has_request_capacity()' in layout
    assert 'cache.request_texture(id, 256.0)' in layout
    assert 'layout.prepare_images(_image_cache, 2)' in read('scripts/board/native_board_view.gd')

def test_async_cell_import_guards_source_and_selected_cell():
    editor = read('scripts/rich/rich_content_editor.gd')
    assert '_library.import_image(image)' in editor
    assert '_active_cell == _image_target and _cell.text == _image_target_text and _source.text == _image_target_source' in editor
    assert 'not _image_job.is_empty()' in editor

def test_spatial_plan_uses_native_snapshots_and_guards_external_links():
    plan = read('scripts/transform/spatial_content_plan.gd')
    assert 'BoardEntitySnapshot.capture' in plan
    assert 'snap.restore(plan.child)' in plan
    assert 'return external_links.is_empty() and not locked' in plan
    assert 'NotLightBoardSpaceContent.allows_entity' in plan
    assert 'now.data_payload != old.data_payload' in plan

def test_spatial_commit_is_one_command_and_preview_is_read_only():
    cmd = read('scripts/transform/spatial_content_command.gd')
    assert cmd.index('if not _create.execute(runtime)') < cmd.index('if _replace and not _delete.execute(runtime)')
    assert '_create.undo(runtime)' in cmd
    assert '_delete.undo(runtime)' in cmd
    preview = read('scripts/transform/content_preview.gd')
    assert 'view.set_spatial_input_suspended(true)' in preview
    assert 'view.set_external_keyboard_input_owned(true)' in preview
    assert 'rich_image_spatial_smoke_test.gd' in read('tools/build_windows.ps1')
