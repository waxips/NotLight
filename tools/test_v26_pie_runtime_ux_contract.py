from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(relative: str) -> str:
    return (ROOT / relative).read_text(encoding="utf-8")


def function_block(source: str, name: str) -> str:
    marker = f"func {name}"
    return source.split(marker, 1)[1].split("\n\nfunc ", 1)[0]


def test_submenu_hover_is_recomputed_every_frame_against_animated_geometry() -> None:
    overlay = read("scripts/ui/pie_menu_overlay.gd")
    process = function_block(overlay, "_process(delta: float) -> void:")
    assert "_refresh_hover_from_current_pointer()" in process
    submenu_hit = function_block(overlay, "_submenu_index_at(point: Vector2) -> int:")
    assert "_submenu_open_progress <" not in submenu_hit
    assert "_submenu_cell_index_at(point)" in submenu_hit
    assert "_submenu_direction_index_at(point)" in submenu_hit
    side_hit = function_block(overlay, "_side_submenu_cell_index_at(point: Vector2) -> int:")
    assert "_active_side_center()" in side_hit
    assert "_active_side_radius()" in side_hit


def test_open_submenu_persists_until_another_root_cell_is_explicitly_entered() -> None:
    overlay = read("scripts/ui/pie_menu_overlay.gd")
    evaluate = function_block(overlay, "_evaluate_hover(screen_position: Vector2) -> void:")
    assert "_should_switch_root_from_open_submenu(root_hit)" in evaluate
    assert "_close_submenu()" in evaluate
    assert "_set_root_hover(-1)" in evaluate
    # Neutral space is intentionally not a close path.
    neutral_tail = evaluate.split("# Neutral space does not close a submenu", 1)[1]
    assert "_close_submenu()" not in neutral_tail


def test_root_hit_geometry_is_bounded_like_reference_prototype() -> None:
    overlay = read("scripts/ui/pie_menu_overlay.gd")
    root_hit = function_block(overlay, "_root_slot_at(screen_position: Vector2) -> int:")
    assert "_root_cell_slot_at(screen_position)" in root_hit
    assert "_root_direction_slot_at(screen_position)" in root_hit
    bounded = function_block(overlay, "_root_cell_slot_at(screen_position: Vector2) -> int:")
    assert "screen_position - _display_center" in bounded
    assert "distance < _inner_radius" in bounded
    assert "distance > _outer_radius + 22.0" in bounded
    directional = function_block(overlay, "_root_direction_slot_at(screen_position: Vector2) -> int:")
    assert "screen_position - _gesture_origin" in directional
    assert "no outer radius" in directional


def test_opening_keeps_sector_angles_stable_and_content_tracks_animated_radius() -> None:
    overlay = read("scripts/ui/pie_menu_overlay.gd")
    polygon = function_block(overlay, "_root_sector_polygon(slot: int) -> PackedVector2Array:")
    assert "alternating" not in polygon
    assert "opening_rotation" not in polygon
    draw_root = function_block(overlay, "_draw_root_action(")
    assert "animated_outer" in draw_root
    assert "label_radius" in draw_root
    assert "_open_progress * 2.2" in draw_root


def test_settings_pie_navigation_updates_visible_controls_not_only_page_state() -> None:
    dialog = read("scripts/ui/settings_dialog.gd")
    action = function_block(dialog, "action_show_page(page: int) -> bool:")
    show_page = function_block(dialog, "_show_page(page: int) -> void:")
    assert "grab_focus()" in action
    assert "update_minimum_size()" in action
    assert "button_pressed = index == _current_page" in show_page
    assert "_pages[index].visible = is_current" in show_page
    assert "_page_scroll.scroll_vertical = 0" in show_page
