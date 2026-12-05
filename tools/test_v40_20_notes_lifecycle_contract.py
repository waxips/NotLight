from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def test_tab_bar_deferred_visibility_never_targets_detached_chips() -> None:
    tab_bar = read("scripts/notes/note_workspace_tab_bar.gd")

    assert "var _rebuild_generation: int = 0" in tab_bar
    assert "_rebuild_generation += 1" in tab_bar
    assert 'call_deferred("_ensure_active_visible", generation)' in tab_bar
    assert "func _ensure_active_visible(generation: int) -> void:" in tab_bar
    assert "generation != _rebuild_generation" in tab_bar
    assert "not active.is_inside_tree()" in tab_bar
    assert "not _scroll.is_ancestor_of(active)" in tab_bar
    assert "_scroll.ensure_control_visible(active)" in tab_bar
    assert "func _ensure_visible(control: Control)" not in tab_bar


def test_notes_workspace_close_explicitly_deactivates_live_embeds() -> None:
    preview = read("scripts/notes/note_preview_editor.gd")
    overlay = read("scripts/notes/note_workspace_overlay.gd")
    board_surface = read("scripts/notes/note_board_workspace_surface.gd")

    assert "var _embed_blocks: Array[NoteResourceEmbedBlock] = []" in preview
    assert "func deactivate_live_surfaces() -> void:" in preview
    assert "block.deactivate_live()" in preview
    assert "_embed_live_order.clear()" in preview
    assert "deactivate_module_embeds()" in preview
    assert "_embed_blocks.append(embed)" in preview
    assert "deactivate_live_surfaces()\n\t_embed_blocks.clear()" in preview

    close_start = overlay.index("func close_workspace() -> void:")
    close_end = overlay.index("\n\nfunc get_interaction_note_id", close_start)
    close_body = overlay[close_start:close_end]
    assert "_preview.flush_pending_edits()" in close_body
    assert "_preview.deactivate_live_surfaces()" in close_body
    assert close_body.index("_preview.deactivate_live_surfaces()") < close_body.index("visible = false")

    assert "_preview.deactivate_live_surfaces()" in overlay[overlay.index("func _exit_tree() -> void:"):overlay.index("func configure(")]
    assert "_preview.deactivate_live_surfaces()" in board_surface[board_surface.index("func _exit_tree() -> void:"):board_surface.index("func configure(")]


def test_hidden_rendered_notes_surfaces_do_not_keep_media_alive() -> None:
    overlay = read("scripts/notes/note_workspace_overlay.gd")
    board_surface = read("scripts/notes/note_board_workspace_surface.gd")

    overlay_mode = overlay[overlay.index("func _set_mode(requested_mode: int) -> void:"):overlay.index("func _open_note_in_tab", overlay.index("func _set_mode(requested_mode: int) -> void:"))]
    assert "if was_rendered and not will_be_rendered:" in overlay_mode
    assert "_preview.deactivate_live_surfaces()" in overlay_mode

    board_mode = board_surface[board_surface.index("func _set_mode(mode: int) -> void:"):board_surface.index("func _open_note", board_surface.index("func _set_mode(mode: int) -> void:"))]
    assert "if was_rendered and not will_be_rendered:" in board_mode
    assert "_preview.deactivate_live_surfaces()" in board_mode
