# SPDX-License-Identifier: GPL-3.0-or-later
"""Static source and actual binary fixture checks; runtime uses chart_smoke_test.gd."""
from pathlib import Path
import copy
import json
import pytest
from validate_portable_board import inspect_package, validate_chart

ROOT=Path(__file__).resolve().parents[1]

def read(name): return (ROOT/name).read_text(encoding='utf-8-sig')


def test_native_chart_integration():
    assert 'CHART_ID: String = "notlight.chart"' in read('scripts/visual/visual_objects.gd')
    for p in ['scripts/ui/board_screen.gd','scripts/ui/embedded_board_editor.gd','scripts/ui/module_picker_panel.gd','scripts/visual/visual_editor.gd','scripts/rich/rich_content_editor.gd']:
        assert 'CHART_ID' in read(p)
    assert 'NotLightChartRenderer.draw' in read('scripts/rich/rich_content_layout.gd')
    assert 'notlight://chart/' in read('scripts/rich/rich_markup.gd')
    card=read('scripts/visual/chart_retained_card.gd')
    assert card.count('queue_redraw()') == 1 and 'not is_same(_chart_state,state)' in card
    assert 'NotLightChartRetainedCard' in read('scripts/board/native_board_view.gd')
    build=read('tools/build_windows.ps1')
    assert build.index('chart_smoke_test.gd') < build.index('Starting synchronous Godot export')


def test_chart_fixture_all_kinds_and_embeds():
    p=ROOT/'examples/NotLight_Chart_Laboratory_RU.notlight-board'
    result=inspect_package(p)
    assert result['counts']['notlight.chart']==12 and result['counts']['embedded_chart']==3
    assert result['assets']==0
    data=json.loads(p.read_bytes()[52:])
    kinds={m['instance_state']['kind'] for m in data['board']['document']['content']['module_objects'] if m['module_id']=='notlight.chart'}
    assert kinds=={'bar','horizontal','line','area','pie','donut','scatter','radar','stack','histogram','box','heatmap'}


def test_invalid_chart_data_rejected():
    s={'version':1,'kind':'scatter','labels':['1','2.5'],'series':[{'name':'A','values':[-2,4]}]}
    validate_chart(s)
    for changes in [{'labels':['A','B']},{'series':[{'values':[1]}]},{'series':[{'values':[float('nan'),2]}]},{'kind':'pie'},{'kind':'radar'},{'version':2}]:
        bad=copy.deepcopy(s);bad.update(changes)
        with pytest.raises(ValueError): validate_chart(bad)


def test_chart_localization_and_version():
    assert 'config/version="0.3.0"' in read('project.godot')
    for lang in ['en','ru','uk','be']:
        strings=json.loads(read(f'localization/core/{lang}.json'))['strings']
        for kind in ['bar','horizontal','line','area','pie','donut','scatter','radar','stack','histogram','box','heatmap']:
            assert 'chart.kind_'+kind in strings and 'chart.hint_'+kind in strings
        assert all('chart.'+x in strings for x in ['data','appearance','copy_object','invalid','paste_hint'])
    assert 'notlight.chart' in read('NOTLIGHT_AI_OBJECT_FORMATS.md') and 'notlight.chart' in read('NOTLIGHT_AI_BOARD_GENERATION.md')
