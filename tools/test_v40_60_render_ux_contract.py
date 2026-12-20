# SPDX-License-Identifier: GPL-3.0-or-later
"""Static integration contracts. Runtime geometry and input checks live in the Godot smoke test."""
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]

def read(name):
    return (ROOT / name).read_text(encoding='utf-8')

def test_retained_card_reuses_draw_commands():
    card = read('scripts/rich/rich_retained_card.gd')
    assert 'position = screen_rect.get_center()' in card
    assert 'scale = Vector2.ONE * (zoom_value / density)' in card
    assert 'if changed:\n\t\tqueue_redraw()' in card
    assert '_layout_revision != layout.revision' in card
    board = read('scripts/board/native_board_view.gd')
    assert 'card.update_card(layout' in board and '_hide_unused_rich_cards()' in board
    assert 'doc.apply_dimensions(state)' in board

def test_ink_world_cache_and_bounded_live_preview():
    ink = read('scripts/render/translucent_ink.gd')
    assert 'hash([points, width, edge_width])' in ink
    assert 'LIVE_POINTS: int = 96' in ink and 'else 18000' in ink
    assert 'if cache_geometry and edge_width > 0.0:' in ink
    renderer = read('scripts/render/stroke_batch_renderer.gd')
    path = renderer.split('static func draw_retained_stroke(', 1)[1].split('static func draw_stroke(', 1)[0]
    assert path.index('STYLE_HIGHLIGHTER') < path.index('var factor: float')

def test_explicit_math_and_layout_alignment():
    markup = read('scripts/rich/rich_markup.gd')
    assert 'group_id == 4 and not looks_like_math(latex)' not in markup
    layout = read('scripts/rich/rich_content_layout.gd')
    assert 'extent * scale_value) * 0.5' in layout
    assert 'NotLightRichMathTexture.ink_height' in layout
    assert 'EXTENT: float = 768.0' in layout
    assert 'if only_math:' in layout and 'align = 1' in layout
    assert 'backgrounds[col].rect.get_center().y - cell_content_bounds[col].get_center().y' in layout

def test_table_dimensions_persist_through_editor_and_creation():
    content = read('scripts/rich/rich_content.gd')
    assert '"column_widths": Array(widths)' in content and '"row_heights": Array(heights)' in content
    editor = read('scripts/rich/rich_content_editor.gd')
    assert '_preview.dimension_requested.connect(_resize_from_preview)' in editor
    assert 'source_accepted.emit(doc.source, NotLightRichContent.state_for(doc.source, _widths, _heights))' in editor
    view = read('scripts/rich/rich_content_view.gd')
    assert 'dimension_requested.emit(' in view and 'Control.CURSOR_HSIZE' in view
    board = read('scripts/ui/board_screen.gd')
    assert 'next["instance_state"] = dimensions' in board
    assert 'previous_doc.apply_dimensions' in board

def test_selection_overlay_and_modal_theme():
    board = read('scripts/board/native_board_view.gd')
    draw = board.split('func _draw() -> void:', 1)[1].split('\n\nfunc ', 1)[0]
    assert draw.index('_draw_selection_overlay()') < draw.index('_draw_editor_selection_overlay()')
    assert 'NotLightTheme.selection_palette(background, base_color)' in board
    theme = read('scripts/ui/notlight_theme.gd')
    assert 'relative_luminance' in theme and 'readable >= 4.5' in theme
    assert '"embedded_unfocused_border"' in theme and '"HScrollBar", "VScrollBar"' in theme
    assert 'font_selected_color' in theme

def test_context_toolbar_tree_order():
    board = read('scripts/ui/board_screen.gd')
    assert 'move_child(toolbar, _board_view.get_index() + 1)' in board
    assert '_rich_toolbar.z_index = 220' in board and 'rail.z_index = 300' in board
