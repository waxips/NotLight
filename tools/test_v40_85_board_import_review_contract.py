# SPDX-License-Identifier: GPL-3.0-or-later
from pathlib import Path
from validate_portable_board import inspect_package
ROOT = Path(__file__).resolve().parents[1]

def read(name):
    return (ROOT / name).read_text(encoding='utf-8')

def test_shared_preflight_and_explicit_approval():
    service = read('scripts/portable/notlight_portable_package_service.gd')
    prepare = service.split('func _prepare_board_import', 1)[1].split('func get_board_import_plan', 1)[0]
    assert '_validate_board_asset_manifest' in prepare
    assert '_validate_payload_key_set' in prepare
    assert '_commit_import_plan' not in prepare and 'materialize_payloads' not in prepare
    imp = service.split('func import_board(', 1)[1].split('func _selected_payload_keys', 1)[0]
    assert 'manifest_token !=' in imp and 'board_only or' in imp
    assert imp.index('_validate_materialized_note_embed_closure') < imp.index('_commit_import_plan')
    assert imp.index('BoardDocumentSchema.without_assets') < imp.index('_commit_import_plan')
    assert 'selected_map.erase' in imp and '_prune_unused_board_folders(plan)' in imp
    assert '_rollback_and_fail' in imp

def test_review_ui_and_native_clipboard():
    hub = read('scripts/ui/hub_screen.gd')
    dialog = read('scripts/ui/asset_import_preflight_dialog.gd')
    assert 'get_board_import_plan(path)' in hub and 'open_board_plan(plan)' in hub
    assert 'board_import_requested.emit(PackedStringArray(), true)' in dialog
    assert 'board_import_requested.emit(approved, false)' in dialog
    visual = read('scripts/visual/visual_objects.gd')
    clipboard = visual.split('static func clipboard_object', 1)[1]
    assert 'not is_visual(module_id)' in clipboard and 'normalized(module_id' in clipboard
    assert 'NotLightFunctionGraph.new().compile' in clipboard
    assert 'clipboard_object(text)' in read('scripts/ui/board_screen.gd')

def test_optics_board_resource_and_module_closure():
    result = inspect_package(ROOT / 'examples/NotLight_Optics_Colour_Lab_UK.notlight-board')
    assert result['assets'] == 3
    assert result['counts']['image'] == 2
    assert result['counts']['note_portal'] == 1
    assert result['counts']['notlight.geometry'] == 4
    assert result['counts']['embedded_geometry'] == 2
    assert result['counts']['notlight.embedded_board'] == 1
