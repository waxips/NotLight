import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(relative: str) -> str:
    return (ROOT / relative).read_text(encoding="utf-8")


def test_every_literal_pie_catalog_label_is_localized_in_canonical_russian() -> None:
    catalog = read("scripts/interaction/app_action_catalog.gd")
    payload = json.loads(read("localization/core/ru.json"))
    strings = payload["strings"]
    # User-facing literal keys used by the catalog must never fall through to a
    # technical identifier such as `pie.group.recent_boards` on screen.
    keys = set(re.findall(r'"((?:pie\.|settings\.nav\.|common\.close)[^"]*)"', catalog))
    missing = sorted(key for key in keys if key not in strings)
    assert not missing, f"unlocalized AppActionCatalog keys: {missing}"
    assert strings["pie.group.recent_boards"] == "Последние доски"


def test_board_library_resumes_materialization_when_drawer_becomes_visible() -> None:
    board = read("scripts/ui/board_screen.gd")
    assets = read("scripts/ui/asset_library_view.gd")
    assert "func resume_deferred_refresh() -> void:" in assets
    open_block = board.split("func _set_library_drawer_open(", 1)[1].split("\n\nfunc ", 1)[0]
    assert "_asset_view.resume_deferred_refresh()" in open_block


def test_smart_submenu_keeps_a_traversable_bridge_and_smooth_geometry() -> None:
    overlay = read("scripts/ui/pie_menu_overlay.gd")
    prototype = (ROOT.parent.parent / "pie_proto" / "pie_menu_gesture_language_spring_lab" / "pie_menu" / "pie_menu_view.gd")
    motor = json.loads(read("config/interaction/motor.json"))
    assert motor["pie"]["submenu_bridge_radius"] == 20.0
    assert "_motor.submenu_bridge_radius" in overlay
    assert "_pointer_is_inside_submenu_bridge" in overlay
    assert "_pointer_is_inside_active_submenu" in overlay
    assert "Neutral space" in overlay or "not a close" in overlay
    assert motor["pie"]["root_sector_steps"] == 34
    assert motor["pie"]["submenu_sector_steps"] == 34
    assert "_motor.root_sector_steps" in overlay
    assert "_motor.submenu_sector_steps" in overlay
    # Production behavior intentionally mirrors the reference's core navigation
    # primitives rather than depending on the prototype at runtime.
    if prototype.exists():
        reference = prototype.read_text(encoding="utf-8")
        for term in ("_pointer_is_inside_submenu_bridge", "_preserve_submenu_parent_hover"):
            assert term in reference


def test_root_hover_is_direct_while_submenu_spring_matches_reference_limits() -> None:
    overlay = read("scripts/ui/pie_menu_overlay.gd")
    process = overlay.split("func _process(delta: float) -> void:", 1)[1].split("\n\nfunc ", 1)[0]
    assert "Match the reference prototype's response model" in process
    assert "_hover_values" not in process
    assert "acceleration = (target - value) * _motion.spring_strength" not in process
    open_visual = overlay.split("func _submenu_open_visual() -> float:", 1)[1].split("\n\nfunc ", 1)[0]
    hover_visual = overlay.split("func _submenu_hover_visual() -> float:", 1)[1].split("\n\nfunc ", 1)[0]
    assert "1.34" in open_visual and "1.18" in open_visual
    assert "1.25" not in open_visual
    assert "1.32" in hover_visual and "1.12" in hover_visual
    assert "1.20" not in hover_visual
    submenu_open = overlay.split("func _open_submenu(parent_slot: int) -> void:", 1)[1].split("\n\nfunc ", 1)[0]
    assert "if _feel == AppSettingsStore.InteractionFeel.WHY:" in submenu_open
    assert "_submenu_open_velocity += 4.0 * _submenu_spring" in submenu_open


def test_ctrl_space_is_universal_but_plain_space_respects_text_input() -> None:
    app = read("scripts/app/app_root.gd")
    input_block = app.split("func _input(event: InputEvent) -> void:", 1)[1].split("\n\nfunc ", 1)[0]
    gestures = json.loads(read("config/interaction/gestures.json"))
    assert gestures["pie"]["trigger_physical_key"] == "Space"
    assert gestures["pie"]["text_input_requires_command_modifier"] is True
    assert "text_input_focused and _gesture_bindings.pie_text_input_requires_command_modifier and not command_modifier" in input_block
    assert "Ctrl/Command+Space remains the universal escape hatch" in input_block
    assert "pointer_motor_target" in input_block
    assert "if not text_input_focused and command_modifier" not in input_block


def test_recent_boards_have_repository_fallback_and_spatial_library_consistency() -> None:
    hub = read("scripts/ui/hub_screen.gd")
    catalog = read("scripts/interaction/app_action_catalog.gd")
    recent = hub.split("func _populate_recent_boards(context: InteractionContext) -> void:", 1)[1].split("\n\nfunc ", 1)[0]
    assert "settings.get_recent_board_ids()" in recent
    assert "for metadata: Dictionary in _all_boards:" in recent
    assert "AppSettingsStore.MAX_RECENT_BOARDS" in recent
    actions = {item["id"]: item for item in json.loads(read("config/pie/actions.json"))["actions"]}
    sections = actions["group.hub.sections"]["children"]
    assert sections.index("hub.show_modules") < sections.index("hub.show_library")
    panels = actions["group.board.panels"]["children"]
    assert panels.index("board.open_modules") < panels.index("board.open_library")


def test_settings_are_a_first_class_pie_context() -> None:
    context = read("scripts/interaction/interaction_context.gd")
    catalog = read("scripts/interaction/app_action_catalog.gd")
    router = read("scripts/interaction/handlers/settings_action_handler.gd")
    action_ids = read("scripts/interaction/app_action_id.gd")
    contexts = json.loads(read("config/pie/contexts.json"))["contexts"]
    assert "SETTINGS" in context
    assert "InteractionContext.Surface.SETTINGS:" in catalog
    settings_context = next(item for item in contexts if item["surface"] == "settings")
    expected = {
        "settings.show_controls", "settings.show_interface", "settings.show_audio",
        "settings.show_feel", "settings.show_performance", "settings.show_storage",
        "settings.show_developer", "settings.close",
    }
    assert expected <= {item["action"] for item in settings_context["items"]}
    for action in ("SETTINGS_SHOW_CONTROLS", "SETTINGS_SHOW_INTERFACE", "SETTINGS_SHOW_AUDIO",
                   "SETTINGS_SHOW_FEEL", "SETTINGS_SHOW_PERFORMANCE", "SETTINGS_SHOW_STORAGE",
                   "SETTINGS_SHOW_DEVELOPER", "SETTINGS_CLOSE"):
        assert action in action_ids
        assert action in router


def test_formula_prompt_is_viewport_owned_and_history_release_latches() -> None:
    formula = read("scripts/ui/possible_formula_paste_dialog.gd")
    history = read("scripts/ui/command_history_overlay.gd")
    assert "extends Control" in formula
    assert "VIEWPORT_MARGIN" in formula
    assert "_source_preview.scroll_active = true" in formula
    assert "CenterContainer" in formula
    assert "get_viewport().get_visible_rect().size" in formula
    assert "_card.custom_minimum_size = target" in formula
    assert "var _latched: bool = false" in history
    release = history.split("if not key_event.pressed and _is_direction_key", 1)[1].split("return true", 1)[0]
    assert "_latched = true" in release
    assert "_commit_selected()" not in release
