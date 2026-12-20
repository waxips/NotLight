# SPDX-License-Identifier: GPL-3.0-or-later
import json
from pathlib import Path
from xml.etree import ElementTree as ET
import pytest
from validate_portable_board import validate_chess
ROOT=Path(__file__).resolve().parents[1]
def read(p): return (ROOT/p).read_text(encoding='utf-8-sig')

def test_lean_first_start_keeps_compute_and_never_ocr():
    s=read('tools/release/SETUP_WINDOWS_DEPENDENCIES.ps1')
    assert 'schema_version = 8' in s and 'INSTALL_RUNTIME.ps1' in s
    assert 'INSTALL_CPU_RUNTIME.ps1' not in s and 'ensure_windows.ps1' not in s
    assert 'Test-NotLightSeshatFiles' not in s and 'PP-FormulaNet_plus-S' not in s
    assert 'optional_features_windows.ps1' in read('tools/package_export_runtime_windows.ps1')
    assert 'Copy-CleanDirectory $seshatSource $seshatDest' not in read('tools/package_export_runtime_windows.ps1')

def test_async_manager_and_owned_removal():
    manager=read('scripts/platform/optional_features.gd'); worker=read('tools/optional_features_windows.ps1')
    assert 'OS.create_process' in manager and 'OS.execute(' not in manager
    assert 'OS.is_process_running' in manager and 'prepare_optional_change' in manager
    assert 'ValidateSet(\'ocr\',\'seshat\')' in worker
    assert 'Assert-PlainTree' in worker and 'ReparsePoint' in worker and 'Threading.Mutex' in worker
    assert "'python','model','cache'" in worker and 'python_compute' not in worker
    assert '-TemporaryWorkspace' in worker

def test_recognition_actions_and_settings():
    board=read('scripts/ui/board_screen.gd');settings=read('scripts/ui/settings_dialog.gd')
    for method,key in [('action_create_handwritten_formula','seshat'),('action_recognize_selected_strokes','seshat'),('action_recognize_formula_clipboard','ocr')]:
        body=board.split('func '+method+'(',1)[1].split('\nfunc ',1)[0]
        assert 'optional.need_'+key in body and 'return false' in body
    assert 'const PAGE_OPTIONAL: int = 8' in settings
    assert 'if _current_page == PAGE_OPTIONAL: return' in settings
    assert 'progress.indeterminate = true' in settings
    assert 'refresh_optional_runtime' in read('scripts/handwriting/handwritten_math_recognition_service.gd')

def test_chess_example_and_native_registration():
    samples=json.loads(read('examples/chess_positions.json'))['objects']
    assert len(samples)==3
    for item in samples:
        assert item['module_id']=='notlight.native.chess';validate_chess(item['state'])
    for path in ['scripts/visual/visual_objects.gd','scripts/visual/visual_editor.gd','scripts/ui/module_picker_panel.gd','scripts/ui/embedded_board_editor.gd','scripts/ui/board_screen.gd','scripts/board/native_board_view.gd']:
        assert 'CHESS_ID' in read(path)
    for side in 'wb':
        for piece in 'pnbrqk':
            assert (ROOT/f'assets/chess/{side}{piece}.png').read_bytes().startswith(b'\x89PNG\r\n\x1a\n')
    assert (ROOT/'assets/chess/walnut.webp').is_file()

@pytest.mark.parametrize('fen',['9/8/8/8/8/8/8/8 w - - 0 1','8/8/8/8/8/8/8/44 w - - 0 1','8/8/8/8/8/8/8/8 z - - 0 1','8/8/8/8/8/8/8/8 w KKK - 0 1','8/8/8/8/8/8/8/8 w - e4 0 1'])
def test_bad_fen(fen):
    with pytest.raises(Exception): validate_chess({'fen':fen})
