# SPDX-License-Identifier: GPL-3.0-or-later
# Run after importing the project with Godot 4.4.1:
# godot --headless --path . --script res://tools/render_motion_smoke_test.gd
extends SceneTree

var _failure_count: int = 0


func _initialize() -> void:
	_test_spatial_query()
	_test_ink_projection()
	_test_retained_lod()
	_test_camera_scheduler()
	if _failure_count == 0:
		print("NotLight v40_53 camera/ink runtime smoke test passed.")
	quit(0 if _failure_count == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failure_count += 1
		push_error(message)


func _test_spatial_query() -> void:
	var index: ChunkSpatialIndex = ChunkSpatialIndex.new(64.0, 4)
	_check(index.insert(1, Rect2(-20.0, -20.0, 20.0, 20.0)), "near origin insert failed")
	_check(index.insert(2, Rect2(100000.0, 100000.0, 20.0, 20.0)), "distant insert failed")
	# Old code materialized billions of chunk keys before recognizing this as
	# oversized. Both the index path and a very broad query must stay bounded.
	_check(index.insert(3, Rect2(-2000000.0, -2000000.0, 4000000.0, 4000000.0)), "oversized insert failed")
	var small: PackedInt64Array = index.query_rect(Rect2(0.0, 0.0, 1.0, 1.0))
	_check(small.has(1) and small.has(3) and not small.has(2) and small.size() == 2, "inclusive edge/oversized query failed")
	var wide: PackedInt64Array = index.query_rect(Rect2(-1000000.0, -1000000.0, 2000000.0, 2000000.0))
	_check(wide.size() == 3 and wide.has(1) and wide.has(2) and wide.has(3), "sparse wide query lost records")
	_check(index.update(3, Rect2(120.0, 120.0, 5.0, 5.0)), "oversized to regular update failed")
	_check(not index.query_rect(Rect2(0.0, 0.0, 1.0, 1.0)).has(3), "stale oversized membership")
	_check(index.remove(3) and not index.query_rect(Rect2(100.0, 100.0, 50.0, 50.0)).has(3), "remove left stale membership")


func _test_ink_projection() -> void:
	var points: PackedVector2Array = PackedVector2Array([Vector2(12.0, 20.0), Vector2(30.0, 55.0), Vector2(81.0, 77.0)])
	var camera: Vector2 = Vector2(22.0, 31.0)
	var viewport_size: Vector2 = Vector2(1440.0, 900.0)
	for current_zoom: float in [1.0, 2.0, 4.0, 8.0]:
		var factor: float = StrokeBatchRenderer.antialias_scale_for_zoom(current_zoom)
		var projected: PackedVector2Array = StrokeGeometry.project_points_to_screen(points, camera, current_zoom, viewport_size)
		var anchor: Vector2 = points[0]
		var scale_transform: Transform2D = Transform2D(0.0, Vector2.ONE * factor, 0.0, -anchor * factor)
		var inverse_transform: Transform2D = Transform2D(0.0, Vector2.ONE / factor, 0.0, anchor)
		var compensated: PackedVector2Array = inverse_transform * (scale_transform * points)
		# Nominal geometry/width must not change when AA precision changes.
		for i: int in range(points.size()):
			_check(compensated[i].is_equal_approx(points[i]), "AA changed world-space geometry")
			_check(projected[i].is_equal_approx((points[i] - camera) * current_zoom + viewport_size * 0.5), "native projection changed preview position")
		var screen_feather: float = 1.25 * current_zoom / factor
		_check(screen_feather > 0.9 and screen_feather < 1.6, "AA feather is not close to pixel scale")
	_check(is_equal_approx(StrokeBatchRenderer.antialias_scale_for_zoom(0.1), 1.0), "far zoom unexpectedly changed the existing LOD AA path")


func _test_retained_lod() -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in range(321):
		points.append(Vector2(float(i), 0.0 if i < 160 else float(i - 160)))
	var simplified: PackedVector2Array = StrokeGeometry.simplify_render_polyline(points, 0.5, 96)
	_check(simplified.size() < 32, "Chord LOD did not remove straight samples")
	_check(simplified[0] == points[0] and simplified[-1] == points[-1], "LOD changed endpoints")
	_check(simplified.has(points[160]), "LOD erased a significant corner")
	var runtime: BoardRuntime = BoardRuntime.new()
	var command: CreateStrokeCommand = CreateStrokeCommand.new(points, StrokeStore.STYLE_PEN, Color.PURPLE, 3.0)
	_check(runtime.commands.execute(command, runtime), "Cannot create LOD test stroke")
	var id: int = command.created_entity_id
	var bounds: Rect2 = runtime.model.get_entity_bounds(id)
	var source: PackedVector2Array = runtime.model.strokes.get_local_points(id)
	var renderer: StrokeBatchRenderer = StrokeBatchRenderer.new()
	renderer.configure(runtime)
	renderer.rebuild(PackedInt64Array([id]), 1.0, int(BoardRenderPolicy.LodLevel.FULL))
	var full: PackedVector2Array = renderer._render_points(id, bounds)
	_check(full == runtime.model.strokes.get_world_points(id, bounds), "FULL must retain exact pen path")
	renderer.rebuild(PackedInt64Array([id]), 0.35, int(BoardRenderPolicy.LodLevel.LOW))
	var far: PackedVector2Array = renderer._render_points(id, bounds)
	_check(far.size() < full.size(), "LOW retained path not reduced")
	_check(far[0].is_equal_approx(full[0]) and far[-1].is_equal_approx(full[-1]), "LOW changed stroke endpoints")
	var moved: PackedVector2Array = renderer._render_points(id, Rect2(bounds.position + Vector2(100, 50), bounds.size))
	_check(moved.size() == far.size() and moved[0].is_equal_approx(far[0] + Vector2(100, 50)), "LOD local cache did not translate")
	_check(runtime.model.strokes.get_local_points(id) == source, "LOD mutated canonical stroke")
	renderer.free()
	var view: NativeBoardView = NativeBoardView.new()
	view._runtime = runtime
	view.size = Vector2(1440, 900)
	view.zoom = 0.35
	view._camera_render_motion = true
	view._stroke_render_lod = int(BoardRenderPolicy.LodLevel.FULL)
	view._stroke_coverage_rect = Rect2(-10000, -10000, 20000, 20000)
	_check((view._motion_missing_coverage_mask() & NativeBoardView.RENDER_REFRESH_STROKE) != 0, "Zoom-out LOD must refresh even with retained coverage")
	view._stroke_render_lod = int(BoardRenderPolicy.LodLevel.LOW)
	_check((view._motion_missing_coverage_mask() & NativeBoardView.RENDER_REFRESH_STROKE) == 0, "Stable LOD unexpectedly requests refresh")
	view.free()


func _test_camera_scheduler() -> void:
	var runtime: BoardRuntime = BoardRuntime.new()
	var command: CreateStrokeCommand = CreateStrokeCommand.new(PackedVector2Array([Vector2.ZERO, Vector2(20.0, 10.0)]), StrokeStore.STYLE_PEN, Color.PURPLE, 3.0)
	_check(runtime.commands.execute(command, runtime), "could not populate scheduler test board")
	var view: NativeBoardView = NativeBoardView.new()
	# No tree/renderer needed for these scheduler admission invariants.
	view._runtime = runtime
	view.size = Vector2(1440.0, 900.0)
	view.camera_position = Vector2.ZERO
	view.zoom = 1.0
	view._target_camera_position = Vector2(1000.0, 0.0)
	view._target_zoom = 8.0
	view._camera_render_motion = true
	view._view_render_dirty = true
	view._stroke_coverage_rect = Rect2(-1000.0, -800.0, 2000.0, 1600.0)
	view._render_quality_zooms[NativeBoardView.RENDER_REFRESH_STROKE] = 1.0
	_check(view._render_visible_world_rect().get_center().is_equal_approx(Vector2.ZERO), "motion should use actual view, not distant target")
	_check(view._motion_missing_coverage_mask() == 0, "covered view triggered geometry refresh or empty categories")
	_check(is_equal_approx(view._render_quality_zoom(NativeBoardView.RENDER_REFRESH_STROKE, 8.0), 1.0), "motion requested a new quality tier")
	view._schedule_deferred_view_refresh_if_ready()
	_check(view._render_pending_mask == 0 and view._view_render_dirty, "quality catch-up was prematurely committed")
	view._stroke_coverage_rect = Rect2(-100.0, -100.0, 200.0, 200.0)
	view._schedule_deferred_view_refresh_if_ready()
	_check(view._motion_coverage_mask == NativeBoardView.RENDER_REFRESH_STROKE, "urgent uncovered stroke category not admitted")
	view._motion_refresh_deadlines[NativeBoardView.RENDER_REFRESH_STROKE] = Time.get_ticks_usec() + 1000000
	view._schedule_deferred_view_refresh_if_ready()
	_check(view._motion_coverage_mask == 0, "motion cooldown ignored")
	view._render_force_mask = NativeBoardView.RENDER_REFRESH_FORMULA
	view._render_model_pending_mask = NativeBoardView.RENDER_REFRESH_STROKE
	view._render_pending_mask = NativeBoardView.RENDER_REFRESH_ALL
	view._mark_view_dirty()
	_check(view._render_pending_mask == (NativeBoardView.RENDER_REFRESH_FORMULA | NativeBoardView.RENDER_REFRESH_STROKE), "new camera input discarded durable changes or retained stale work")
	view._camera_render_motion = false
	view._schedule_deferred_view_refresh_if_ready()
	_check(not view._view_render_dirty and view._view_reconcile_mask == NativeBoardView.RENDER_REFRESH_STROKE, "idle quality reconciliation was lost")
	_check(is_equal_approx(view._render_quality_zoom(NativeBoardView.RENDER_REFRESH_STROKE, 8.0), 8.0), "idle quality was not restored")
	var existing: Rect2 = Rect2(-4000.0, -4000.0, 8000.0, 8000.0)
	var visible: Rect2 = Rect2(-100.0, -100.0, 200.0, 200.0)
	var desired: Rect2 = visible.grow(300.0)
	view._camera_render_motion = true
	_check(view._coverage_is_reusable(existing, visible, desired), "coverage shrank during zoom-in")
	view._camera_render_motion = false
	_check(not view._coverage_is_reusable(existing, visible, desired), "excessive idle coverage was never trimmed")
	view.free()
