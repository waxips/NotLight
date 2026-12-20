# SPDX-License-Identifier: GPL-3.0-or-later
"""Static integration contracts; actual geometry and UI are covered by Godot smoke scripts."""
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]

def read(name):
    return (ROOT / name).read_text(encoding='utf-8')

def test_shared_alignment_and_atomic_command():
    core = read('scripts/core/board_spatial_alignment.gd')
    assert 'TransformEntitiesCommand.new(ids, before, after, rotations, rotations)' in core
    assert 'command.merge_key = StringName()' in core
    assert 'runtime.commands.execute(command, runtime)' in core
    assert 'runtime.groups.members(group_id)' in core and 'not selected.has(member)' in core
    assert 'runtime.model.transforms.is_locked' in core

def test_snap_is_local_and_only_during_move():
    core = read('scripts/core/board_spatial_alignment.gd')
    view = read('scripts/board/native_board_view.gd')
    assert 'runtime.spatial_index.query_rect(moving.grow(SEARCH_PIXELS / zoom))' in core
    assert 'candidates.size() > MAX_CANDIDATES' in core
    assert 'SNAP_PIXELS / zoom' in core
    assert 'not Input.is_key_pressed(KEY_ALT)' in view
    assert 'if _pointer_action == ACTION_MOVE and _action_started and _alignment_enabled:' in view
    assert 'BoardGroupStore.translated_routes(_action_before_routes, delta)' in view

def test_zoom_owns_persisted_toggle():
    screen = read('scripts/ui/board_screen.gd')
    settings = read('scripts/settings/app_settings_store.gd')
    assert screen.index('zoom_row.add_child(_alignment_toggle)') < screen.index('zoom_row.add_child(minus_button)')
    assert 'settings.set_spatial_alignment_enabled(enabled)' in screen
    assert '"spatial_alignment_enabled": spatial_alignment_enabled' in settings
    assert 'source.get("spatial_alignment_enabled", true)' in settings

def test_context_anchor_is_local_and_not_bottom_wide():
    embedded = read('scripts/ui/embedded_board_editor.gd')
    toolbar = read('scripts/ui/embedded_context_toolbar.gd')
    assert 'board_view.context_anchor_changed.connect(_context_toolbar.set_selection_anchor)' in embedded
    assert 'Control.PRESET_BOTTOM_WIDE' not in embedded
    assert 'anchor.end.y + 8.0' in toolbar and 'anchor.position.y - desired.y - 8.0' in toolbar
    assert 'NotLightSpatialAlignmentMenu.populate_menu' in toolbar
    assert '_view.align_selection(mode)' in toolbar

def test_smoke_runtime_is_part_of_build():
    smoke = read('tools/spatial_alignment_smoke_test.gd')
    for check in ('Equal horizontal gaps', 'Equal vertical gaps', 'Reject partial group', 'Reject locked selection', 'Screen-space snapping', 'Preserve internal group geometry'):
        assert check in smoke
    assert 'spatial_alignment_smoke_test.gd' in read('tools/build_windows.ps1')
