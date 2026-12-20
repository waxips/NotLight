# SPDX-License-Identifier: GPL-3.0-or-later
from pathlib import Path
import copy
import pytest
from validate_portable_board import validate_timeline, inspect_package
ROOT=Path(__file__).resolve().parents[1]

def test_timeline_integration():
    for p in ['scripts/ui/module_picker_panel.gd','scripts/ui/embedded_board_editor.gd','scripts/ui/board_screen.gd','scripts/visual/visual_editor.gd','scripts/rich/rich_content_editor.gd','scripts/board/native_board_view.gd']:
        assert 'TIMELINE_ID' in (ROOT/p).read_text()
    assert 'notlight://timeline/' in (ROOT/'scripts/rich/rich_markup.gd').read_text()
    assert 'NotLightTimelineRenderer.draw' in (ROOT/'scripts/rich/rich_content_layout.gd').read_text()
    s=(ROOT/'tools/build_windows.ps1').read_text()
    assert s.index('timeline_smoke_test.gd')<s.index('Starting synchronous Godot export')

def test_timeline_validation():
    sample={'version':1,'tracks':['A','B'],'events':[{'time':1,'end':2,'track':1,'title':'T','blocks':[{'kind':'text','text':'Hi'}]}]}
    validate_timeline(sample)
    for mutate in [lambda s:s.update(orientation='diagonal'),lambda s:s['events'][0].update(end=0),lambda s:s['events'][0].update(time=float('nan')),lambda s:s['events'][0].update(track=2),lambda s:s['events'][0].update(blocks=[{'kind':'timeline'}]),lambda s:s['events'][0].update(blocks=[{'kind':'rich-document','source':'![x](notlight://asset/id)'}])]:
        s=copy.deepcopy(sample);mutate(s)
        with pytest.raises(ValueError):validate_timeline(s)

def test_demo_contains_timeline():
    r=inspect_package(ROOT/'examples/NotLight_Timeline_Laboratory_RU.notlight-board')
    assert r['counts']['notlight.timeline']>=5 and r['counts']['embedded_timeline']>=1
