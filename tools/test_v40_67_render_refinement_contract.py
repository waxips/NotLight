# SPDX-License-Identifier: GPL-3.0-or-later
"""Static source integration guards; actual geometry and GPU tests require Godot."""
from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]

def read(name):
    return (ROOT / name).read_text(encoding="utf-8")

def test_zoom_out_lod_admitted_during_motion():
    board = read("scripts/board/native_board_view.gd")
    assert "stroke_lod_for_zoom_hysteretic(zoom, _stroke_render_lod)) > _stroke_render_lod" in board
    assert "_motion_refresh_deadlines" in board
    assert "stroke_lod_for_zoom_hysteretic(reference_zoom, _stable_stroke_lod_level)" in board
    assert "stroke_lod_detail" in read("scripts/settings/app_settings_store.gd")

def test_retained_lod_preserves_source_and_bounded_cache():
    renderer = read("scripts/render/stroke_batch_renderer.gd")
    assert "return runtime.model.strokes.get_world_points(entity_id, bounds)" in renderer
    assert "StrokeGeometry.simplify_render_polyline(" in renderer
    assert "variants.size() >= 3" in renderer and "_simplified_cache.size() > 8192" in renderer
    assert "candidate - anchor <= 24" in read("scripts/core/stroke_geometry.gd")
    assert "LOD mutated canonical stroke" in read("tools/render_motion_smoke_test.gd")

def test_rich_math_retry_reconciles_queue_backpressure():
    service = read("scripts/media/formula_render_service.gd")
    assert "func is_texture_request_pending" in service
    for pending in ("_loading_keys.has(key)", "_raster_requests.has(key)", "waiters.has(key)", "_waiting_requests.has(identity)"):
        assert pending in service.split("func is_texture_request_pending", 1)[1].split("\nfunc ", 1)[0]
    layout = read("scripts/rich/rich_content_layout.gd")
    assert "_requested.erase(latex)" in layout and "get_failure_message(key)" in layout
    assert "create_timer(0.65).timeout.connect(_retry_visible_rich_math)" in read("scripts/board/native_board_view.gd")
    assert "_math_retry.timeout.connect(_poll_math)" in read("scripts/rich/rich_content_view.gd")

def test_measured_math_em_and_screen_raster_tier():
    worker = read("scripts/workers/formula_image_load_worker.gd")
    assert "Vector2(used.size) * logical_size / Vector2(width, height)" in worker
    assert "notlight_logical_ink" in read("scripts/media/formula_render_service.gd")
    assert "measured * (em / 18.0)" in read("scripts/rich/rich_math_texture.gd")
    layout = read("scripts/rich/rich_content_layout.gd")
    assert "func set_math_scale" in layout and "_math_extent(latex)" in layout
    assert "NotLightRichMathTexture.fitted_size" in layout

def test_shared_rounded_cards_and_icon_assets():
    assert "NotLightVisualRenderer.rounded_card" in read("scripts/rich/rich_content_layout.gd")
    assert "NotLightVisualRenderer.rounded_card" in read("scripts/board/native_board_view.gd")
    for kind in ("rectangle", "square", "rounded", "ellipse", "circle", "triangle", "diamond", "polygon", "star", "line", "arrow"):
        assert ET.parse(ROOT / f"assets/icons/shape_{kind}.svg").getroot().tag.endswith("svg")
        assert f'preload("res://assets/icons/shape_{kind}.svg")' in read("scripts/visual/visual_objects.gd")
    assert "_shape_menu.add_icon_item" in read("scripts/ui/board_screen.gd")

def test_graph_header_context_and_pole_guard():
    visual = read("scripts/visual/visual_objects.gd")
    assert '"show_formula": true' in visual and 'table_default and not state.has("show_formula")' in visual
    assert 'state["show_formula"] = _graph_cell_show_formula.button_pressed' in read("scripts/rich/rich_content_editor.gd")
    renderer = read("scripts/visual/visual_renderer.gd")
    assert 'graph_plot_rect(rect, state)' in renderer and 'else 22.0' in renderer
    assert "zero_verified" in read("scripts/visual/function_graph.gd")
    assert "No line across off-grid pole" in read("tools/visual_objects_smoke_test.gd")
