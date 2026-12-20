# SPDX-License-Identifier: GPL-3.0-or-later
"""Static source contracts; actual Godot behavior is covered by the smoke script."""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

def read(name):
    return (ROOT / name).read_text(encoding="utf-8")

def test_style_pattern_spans_protected_math():
    markup = read("scripts/rich/rich_markup.gd")
    body = markup.split("static func _append_emphasis(", 1)[1]
    pattern = re.compile(json.loads(re.search(r'pattern\.compile\(("(?:\\.|[^"\\])*")\)', body).group(1)))
    protected = chr(0xF0000)
    bold = pattern.fullmatch(f"**Speed {protected} is constant**")
    assert bold and bold.group(1) == "**" and protected in bold.group(2)
    assert pattern.fullmatch(f"==Speed {protected}==")
    assert 'piece["flags"] = flags' in markup
    assert 'piece["heading"] = heading' in markup

def test_conservative_table_math_and_literal_optout():
    markup = read("scripts/rich/rich_markup.gd")
    literal = re.search(r'function_pattern\.compile\(("(?:\\.|[^"\\])*")\)', markup).group(1)
    pattern = re.compile(json.loads(literal))
    for value in ("s(t)", "(s(t))", "v_0", "(a_0)"):
        assert pattern.fullmatch(value)
    for value in ("`s(t)`", "(s(t)", "function(t)", "(text)"):
        assert not pattern.fullmatch(value)
    assert 'return segments(source)' in markup

def test_formula_compact_region_and_mipmap_budget():
    worker = read("scripts/workers/formula_image_load_worker.gd")
    assert "ink_region.position -= region.position" in worker
    assert "width * height <= 1024 * 1024" in worker
    assert "image.generate_mipmaps()" in worker
    assert 'notlight_ink_rect' in read("scripts/media/formula_render_service.gd")
    assert "AtlasTexture.new()" in read("scripts/rich/rich_math_texture.gd")
    for name in ("scripts/rich/rich_content_layout.gd", "scripts/ai/notlight_ai_rich_text.gd"):
        assert "NotLightRichMathTexture.compact(texture)" in read(name)

def test_editor_uses_modal_shell_and_commits_cell_before_navigation():
    editor = read("scripts/rich/rich_content_editor.gd")
    assert "extends Control" in editor and "extends Window" not in editor
    assert "ControlLayoutWarmup" in editor and "SettingsModalPanel" in editor
    assert "_preview.cell_selected.connect(_select_cell)" in editor
    assert "if _cell_dirty and not _set_cell():" in editor
    assert "KEY_TAB" in editor and "key.shift_pressed" in editor
    assert "left.hide()" in editor and "body_scroll" in editor
    assert '"rich.as_math"' in editor and '"rich.as_text"' in editor

def test_rich_content_stays_behind_strokes_and_retained_geometry_bounded():
    board = read("scripts/board/native_board_view.gd")
    assert board.index('_world_root.add_child(_rich_cards_layer)') < board.index('_world_root.add_child(_stroke_renderer)')
    ink = read("scripts/render/translucent_ink.gd")
    assert "Geometry2D.offset_polyline" in ink and "active.size() % 2" in ink
    assert "MAX_SWEEP_WORK" in ink and "MAX_CACHED_VERTICES" in ink
    # Completed ink is now cached against original world points before simplification.
    assert 'cached["points"] == points' in ink
    assert ink.index('cached["points"] == points') < ink.index("StrokeGeometry.simplify_polyline_fast")
    pen = read("scripts/render/stroke_batch_renderer.gd").split("static func _draw_round_polyline(", 1)[1].split("\n\nstatic func ", 1)[0]
    assert "canvas.draw_polyline(points, color, width, true)" in pen
    assert "NotLightTranslucentInk" not in pen

def test_chat_zoom_and_code_blocks_use_shared_structure():
    panel = read("scripts/ai/notlight_ai_panel.gd")
    assert "InputEventMagnifyGesture" in panel and "wheel.ctrl_pressed" in panel
    assert "_chat.get_global_rect().has_point" in panel
    assert "_context_dialog.borderless = true" in panel
    assert "_context_preview_body.configure" in panel and "_context_source_toggle" in panel
    text = read("scripts/ai/notlight_ai_rich_text.gd")
    assert "_add_code_block(content)" in text and "body.push_mono()" in text
    assert "view.display_scale = _reading_scale" in text
    assert "_code_block(content, cursor, width)" in read("scripts/rich/rich_content_layout.gd")
