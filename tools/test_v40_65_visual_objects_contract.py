# SPDX-License-Identifier: GPL-3.0-or-later
"""Static integration contracts. Numerical and lifecycle tests run in Godot."""
from pathlib import Path
import json
ROOT = Path(__file__).resolve().parents[1]

def read(path):
    return (ROOT / path).read_text(encoding='utf-8')

def test_bounded_math_ast_and_no_script_execution():
    source = read('scripts/visual/function_graph.gd')
    assert 'MAX_SOURCE: int = 384' in source and 'MAX_OPERATIONS: int = 128' in source
    assert 'PlainMathParser.parse(input)' in source and 'SchoolMathLatexParser.parse(input)' in source
    assert 'MathContractV1.single_expression' in source
    assert 'Expression.new(' not in source and 'OS.execute(' not in source
    assert 'is_finite(mid)' in source and '_clip_segment' in source

def test_geometry_is_cached_with_a_bounded_build_budget():
    source = read('scripts/board/native_board_view.gd')
    assert '_visual_build_budget = 2' in source
    assert '_visual_cache.size() >= 48' in source
    assert '_camera_render_motion or _pointer_action != ACTION_NONE' in source
    assert '_shape_geometry_cache.size() >= 96' in source
    assert 'NotLightVisualRenderer.hit_shape' in read('scripts/core/board_hit_test_system.gd')

def test_native_types_use_module_store_not_external_packages():
    source = read('scripts/visual/visual_objects.gd')
    assert 'notlight.vector_shape' in source and 'notlight.function_graph' in source
    assert 'NotLightVisualObjects.normalized' in read('scripts/core/module_store.gd')
    assert 'not NotLightVisualObjects.is_native(module_id)' in read('scripts/core/board_document_schema.gd')
    assert 'NotLightVisualObjects.is_native' in read('scripts/core/board_space_content.gd')

def test_creation_menus_and_editors():
    board = read('scripts/ui/board_screen.gd')
    assert board.index('tools.add_child(_formula_button)') < board.index('tools.add_child(_shape_button)')
    assert '_shape_menu.id_pressed.connect(_on_shape_selected)' in board
    assert 'NotLightVisualObjects.GRAPH_ID' in read('scripts/ui/module_picker_panel.gd')
    assert 'NotLightVisualEditor.new()' in read('scripts/ui/embedded_board_editor.gd')
    assert 'graph.build(clean)' in read('scripts/visual/visual_editor.gd')

def test_all_shape_and_graph_keys_localized():
    kinds = 'rectangle square rounded ellipse circle triangle diamond polygon star line arrow'.split()
    for lang in ('ru','en','uk','be'):
        strings = json.loads(read(f'localization/core/{lang}.json'))['strings']
        assert all('visual.'+kind in strings for kind in kinds)
        assert all('visual.'+key in strings for key in ('graph','graph_invalid','graph_range','native_create','source'))

def test_runtime_gate_and_actual_regression_scenarios():
    assert 'visual_objects_smoke_test.gd' in read('tools/build_windows.ps1')
    smoke = read('tools/visual_objects_smoke_test.gd')
    assert 'No line across reciprocal pole' in smoke and 'Embedded graph' in smoke
    assert 'runtime.commands.undo(runtime)' in smoke and 'loaded.load_document' in smoke
