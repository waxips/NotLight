# SPDX-License-Identifier: GPL-3.0-or-later
"""Offline source contracts; not a substitute for Godot runtime tests."""
from pathlib import Path
import json
ROOT = Path(__file__).resolve().parents[1]

def read(name):
    return (ROOT / name).read_text(encoding='utf-8')

def function(src, name):
    return src.split(f'func {name}(', 1)[1].split('\nfunc ', 1)[0]

def test_fresh_defaults_and_saved_choice():
    src = read('scripts/settings/app_settings_store.gd')
    assert 'const DEFAULT_LOCALE: String = "en"' in src
    assert 'var input_mode: InputMode = InputMode.MOUSE' in src
    reset = function(src, 'reset_defaults')
    assert 'input_mode = InputMode.MOUSE' in reset and 'locale = DEFAULT_LOCALE' in reset
    load = function(src, '_apply_dictionary')
    assert 'source.get("input_mode", int(InputMode.MOUSE))' in load
    assert 'InputMode.TRACKPAD if raw_mode == int(InputMode.TRACKPAD) else InputMode.MOUSE' in load
    assert 'source.get("locale", DEFAULT_LOCALE)' in load
    assert '_apply_dictionary(_migrate_settings_dictionary(loaded))' in function(src, 'setup')
    assert 'TRACKPAD,\n\tMOUSE,' in src # persisted enum values unchanged
    for path in ('scripts/localization/notlight_l10n.gd', 'scripts/localization/localization_service.gd'):
        assert 'const DEFAULT_LOCALE: String = "ru"' in read(path)
    assert 'var current_locale: String = "en"' in read('scripts/localization/localization_service.gd')

def test_focus_shortcut_and_chrome():
    src = read('scripts/ui/board_screen.gd')
    key = function(src, '_handle_board_keyboard_shortcut')
    for guard in ('is_visible_in_tree()', 'is_spatial_input_suspended()', '_active_text_input_has_focus()', 'is_text_editor_active()', 'event.alt_pressed', 'event.shift_pressed'):
        assert guard in key and key.index(guard) < key.index('KEY_U:')
    assert 'KEY_U:\n\t\t\t_toggle_main_ui()' in key
    focus = function(src, '_toggle_main_ui')
    assert '_main_ui_hidden = not _main_ui_hidden' in focus
    assert '[_top_panel, _tool_rail, _utility_panel, _status_panel]' in focus
    assert 'panel.visible = not _main_ui_hidden' in focus
    assert '_focus_hint_shown = true' in focus
    assert '_show_info(NotLightL10n.text("board.focus.restore_hint"))' in focus
    assert 'session.execute_command' not in focus and 'set_view_state' not in focus
    layout = function(src, '_layout_status_controls')
    for panel in ('_status_panel', '_monitor_panel', '_developer_panel_container'):
        assert f'{panel}.hide()' in layout
    assert '_monitor_strip.visible and available_width' in layout
    assert 'diagnostics_requested and diagnostics_available_width' in layout
    assert 'if _main_ui_hidden or not enabled' in function(src, '_layout_tool_hint')
    assert 'not _main_ui_hidden and tool_id ==' in function(src, '_on_active_tool_changed')

def test_example_catalog_and_safe_import():
    hub = read('scripts/ui/hub_screen.gd')
    assert 'const DEMO_BOARD_DIR: String = "res://demo_boards"' in hub
    discover = function(hub, '_refresh_demo_menu')
    assert 'DirAccess.get_files_at(DEMO_BOARD_DIR)' in discover
    assert 'names.sort()' in discover
    assert 'filename.get_extension().to_lower() != "notlight-board"' in discover
    assert '_demo_menu.visible = not _demo_paths.is_empty()' in discover
    assert '_begin_board_import(_demo_paths[id], true)' in function(hub, '_on_demo_selected')
    preflight = function(hub, '_begin_board_import')
    assert 'get_board_import_plan(path)' in preflight
    assert '_board_import_preflight.open_board_plan(plan)' in preflight
    approve = function(hub, '_on_board_import_approved')
    assert 'portable_packages.import_board(path, ids, token, board_only)' in approve
    assert 'if is_demo:' in approve and 'board_open_requested.emit(board_id)' in approve
    repo = function(read('scripts/data/board_repository.gd'), 'import_board_snapshot')
    assert 'if target_id.is_empty() or contains_board(target_id):' in repo
    assert 'target_id = _make_board_id()' in repo
    preset = read('export_presets.cfg')
    assert 'demo_boards/*.notlight-board' in preset
    assert 'exclude_filter="examples/*,' in preset
    # The catalog is optional. Verify the empty-directory guard itself.
    assert "DirAccess.dir_exists_absolute(DEMO_BOARD_DIR)" in discover

def test_new_ui_strings_all_four_languages():
    for locale in ('ru', 'en', 'uk', 'be'):
        strings = json.loads(read(f'localization/core/{locale}.json'))['strings']
        for key in ('board.focus.restore_hint', 'hub.examples.title', 'hub.examples.help'):
            assert strings[key].strip()
    assert json.loads(read('localization/core/en.json'))['strings']['board.focus.restore_hint'] == 'Press U to restore the interface'


def test_missing_demo_directory_requires_guard_and_never_excuses_missing_files():
    from validate_project import is_optional_demo_directory
    for name in ("scripts/ui/hub_screen.gd", "tools/demo_pack_smoke_test.gd"):
        source = read(name)
        catalog = "res://demo_boards"
        assert is_optional_demo_directory(Path(name), catalog, source)
        assert not is_optional_demo_directory(Path(name), catalog, source.replace("dir_exists_absolute", "other"))
        assert not is_optional_demo_directory(Path(name), catalog + "/absent.notlight-board", source)
        assert not is_optional_demo_directory(Path("other.gd"), catalog, source)
