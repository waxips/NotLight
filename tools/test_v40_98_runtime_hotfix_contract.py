# SPDX-License-Identifier: GPL-3.0-or-later
"""Static regression contracts; the Godot smoke test exercises the real API."""
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]

def read(name):
    return (ROOT / name).read_text(encoding='utf-8')

def test_color_popup_connects_to_window_not_button():
    source = read('scripts/ui/notlight_color_picker_style.gd')
    assert 'button.about_to_popup' not in source
    assert source.index('var popup: PopupPanel = button.get_popup()') < source.index('popup.about_to_popup.connect(callback)')
    assert 'if not popup.about_to_popup.is_connected(callback):' in source

def test_empty_board_bytes_bypass_engine_marshalling():
    source = read('scripts/core/board_space_content.gd')
    assert 'if bytes.is_empty():\n\t\treturn result\n\tvar encoded: String = Marshalls.raw_to_base64(bytes)' in source
    assert 'if encoded.is_empty():\n\t\treturn PackedByteArray()\n\tvar result: PackedByteArray = Marshalls.base64_to_raw(encoded)' in source

def test_runtime_regression_exercised_in_local_and_ci_build():
    smoke = read('tools/board_spaces_smoke_test.gd')
    assert '\t_test_color_picker_popup()' in smoke
    assert 'popup.about_to_popup.emit()' in smoke
    assert 'Empty stroke encoding' in smoke and 'Empty stroke decoding' in smoke
    assert 'No duplicate color popup callback' in smoke
    build = read('tools/build_windows.ps1')
    assert 'res://tools/board_spaces_smoke_test.gd' in build
    assert '-SuccessMarker "NotLight board spaces and groups smoke test passed."' in build
    assert '$fatal.Success' in build and '$fatal.Value.Trim()' in build
    assert 'build_windows.ps1 -SkipDependencySetup -PinnedDependencies' in read('.github/workflows/release-windows.yml')
