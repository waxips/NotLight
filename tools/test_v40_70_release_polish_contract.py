# SPDX-License-Identifier: GPL-3.0-or-later
from pathlib import Path
import json
import re

ROOT = Path(__file__).resolve().parents[1]

def read(path):
    return (ROOT / path).read_text(encoding='utf-8')

def test_hub_has_bounded_non_accumulating_pages_and_search_debounce():
    hub = read('scripts/ui/hub_screen.gd')
    assert 'BOARD_PAGE_SIZE: int = 24' in hub
    assert 'range(first, mini(first + page_size, total_matching))' in hub
    assert '_grid.remove_child(child)' in hub
    assert '_board_page_index += 1' in hub and '_board_page_index -= 1' in hub
    assert '_search_timer.wait_time = 0.18' in hub
    assert 'hub.boards.local' not in hub
    assert 'card.move_folder_requested.connect(_open_move_folder_menu)' in hub

def test_folder_delete_only_changes_virtual_metadata():
    repo = read('scripts/data/board_repository.gd')
    delete = repo.split('func delete_board_folder(', 1)[1].split('\nfunc ', 1)[0]
    assert 'membership.erase(board_id)' in delete
    assert '_save_board_folders(data)' in delete
    assert 'delete_board(' not in delete and '_delete_directory' not in delete
    assert '_boards_dir.path_join("board_folders.json")' in repo
    assert '_write_json_atomic(_boards_dir.path_join("board_folders.json"), data)' in repo

def test_mini_board_title_uses_undoable_title_only_command():
    command = read('scripts/core/rename_embedded_board_command.gd')
    assert 'func undo(' in command and 'rename_instance(entity_id, value)' in command
    store = read('scripts/core/module_store.gd')
    rename = store.split('func rename_instance(', 1)[1].split('\nfunc ', 1)[0]
    assert 'instance_titles[index] = clean' in rename and '_touch(index, entity_id)' in rename
    assert 'states[' not in rename

def test_reset_is_scoped_and_about_copy_localized():
    settings = read('scripts/settings/app_settings_store.gd')
    reset = settings.split('func reset_section(', 1)[1].split('\nfunc ', 1)[0]
    assert 'defaults.reset_defaults(false, false, false)' in reset
    assert 'current[key] = baseline[key]' in reset
    assert '"board_root"' not in reset and '"user_palette_presets"' not in reset
    for lang in ('ru', 'en', 'uk', 'be'):
        strings = json.loads(read(f'localization/core/{lang}.json'))['strings']
        for contact in ('notlight.official@gmail.com', 'https://github.com/waxips/NotLight', 'https://t.me/notlight_official'):
            assert strings['about.body'].count(contact) == 1
        assert strings['settings.reset_section'] and strings['hub.folders.move']
    for name in ('project_about_dialog', 'credits_dialog'):
        assert '&"NoteRichText"' in read(f'scripts/ui/{name}.gd')
    assert 'about.footer' not in read('scripts/ui/project_about_dialog.gd')
