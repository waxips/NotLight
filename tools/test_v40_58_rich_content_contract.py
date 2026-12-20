# SPDX-License-Identifier: GPL-3.0-or-later
"""Static source and regex contracts. Godot runtime is tested separately."""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

def read(name):
    return (ROOT / name).read_text(encoding='utf-8')


def test_shared_math_scanner_protects_tilde_code():
    source = read('scripts/rich/rich_markup.gd')
    literal = re.search(r'pattern\.compile\(("(?:\\.|[^"\\])*")\)', source).group(1)
    pattern = re.compile(json.loads(literal))
    hits = list(pattern.finditer('~~~python\n$x$\n~~~ then $2x$'))
    assert len(hits) == 2
    assert hits[0].group(0).startswith('~~~')
    assert hits[1].group(4) == '2x'
    assert 'NotLightRichMarkup.segments(source)' in read('scripts/ai/notlight_ai_markup.gd')


def test_builtin_lifecycle_not_external_module_installation():
    assert 'CreateModuleCommand.new' in read('scripts/rich/rich_content_command.gd')
    assert 'not NotLightVisualObjects.is_native(module_id)' in read('scripts/core/board_document_schema.gd')
    assert 'runtime.begin_change_batch()' in read('scripts/rich/rich_edit_command.gd')
    assert 'runtime.model.modules.apply_record(_id, previous)' in read('scripts/rich/rich_edit_command.gd')


def test_clipboard_import_precedes_formula_without_bypassing_native_paste():
    board = read('scripts/ui/board_screen.gd')
    paste = board.split('func _paste_text_payload_at(', 1)[1].split('\nfunc ', 1)[0]
    assert paste.index('NotLightRichClipboard.detect') < paste.index('FormulaTextInputInterpreter.interpret')
    assert paste.index('FormulaTextInputInterpreter.interpret') < paste.index('paste_external_text')
    assert 'if source.length() > NotLightRichContent.MAX_SOURCE:' in read('scripts/rich/rich_clipboard.gd')


def test_new_content_uses_bounded_geometry_cache():
    board = read('scripts/board/native_board_view.gd')
    assert 'const MAX_RICH_LAYOUTS: int = 48' in board
    assert '_rich_layouts.size() >= MAX_RICH_LAYOUTS' in board
    assert '_camera_render_motion or _pointer_action != ACTION_NONE or _rich_build_budget <= 0' in board
    assert 'layout.draw_on(painter, screen_rect, Rect2(Vector2.ZERO, size))' in board
    layout = read('scripts/rich/rich_content_layout.gd')
    assert 'const MAX_MATH: int = 48' in layout
    assert 'service.request_texture' in layout


def test_ai_document_export_and_runtime_gate():
    assert 'NotLightAiAnswer.document_plan(answer)' in read('scripts/ai/notlight_ai_panel.gd')
    assert 'doc.math_segments()' in read('scripts/ai/notlight_ai_answer.gd')
    assert 'rich_content_smoke_test.gd' in read('tools/build_windows.ps1')
