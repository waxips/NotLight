from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(relative: str) -> str:
    return (ROOT / relative).read_text(encoding="utf-8")


def test_large_formula_clipboard_prompt_is_bounded_and_scrollable() -> None:
    dialog = read("scripts/ui/possible_formula_paste_dialog.gd")
    assert "RichTextLabel" in dialog
    assert "_source_preview.fit_content = false" in dialog
    assert "_source_preview.scroll_active = true" in dialog
    assert "_source_preview.selection_enabled = true" in dialog
    assert "extends Control" in dialog
    assert "set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)" in dialog
    assert "func _fit_card_to_viewport() -> void:" in dialog
    assert "available_height" in dialog
    assert "get_viewport().get_visible_rect().size" in dialog
    assert "_card.custom_minimum_size = target" in dialog
    assert 'call_deferred("_fit_card_to_viewport")' in dialog


def test_hold_history_uses_physical_keys_and_stays_separate_from_ctrl_undo() -> None:
    board = read("scripts/ui/board_screen.gd")
    overlay = read("scripts/ui/command_history_overlay.gd")
    assert "var physical_key: Key = _physical_keycode(key_event)" in board
    assert "event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode" in board
    assert "key_event.ctrl_pressed or key_event.meta_pressed or key_event.alt_pressed" in board
    assert "_active_text_input_has_focus()" in board
    assert "_is_direction_key(_physical_keycode(key_event))" in overlay


def test_notes_do_not_steal_focus_into_search_or_title_on_open() -> None:
    notes = read("scripts/notes/note_workspace_overlay.gd")
    open_note = notes.split("func open_note(", 1)[1].split("\n\nfunc ", 1)[0]
    open_browser = notes.split("func open_browser()", 1)[1].split("\n\nfunc ", 1)[0]
    create_note = notes.split("func _create_note()", 1)[1].split("\n\nfunc ", 1)[0]
    open_graph = notes.split("func open_graph(", 1)[1].split("\n\nfunc ", 1)[0]
    assert "_search.grab_focus()" not in open_note
    assert "_search.grab_focus()" not in open_browser
    assert "_title_edit.grab_focus()" not in create_note
    assert "_release_incidental_text_focus()" in open_note
    assert "_release_incidental_text_focus()" in open_browser
    assert "_release_incidental_text_focus()" in open_graph


def test_pie_uses_viewport_solver_and_high_energy_feedback_without_changing_hit_geometry() -> None:
    overlay = read("scripts/ui/pie_menu_overlay.gd")
    solver = read("scripts/interaction/pie_layout_solver.gd")
    motion = read("scripts/interaction/pie_motion_profile.gd")
    assert "PieLayoutSolver.solve" in overlay
    assert "SIDE_CANDIDATE_OFFSETS" in solver
    assert "_best_side_candidate" in solver
    assert "_best_half_candidate" in solver
    assert "_hover_pulse" in overlay
    assert "_shockwave_energy" in overlay
    assert "_angular_velocity" in overlay
    assert "_visual_rotation" in overlay
    assert "_active_side_center" in overlay
    assert "_submenu_hover_value" in overlay
    assert "_root_neighbor_strength" in overlay
    assert "InteractionFeel.WHY" in motion
    # Hit testing stays on logical fixed directions; visual rotation is draw-only.
    root_hit = overlay.split("func _root_slot_at(", 1)[1].split("\n\nfunc ", 1)[0]
    assert "_visual_rotation" not in root_hit


def test_recent_boards_use_typed_dynamic_invocation() -> None:
    settings = read("scripts/settings/app_settings_store.gd")
    catalog = read("scripts/interaction/app_action_catalog.gd")
    overlay = read("scripts/ui/pie_menu_overlay.gd")
    app_root = read("scripts/app/app_root.gd")
    assert "const MAX_RECENT_BOARDS: int = 5" in settings
    assert "record_recent_board(board_id)" in app_root
    assert "AppActionDefinition.make_dynamic" in catalog
    assert "AppActionInvocation.make(action, _context)" in overlay
    assert "action.display_label()" in overlay


def test_interactive_setting_changes_are_throttled_without_rebuilding_theme_each_tick() -> None:
    settings = read("scripts/settings/app_settings_store.gd")
    app_root = read("scripts/app/app_root.gd")
    assert "INTERACTIVE_BROADCAST_INTERVAL_SECONDS: float = 1.0 / 60.0" in settings
    assert "if _interactive_broadcast_timer.is_stopped():" in settings
    reactivity = settings.split("func set_pie_reactivity", 1)[1].split("\n\nfunc ", 1)[0]
    assert "_commit_change(true)" in reactivity
    assert "_applied_palette_signature" in app_root
    assert "if palette_signature != _applied_palette_signature" in app_root


def test_video_source_info_exposes_codec_pixel_format_and_bitrate_for_diagnostics() -> None:
    tools = read("scripts/media/ffmpeg_tools.gd")
    overlay = read("scripts/ui/video_player_overlay.gd")
    assert "codec_name" in tools
    assert "pix_fmt" in tools
    assert 'format=duration,size,bit_rate' in tools
    assert 'metadata.get("pixel_format"' in overlay
    assert 'metadata.get("bitrate"' in overlay
    assert 'metadata.get("video_profile"' in overlay
    assert 'metadata.get("video_level"' in overlay
