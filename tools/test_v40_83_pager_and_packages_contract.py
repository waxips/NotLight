# SPDX-License-Identifier: GPL-3.0-or-later
from pathlib import Path
import hashlib
import json
import struct
import pytest
from validate_portable_board import inspect_package, canonical_dependencies

ROOT = Path(__file__).resolve().parents[1]
EXAMPLES = ROOT / 'examples'
NMT = EXAMPLES / 'NotLight_NMT_2026_Geometry_Fixed_v40_83_UK.notlight-board'
WAVES = EXAMPLES / 'NotLight_Waves_and_Sound_Lab_UK.notlight-board'


def test_pager_overlay_is_not_a_layout_row():
    source = (ROOT / 'scripts/ui/hub_screen.gd').read_text(encoding='utf-8')
    page = source.split('func _build_boards_page', 1)[1].split('func _build_library_page', 1)[0]
    assert 'board_viewport.add_child(scroll)' in page
    assert 'scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)' in page
    assert 'board_viewport.add_child(_boards_pager)' in page
    assert 'page.add_child(_boards_pager)' not in page and 'pager_slot' not in page
    assert 'board_viewport.mouse_filter = Control.MOUSE_FILTER_IGNORE' in page
    assert '_boards_pager.mouse_filter = Control.MOUSE_FILTER_STOP' in page
    assert 'Control.PRESET_CENTER_BOTTOM' in page
    position = source.split('func _position_boards_pager()', 1)[1].split('func _reset_board_paging_and_render', 1)[0]
    assert '_boards_scroll_margin.add_theme_constant_override("margin_bottom"' in position
    assert 'if _boards_pager.visible else 12' in position


def test_packages_have_canonical_dependencies_and_complete_payloads():
    nmt = inspect_package(NMT)
    assert nmt['counts']['notlight.embedded_board'] == 22
    assert nmt['counts']['notlight.geometry'] == 8
    assert nmt['assets'] == 0
    waves = inspect_package(WAVES)
    assert waves['assets'] == 5
    assert all(waves['counts'][key] > 0 for key in ('image', 'audio', 'video', 'pdf', 'note_portal', 'embedded_geometry', 'embedded_graph', 'connector'))


def test_previous_dependency_error_is_rejected_even_with_valid_checksum(tmp_path):
    data = NMT.read_bytes()
    _, _, size, _ = struct.unpack_from('<8sIQ32s', data)
    manifest = json.loads(data[52:52 + size])
    board = manifest['board']
    expected = canonical_dependencies(board['document'])
    assert any(dep['module_id'] == 'notlight.geometry' for dep in expected)
    board['module_dependencies'] = [dep for dep in expected if dep['module_id'] != 'notlight.geometry']
    raw = json.dumps(manifest, ensure_ascii=False).encode()
    bad = tmp_path / 'stale.notlight-board'
    bad.write_bytes(struct.pack('<8sIQ32s', b'NLTPKG01', 1, len(raw), hashlib.sha256(raw).digest()) + raw)
    with pytest.raises(ValueError, match='module dependency list'):
        inspect_package(bad)
