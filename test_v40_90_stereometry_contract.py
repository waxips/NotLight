# SPDX-License-Identifier: GPL-3.0-or-later
"""Offline contract/fixture validation. Actual GDScript is tested separately."""
from pathlib import Path
import math
import pytest
from validate_portable_board import validate_stereometry

ROOT = Path(__file__).resolve().parents[1]


@pytest.mark.parametrize("invalid", [
    {"points": {"A": [math.inf, 0, 0]}},
    {"points": {"A": [0, 0]}},
    {"elements": [{"kind": "face", "refs": ["A", "B", "A"]}]},
    {"elements": [{"kind": "segment", "refs": ["A", "X"]}]},
    {"hidden_labels": ["X"]},
    {"point_names": {"X": "unknown"}},
    {"zoom": math.nan},
    {"elements": [{"kind": "segment", "refs": ["A", "B"]}] * 641},
])
def test_constructed_model(invalid):
    state = {"version": 1, "points": {"A": [0, 0, 0], "B": [0, 1, 0], "C": [0, 0, 1]},
             "elements": [{"kind": "face", "refs": ["A", "B", "C"]}]}
    validate_stereometry(state)
    with pytest.raises(ValueError):
        validate_stereometry({**state, **invalid})


def test_integration():
    for name in ['scripts/visual/visual_objects.gd','scripts/visual/visual_editor.gd','scripts/ui/board_screen.gd','scripts/ui/embedded_board_editor.gd','scripts/ui/module_picker_panel.gd','scripts/visual/visual_context_tools.gd','scripts/board/native_board_view.gd']:
        assert 'STEREOMETRY_ID' in (ROOT/name).read_text(encoding="utf-8")
    r=(ROOT/'scripts/visual/stereometry_retained_card.gd').read_text(encoding="utf-8")
    assert 'not is_same(_stereo_state,state)' in r and 'not moving' in r and 'queue_redraw()' in r
    assert 'SubViewport' not in r and 'func _process' not in r
    assert 'stereometry_smoke_test.gd' in (ROOT/'tools/build_windows.ps1').read_text(encoding="utf-8")
