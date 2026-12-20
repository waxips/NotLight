# SPDX-License-Identifier: GPL-3.0-or-later
"""Static contracts for the runtime suite. Actual execution remains a Godot gate."""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]

def read(name):
    return (ROOT / name).read_text(encoding='utf-8-sig')


def test_optional_service_resolved_at_runtime_not_compile_time():
    service = read('scripts/platform/optional_features.gd')
    assert 'class_name NotLightOptionalFeatures' in service
    assert 'static func runtime() -> NotLightOptionalFeatures:' in service
    assert 'get_node_or_null("OptionalFeatures")' in service
    assert 'OptionalFeatures="*res://scripts/platform/optional_features.gd"' in read('project.godot')
    for path in (ROOT / 'scripts').rglob('*.gd'):
        assert not re.search(r'\bOptionalFeatures\.', path.read_text(encoding='utf-8-sig')), path
    settings = read('scripts/ui/settings_dialog.gd')
    assert 'optional.changed.connect(_refresh_optional_page)' in settings
    assert 'optional == null or not optional.start' in settings
    assert 'Optional feature autoload available at runtime' in read('tools/v40_71_release_candidate_smoke_test.gd')


def test_expected_invalid_visual_json_does_not_log_native_error():
    helper = read('scripts/core/notlight_json_input.gd')
    assert 'parser.parse(source) != OK' in helper and 'return parser.data' in helper
    for path in (ROOT / 'scripts/visual').glob('*.gd'):
        assert 'JSON.parse_string(' not in path.read_text(encoding='utf-8-sig'), path
    for name in ('geometry', 'chart', 'timeline', 'stereometry'):
        assert 'NotLightJsonInput.parse(_source.text)' in read(f'scripts/visual/{name}_editor.gd')


def test_geometry_preserves_codeedit_internal_signals():
    source = read('scripts/visual/geometry_editor.gd')
    assert '_source.set_block_signals' not in source
    assert '_syncing_source=true\n\t_source.text=JSON.stringify' in source
    assert 'func _source_changed() -> void:\n\tif _syncing_source: return' in source
    assert 'Repeated source replacement restores valid JSON' in read('tools/visual_objects_smoke_test.gd')


def test_all_16_source_cases_require_real_completion_and_run_before_export():
    build = read('tools/build_windows.ps1')
    cases = re.findall(r'"res://tools/([^"\n]+\.gd)"\) -Label "[^"\n]+" -SuccessMarker "([^"\n]+)"', build)
    assert len(cases) == 16 and len({name for name, _ in cases}) == 16
    for name, marker in cases:
        assert marker in read('tools/' + name), (name, marker)
    assert 'foreach ($smokeCase in $smokeCases)' in build
    assert '$smokeFailures += $_.Exception.Message' in build
    assert build.index('if ($smokeFailures.Count -gt 0)') < build.index('Starting synchronous Godot export')
    assert 'if ($SmokeOnly)' in build and '[switch]$SmokeOnly' in read('BUILD_WINDOWS.ps1')
    assert '[IO.File]::WriteAllText(($logPath + "." + $safeLabel + ".log")' in build


def test_engine_errors_fail_even_with_exit_zero_in_local_and_public_checks():
    build = read('tools/build_windows.ps1')
    pattern = re.search(r"\$fatalPattern = '([^']+)'", build)[1]
    # Python and .NET both support these regex constructs.
    for line in ('ERROR: Index p_index = 7 is out of bounds (size() = 1).',
                 'ERROR: Parse JSON failed. Error at line 0: Expected key',
                 'SCRIPT ERROR: Compile Error: Identifier not found: OptionalFeatures',
                 '    ERROR: native failure'):
        assert re.search(pattern, line)
    assert not re.search(pattern, 'WARNING: example\nNotLight smoke test passed.')
    assert '$result.ExitCode -ne 0 -or $fatal.Success' in build
    assert pattern in read('tools/check_application_startup_windows.ps1')
    assert 'Invoke-NotLightApplicationStartup' in read('.github/workflows/release-windows.yml')
    assert 'build_windows.ps1 -SkipDependencySetup -PinnedDependencies' in read('.github/workflows/release-windows.yml')
