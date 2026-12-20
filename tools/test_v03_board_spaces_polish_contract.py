# SPDX-License-Identifier: GPL-3.0-or-later
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

def read(path):
    return (ROOT / path).read_text(encoding="utf-8")

def method(source, name):
    return source.split("func " + name + "(", 1)[1].split("\nfunc ", 1)[0]

def test_navigation_distinct_actions_and_visit_camera():
    screen = read("scripts/ui/board_screen.gd")
    assert "back_button.pressed.connect(_request_back)" in screen
    assert "_navigation_back_button.pressed.connect(_navigate_back)" in screen
    assert "_navigation_history.clear()" in method(screen, "_on_content_board_closed")
    assert "_navigation_departure_view = _board_view.get_view_state()" in method(screen, "_navigate_to_board")
    assert "_board_view.set_view_state(restore_view)" in method(screen, "_on_session_board_opened")
    assert "_navigation_history.append(entry)" in method(screen, "_navigate_back")

def test_card_geometry_not_fixed_floating_editor():
    screen = read("scripts/ui/board_screen.gd")
    placement = method(screen, "_place_embedded_editor")
    assert "bounds.size * _board_view.zoom" in placement
    assert "world_to_screen(bounds.get_center())" in placement
    assert "_space_editor.rotation =" in placement
    assert "bounded_scale(extent, minimum" in placement
    assert "_board_view.view_transform_changed.connect(_place_embedded_editor)" in screen
    assert "stretch_shrink" in read("scripts/ui/embedded_board_editor.gd")

def test_workspace_reveal_after_layout_not_before():
    screen = read("scripts/ui/board_screen.gd")
    start = method(screen, "_begin_workspace_show")
    assert start.index("modulate.a = 0.0") < start.index("panel.show()")
    assert "_workspace_warmup.schedule" in start
    assert "panel.modulate.a = 1.0" in method(screen, "_finish_workspace_show")
    assert "bounded_scale" in method(screen, "_place_workspace")
    for panel in ["_module_picker", "_library_drawer", "_navigator"]:
        assert panel + ".minimum_size_changed.connect(_queue_workspace_fit)" in screen

def test_only_allowed_child_content():
    state = read("scripts/core/board_space_content.gd")
    assert "supports_document(document)" in method(state, "load_runtime")
    assert "NotLightVisualObjects.is_native" in method(state, "allows_entity")
    for name in ["IMAGE", "PDF", "VIDEO", "AUDIO"]:
        assert "BoardEntityTypes." + name in method(state, "allows_entity")
    assert "NotLightBoardSpaceContent.allows_entity" in read("scripts/core/paste_board_objects_command.gd")
    assert "runtime.is_embedded and not NotLightVisualObjects.is_native" in read("scripts/core/create_module_command.gd")

def test_media_uses_shared_library_and_nested_portability():
    editor = read("scripts/ui/embedded_board_editor.gd")
    assert "_library.query_assets" in editor
    assert "_library.import_image" in editor
    assert "record[\"asset_ids\"] = Array(BoardDocumentSchema.collect_asset_references" in editor
    assert "_pending_media.is_empty()" in method(editor, "make_record")
    assert "_retry_pending_media" in editor and "_media_deadlines" in editor
    schema = read("scripts/core/board_document_schema.gd")
    assert "_embedded_contents(content)" in method(schema, "collect_asset_references")
    assert "_embedded_contents(content)" in method(schema, "remap_asset_references")
    assert "NotLightBoardSpaceContent.EMBEDDED_ID" in method(schema, "_embedded_contents")

def test_bounded_builtin_budget_and_runtime_coverage():
    store = read("scripts/core/module_store.gd")
    assert "MAX_STATE_BYTES: int = 524288" in store
    assert "MAX_EMBEDDED_STATE_BYTES: int = 2097152" in store
    assert 'if module_id == "notlight.embedded_board" else MAX_STATE_BYTES' in store
    assert "ModuleStore.state_budget(module_id)" in read("scripts/portable/notlight_portable_package_service.gd")
    smoke = read("tools/board_spaces_smoke_test.gd")
    assert "_test_embedded_media_and_rich()" in smoke and "_test_panel_geometry()" in smoke
