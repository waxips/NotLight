# SPDX-License-Identifier: GPL-3.0-or-later
class_name BoardStrokeInkAdapter
extends RefCounted

const PREVIEW_EXTENT: Vector2 = Vector2(400.0, 280.0)
const PREVIEW_MARGIN: float = 18.0


static func from_selection(runtime: BoardRuntime, entity_ids: PackedInt64Array) -> HandwrittenFormulaDraft:
	var draft: HandwrittenFormulaDraft = HandwrittenFormulaDraft.new()
	if runtime == null or entity_ids.is_empty():
		return draft
	var ordered_ids: Array[int] = []
	for entity_id: int in entity_ids:
		if not runtime.model.contains(entity_id) or runtime.model.get_entity_type(entity_id) != BoardEntityTypes.STROKE:
			return HandwrittenFormulaDraft.new()
		ordered_ids.append(entity_id)
	ordered_ids.sort_custom(func(left: int, right: int) -> bool:
		return runtime.model.strokes.get_index(left) < runtime.model.strokes.get_index(right)
	)
	var world_strokes: Array[PackedVector2Array] = []
	var world_bounds: Rect2 = Rect2()
	var initialized: bool = false
	for entity_id: int in ordered_ids:
		var bounds: Rect2 = runtime.model.get_entity_bounds(entity_id)
		var points: PackedVector2Array = runtime.model.strokes.get_world_points(entity_id, bounds)
		var rotation: float = runtime.model.transforms.get_rotation(entity_id)
		points = BoardTransformGeometry.rotate_points(points, bounds.get_center(), rotation)
		if points.is_empty():
			continue
		world_strokes.append(points)
		var visual_bounds: Rect2 = BoardTransformGeometry.enclosing_aabb(bounds, rotation)
		world_bounds = visual_bounds if not initialized else world_bounds.merge(visual_bounds)
		initialized = true
	if world_strokes.is_empty() or not initialized:
		return HandwrittenFormulaDraft.new()
	var available: Vector2 = PREVIEW_EXTENT - Vector2.ONE * PREVIEW_MARGIN * 2.0
	var safe_size: Vector2 = Vector2(maxf(world_bounds.size.x, 1.0), maxf(world_bounds.size.y, 1.0))
	var fit_scale: float = minf(available.x / safe_size.x, available.y / safe_size.y)
	var scaled_size: Vector2 = world_bounds.size * fit_scale
	var offset: Vector2 = (PREVIEW_EXTENT - scaled_size) * 0.5
	for stroke: PackedVector2Array in world_strokes:
		var fitted: PackedVector2Array = PackedVector2Array()
		for point: Vector2 in stroke:
			fitted.append((point - world_bounds.position) * fit_scale + offset)
		draft.expression.add_stroke(fitted)
	draft.source_stroke_ids = PackedInt64Array(ordered_ids)
	draft.source_world_bounds = world_bounds
	draft.target_world_position = world_bounds.get_center()
	return draft
