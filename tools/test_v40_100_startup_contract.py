# SPDX-License-Identifier: GPL-3.0-or-later
"""Static regression contracts; the shared Windows gate performs actual runtime tests."""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]

def read(name):
    return (ROOT / name).read_text(encoding='utf-8-sig')


def test_headless_key_label_preserves_normal_desktop_mapping():
    source = read('scripts/interaction/interaction_gesture_bindings.gd')
    assert 'var logical_key: Key = decision_trigger_key' in source
    assert 'if DisplayServer.get_name() != "headless":\n\t\tlogical_key = DisplayServer.keyboard_get_keycode_from_physical(decision_trigger_key)' in source
    assert 'return OS.get_keycode_string(logical_key)' in source
    assert 'Headless key label falls back to physical key' in read('tools/v40_71_release_candidate_smoke_test.gd')


def test_real_main_scene_startup_gate_is_shared():
    build = read('tools/build_windows.ps1')
    workflow = read('.github/workflows/release-windows.yml')
    helper = read('tools/check_application_startup_windows.ps1')
    assert 'check_application_startup_windows.ps1' in build and 'check_application_startup_windows.ps1' in workflow
    assert build.index("-Label 'Source NotLight startup'") < build.index('if ($SmokeOnly) { Write-Host') < build.index('Starting synchronous Godot export')
    assert build.index("-Label 'Exported NotLight startup'") < build.index('Move-Item -LiteralPath $finalDist -Destination $backup')
    assert "-Executable $exePath -WorkingDirectory $dist" in build
    assert "-Executable (Join-Path $package 'NotLight.exe')" in workflow
    assert workflow.index("-Label 'Public ZIP NotLight startup'") < workflow.index('Publish GitHub Release')
    assert "@('--log-file', $LogPath, '--', '--notlight-startup-smoke')" in helper
    assert "--quit-after" not in helper
    assert '$result.ExitCode -ne 0 -or $fatal.Success' in helper
    assert '$godotText -notmatch' in helper
    assert 'exported-smoke.log*' in workflow


def test_readiness_waits_for_real_ui_and_uses_normal_shutdown():
    root = read('scripts/app/app_root.gd')
    ready = root.split('func _ready() -> void:', 1)[1].split('func _is_build_startup_smoke', 1)[0]
    assert ready.index('NOTLIGHT_SMOKE_PROFILE_NOT_ISOLATED') < ready.index('settings = AppSettingsStore.new()')
    prewarm = root.split('func _prewarm_board_screen() -> void:', 1)[1].split('func _ensure_hub_screen', 1)[0]
    assert prewarm.index('_ensure_board_screen()') < prewarm.index('await _finish_build_startup_smoke()')
    assert 'if _is_build_startup_smoke():' in prewarm
    gate = root.split('func _finish_build_startup_smoke() -> void:', 1)[1].split('func _input', 1)[0]
    assert gate.count('await get_tree().process_frame') == 2
    assert gate.index('is_instance_valid(_board_screen)') < gate.index('NotLight application startup smoke passed.') < gate.index('_request_application_exit()')


def test_profile_override_only_affects_child_process_and_logs_stay_outside_dist():
    helper = read('tools/check_application_startup_windows.ps1')
    native = read('tools/windows_runtime_reuse.ps1')
    assert 'APPDATA = $roaming; LOCALAPPDATA = $local; NOTLIGHT_SMOKE_PROFILE = $profileRoot' in helper
    assert '$start.EnvironmentVariables[[string]$key] = [string]$EnvironmentOverrides[$key]' in native
    assert '$env:APPDATA =' not in helper
    assert 'Remove-Item -LiteralPath $profileRoot -Recurse' in helper
    assert "$startupLog = $logPath + '.startup.log'" in read('tools/build_windows.ps1')
    assert 'SUCCESS. The dist folder is ready.' not in read('tools/package_export_runtime_windows.ps1')
