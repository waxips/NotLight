# SPDX-License-Identifier: GPL-3.0-or-later
"""Source regression guards, not a substitute for the Godot smoke test."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def test_compact_library_uses_named_signal_handlers():
    source = (ROOT / 'scripts/ui/asset_library_view.gd').read_text(encoding='utf-8')
    assert 'menu.id_pressed.connect(_on_compact_view_selected)' in source
    assert 'menu.about_to_popup.connect(_refresh_compact_view_labels.bind(menu))' in source
    assert 'menu.id_pressed.connect(func' not in source
    handler = source.split('func _on_compact_view_selected(action_id: int) -> void:', 1)[1].split('\nfunc ', 1)[0]
    for index, signal in enumerate(('feed', 'spatial', 'resource_graph', 'notes_graph')):
        assert f'\t\t{index}:\n\t\t\t{signal}_requested.emit()' in handler
    assert 'menu.add_item(NotLightL10n.text(COMPACT_VIEW_KEYS[index]), index)' in source


def test_release_checks_real_compact_library_menu():
    smoke = (ROOT / 'tools/compact_library_menu_smoke_test.gd').read_text(encoding='utf-8')
    build = (ROOT / 'tools/build_windows.ps1').read_text(encoding='utf-8')
    assert 'view._build_header(header)' in smoke
    assert 'menu.id_pressed.emit(index)' in smoke
    assert 'menu.about_to_popup.emit()' in smoke
    assert 'res://tools/compact_library_menu_smoke_test.gd' in build
