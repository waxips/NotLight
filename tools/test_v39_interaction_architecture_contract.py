import json
import re
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
HANDLERS = ROOT / "scripts" / "interaction" / "handlers"


def read(relative: str) -> str:
    return (ROOT / relative).read_text(encoding="utf-8")


def json_read(relative: str):
    return json.loads(read(relative))


def test_router_is_thin_and_domain_dispatch_is_registry_owned() -> None:
    router = read("scripts/interaction/app_action_router.gd")
    registry = read("scripts/interaction/app_action_handler_registry.gd")
    assert "AppActionHandlerRegistry" in router
    assert "execute_in_environment" in router
    assert "register_handler" in router
    assert "match action_id" not in router
    assert "hub_screen.action_" not in router
    assert "board_screen.action_" not in router
    assert "for handler: AppActionHandler in _handlers" in registry
    for class_name in (
        "HubActionHandler", "LibraryActionHandler", "ResourceGraphActionHandler",
        "ResourcePreviewActionHandler", "ModulesActionHandler", "NotesActionHandler",
        "SettingsActionHandler", "BoardActionHandler",
    ):
        assert f"{class_name}.new()" in router


def test_every_typed_executable_action_has_exactly_one_handler_owner() -> None:
    ids_source = read("scripts/interaction/app_action_id.gd")
    pairs = re.findall(r'^const ([A-Z0-9_]+): StringName = &"([^"]+)"', ids_source, re.M)
    executable_constants = {name for name, value in pairs if not value.startswith("group.")}

    ownership = Counter()
    for path in sorted(HANDLERS.glob("*_action_handler.gd")):
        source = path.read_text(encoding="utf-8")
        handles = source.split("func handles(action_id: StringName) -> bool:", 1)[1].split("\n\nfunc ", 1)[0]
        for constant in re.findall(r"AppActionId\.([A-Z0-9_]+)", handles):
            ownership[constant] += 1

    missing = sorted(executable_constants - ownership.keys())
    duplicates = sorted(name for name, count in ownership.items() if count != 1)
    assert not missing, f"actions without a handler: {missing}"
    assert not duplicates, f"actions with ambiguous handler ownership: {duplicates}"


def test_surface_provider_boundary_keeps_app_root_open_for_future_surfaces() -> None:
    app = read("scripts/app/app_root.gd")
    registry = read("scripts/interaction/interaction_surface_provider_registry.gd")
    input_body = app.split("func _input(event: InputEvent) -> void:", 1)[1].split("\n\nfunc ", 1)[0]
    commit_body = app.split("func _on_pie_action_committed(invocation: AppActionInvocation) -> void:", 1)[1].split("\n\nfunc ", 1)[0]
    assert "InteractionSurfaceProviderRegistry" in app
    assert "provider_for(_current_screen)" in input_body
    assert "provider.build_context" in input_body
    assert "_current_screen is HubScreen" not in input_body
    assert "_current_screen is BoardScreen" not in input_body
    assert "provider.build_action_environment" in commit_body
    assert "provider.present_action_result" in commit_body
    assert "for provider: InteractionSurfaceProvider in _providers" in registry


def test_motor_and_gesture_language_are_validated_data_not_overlay_constants() -> None:
    motor = json_read("config/interaction/motor.json")
    gestures = json_read("config/interaction/gestures.json")
    repository = read("scripts/interaction/interaction_config_repository.gd")
    catalog = read("scripts/interaction/interaction_config_catalog.gd")
    overlay = read("scripts/ui/pie_menu_overlay.gd")
    decision = read("scripts/interaction/gesture_decision_pie.gd")
    app = read("scripts/app/app_root.gd")

    assert motor["schema"] == "notlight.interaction.motor" and motor["version"] == 1
    assert gestures["schema"] == "notlight.interaction.gestures" and gestures["version"] == 1
    assert motor["pie"]["inner_radius"] == 64.0
    assert motor["pie"]["outer_radius"] == 232.0
    assert gestures["pie"]["trigger_physical_key"] == "Space"
    assert gestures["binary_decision"]["trigger_physical_key"] == "Space"
    assert "OS.find_keycode_from_string" in repository
    assert "_require_range" in repository and "_require_int_range" in repository
    assert "if loaded or _repository == null:" in catalog
    assert "_motor = InteractionConfigCatalog.pie_motor()" in overlay
    assert "_gesture_bindings.matches_pie_trigger" in overlay
    assert "InteractionConfigCatalog.decision_motor()" in decision
    assert "matches_decision_trigger" in decision
    assert "_gesture_bindings.matches_pie_trigger(key_event)" in app
    for obsolete in ("DESIRED_INNER_RADIUS", "TAP_THRESHOLD_MS", "SUBMENU_BRIDGE_RADIUS", "ROOT_LABEL_WIDTH"):
        assert f"const {obsolete}" not in overlay


def test_pie_cell_order_stays_configurable_without_business_logic_edits() -> None:
    contexts = json_read("config/pie/contexts.json")
    repository = read("scripts/interaction/pie_definition_repository.gd")
    overlay = read("scripts/ui/pie_menu_overlay.gd")
    for context in contexts["contexts"]:
        slots = [int(item["slot"]) for item in context["items"]]
        assert len(slots) == len(set(slots))
        assert all(0 <= slot <= 7 for slot in slots)
    assert 'entry.slot = int(item_source.get("slot", -1))' in repository
    assert "var slot: int = clampi(action.slot, 0, SLOT_COUNT - 1)" in overlay


def test_motor_layer_remains_optional_peer_to_conventional_controls() -> None:
    board = read("scripts/ui/board_screen.gd")
    handler = read("scripts/interaction/handlers/board_action_handler.gd")
    app = read("scripts/app/app_root.gd")
    # Existing conventional keyboard/toolbar paths still target the same semantic
    # screen methods that handlers call; the motor layer does not replace them.
    assert "func action_undo() -> bool:" in board
    assert "func action_redo() -> bool:" in board
    assert "return _bool_result(board.action_undo())" in handler
    assert "return _bool_result(board.action_redo())" in handler
    assert "func _on_undo_pressed() -> void:" in board
    assert "func _on_redo_pressed() -> void:" in board
    assert "_pie_menu.handle_input(event)" in app


def test_interaction_configs_are_exported_with_the_application() -> None:
    export = read("export_presets.cfg")
    assert "config/pie/*.json" in export
    assert "config/interaction/*.json" in export
