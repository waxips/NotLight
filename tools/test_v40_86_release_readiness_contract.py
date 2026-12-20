# SPDX-License-Identifier: GPL-3.0-or-later
from pathlib import Path
from validate_portable_board import inspect_package

ROOT = Path(__file__).resolve().parents[1]

def read(path):
    return (ROOT / path).read_text(encoding='utf-8-sig')


def test_portable_review_gate_runs_before_export_and_publish():
    build = read('tools/build_windows.ps1')
    test = read('tools/portable_package_smoke_test.gd')
    invocation = build.index('"res://tools/portable_package_smoke_test.gd"')
    assert build.index('Godot project refresh/parser pass') < invocation < build.index('Starting synchronous Godot export')
    assert '-SuccessMarker "NotLight portable package and blob-integrity smoke test passed."' in build
    assert '$result.Output.Contains($SuccessMarker)' in build
    assert 'call_deferred("_run")' in test and 'NotLightL10n.initialize()' in test
    assert 'user://notlight_portable_package_smoke_%d_%d' in test
    assert 'if _failures > 0:' in test and 'quit(1)' in test
    assert 'build_windows.ps1 -SkipDependencySetup -PinnedDependencies' in read('.github/workflows/release-windows.yml')


def test_public_packaging_requires_build_provenance():
    maker = read('tools/make_windows_bootstrap_release.ps1')
    assert 'if (-not (Test-Path -LiteralPath $buildInfoPath -PathType Leaf))' in maker
    assert "$buildInfo.schema -ne 'notlight.local-build-info'" in maker
    assert '$buildInfo.pinned_dependencies -ne $true' in maker
    assert "$buildInfo.godot_edition -ne 'standard'" in maker
    assert maker.index('Missing NOTLIGHT_BUILD_INFO.json') < maker.index('Copy-Item -LiteralPath $BuildDir')


def test_release_examples_and_public_format_docs():
    expected = {
        'NotLight_Music_and_Mathematics_UK.notlight-board': 0,
        'NotLight_NMT_2026_Geometry_Fixed_v40_83_UK.notlight-board': 0,
        'NotLight_Native_Geometry_Demo_UK.notlight-board': 0,
        'NotLight_Optics_Colour_Lab_UK.notlight-board': 3,
        'NotLight_Waves_and_Sound_Lab_UK.notlight-board': 5,
    }
    for name, count in expected.items():
        assert inspect_package(ROOT / 'examples' / name)['assets'] == count
    assert 'v40_85' in read('NOTLIGHT_AI_BOARD_GENERATION.md')
    assert 'notlight.object' in read('NOTLIGHT_AI_OBJECT_FORMATS.md')
    assert 'examples/*,docs/screenshots/*,' in read('export_presets.cfg')
