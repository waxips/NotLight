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




