"""Source-level regression guards; actual GDScript execution is in the smoke test."""
from pathlib import Path
import math
import re

ROOT = Path(__file__).resolve().parents[1]

def source(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")

def function(text: str, name: str) -> str:
    match = re.search(rf"^(?:static )?func {name}\(.*?(?=\n(?:static )?func |\Z)", text, re.S | re.M)
    assert match, name
    return match.group()

def test_camera_motion_admits_only_needed_coverage_and_durable_edits():
    board = source("scripts/board/native_board_view.gd")
    schedule = function(board, "_schedule_deferred_view_refresh_if_ready")
    assert "_motion_missing_coverage_mask()" in schedule
    assert "_motion_refresh_deadlines" in schedule
    assert "_queue_render_refresh(_motion_coverage_mask, false)" in schedule
    assert schedule.index("_queue_render_refresh(_motion_coverage_mask, false)") < schedule.index("_view_render_dirty = false")
    assert "_view_reconcile_mask = _nonempty_render_mask()" in schedule
    flush = function(board, "_flush_render_refresh_queue")
    assert "eligible_mask &= _render_force_mask | urgent_mask" in flush
    assert "urgent_mask |= _render_model_pending_mask" in flush
    assert "_content_handoff_deadline_usec" in flush
    assert "if view_reconcile:\n\t\t\t\tbreak" in flush
    dirty = function(board, "_mark_view_dirty")
    assert "_render_pending_mask &= durable_mask" in dirty
    assert "_render_force_mask | _render_model_pending_mask" in dirty

def test_actual_view_and_frozen_quality_during_motion():
    board = source("scripts/board/native_board_view.gd")
    assert "camera_position - world_size * 0.5" in function(board, "_render_visible_world_rect")
    assert "return zoom if _camera_render_motion else _target_zoom" in function(board, "_render_reference_zoom")
    assert "_render_quality_zooms[refresh_kind]" in function(board, "_render_quality_zoom")
    reusable = function(board, "_coverage_is_reusable")
    assert reusable.index("if _camera_render_motion:\n\t\treturn true") < reusable.index("coverage_retention_ratio")
    for kind in ("image", "pdf", "formula", "video", "audio", "note_portal", "stroke", "connector"):
        method = function(board, f"_perform_{kind}_refresh")
        assert "_render_visible_world_rect()" in method
        assert "_render_quality_zoom(" in method
        assert "_same_render_candidates(" in method
    assert "_same_render_candidates(" in function(board, "_perform_text_refresh")

def test_spatial_queries_are_bounded_before_materializing_keys():
    text = source("scripts/core/chunk_spatial_index.gd")
    query = function(text, "query_rect")
    assert "_rect_to_chunk_keys" not in query
    assert "_chunk_span_count(min_key, max_key)" in query
    assert "for entity_key: Variant in _bounds_by_entity:" in query
    insert = function(text, "_index_entity")
    assert insert.index("_chunk_span_count(min_key, max_key)") < insert.index("_rect_to_chunk_keys(normalized)")

def test_retained_ink_aa_uses_inverse_transform_and_both_handoffs():
    stroke = source("scripts/render/stroke_batch_renderer.gd")
    draw = function(stroke, "draw_retained_stroke")
    assert "draw_points = local_transform * points" in draw
    assert "draw_width = width * factor" in draw
    assert "canvas.draw_set_transform(anchor, 0.0, Vector2.ONE / factor)" in draw
    assert "canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)" in draw
    assert draw.index("style_id == StrokeStore.STYLE_SPRAY") < draw.index("draw_width = width * factor")
    assert "draw_retained_stroke(self" in function(stroke, "_draw")
    handoff = source("scripts/render/stroke_handoff_renderer.gd")
    assert "StrokeBatchRenderer.draw_retained_stroke(" in handoff
    assert "StrokeBatchRenderer.antialias_scale_for_zoom(" in handoff
    assert "_draw_cached_spray(entity_id)" in function(stroke, "_draw")
    base = float(re.search(r"AA_ZOOM_BUCKET_BASE: float = ([\d.]+)", stroke).group(1))
    for zoom in (1, 2, 4, 8):
        factor = max(1, base ** round(math.log(zoom, base)))
        assert 0.9 < 1.25 * zoom / factor < 1.6

def test_formula_ready_only_invalidates_relevant_batch():
    formula = source("scripts/render/formula_batch_renderer.gd")
    assert "_waiting_for_backend or _requested_texture_keys.has(cache_key)" in function(formula, "notify_texture_ready")
    assert "_requested_texture_keys.clear()" in function(formula, "_draw")
    assert "_requested_texture_keys[cache_key] = true" in function(formula, "_draw_formula")
    board = source("scripts/board/native_board_view.gd")
    process = function(board, "_process")
    assert "if not render_interaction_active and _interaction_idle_seconds >= input_quiet_seconds:\n\t\t_apply_formula_frame_measurements()" in process
