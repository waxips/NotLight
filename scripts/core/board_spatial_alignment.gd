# SPDX-License-Identifier: GPL-3.0-or-later
class_name BoardSpatialAlignment
extends RefCounted

const KEYS: Array[String] = ["alignment.left", "alignment.center_x", "alignment.right", "alignment.top", "alignment.center_y", "alignment.bottom", "alignment.distribute_x", "alignment.distribute_y"]
const SNAP_PIXELS: float = 6.0
const SEARCH_PIXELS: float = 180.0
const MAX_CANDIDATES: int = 384

static func bounds_for(runtime: BoardRuntime, ids: PackedInt64Array) -> Rect2:
	var result: Rect2 = Rect2()
	var first: bool = true
	for id: int in ids:
		if not runtime.model.contains(id): continue
		var bounds: Rect2 = runtime.spatial_index.get_bounds(id)
		result = bounds if first else result.merge(bounds)
		first = false
	return result

# A complete group is a single alignment unit. Partial groups and locked
# selections are rejected rather than unexpectedly moving unselected members.
static func units(runtime: BoardRuntime, ids: PackedInt64Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var seen: Dictionary = {}
	var selected: Dictionary = {}
	for id: int in ids: selected[id] = true
	for id: int in ids:
		if seen.has(id): continue
		if not runtime.model.contains(id) or runtime.model.transforms.is_locked(id) or runtime.model.get_entity_type(id) == BoardEntityTypes.CONNECTOR or not runtime.model.transforms.is_visible(id):
			return []
		var group_id: int = runtime.groups.group_of(id)
		var members: PackedInt64Array = runtime.groups.members(group_id) if group_id > 0 else PackedInt64Array([id])
		for member: int in members:
			if not selected.has(member) or not runtime.model.contains(member) or runtime.model.transforms.is_locked(member) or not runtime.model.transforms.is_visible(member): return []
			seen[member] = true
		result.append({"ids": members, "bounds": bounds_for(runtime, members), "id": id})
	return result

static func execute(runtime: BoardRuntime, mode: int) -> bool:
	if runtime == null or mode < 0 or mode >= KEYS.size(): return false
	var items: Array[Dictionary] = units(runtime, runtime.selection.get_selected_ids())
	if items.size() < (3 if mode >= 6 else 2): return false
	var axis: int = 0 if mode < 3 or mode == 6 else 1
	var combined: Rect2 = items[0]["bounds"]
	for item: Dictionary in items:
		var item_bounds: Rect2 = item["bounds"]
		combined = combined.merge(item_bounds)
	var deltas: Dictionary = {}
	if mode < 6:
		var edge: int = mode % 3
		var target: float = combined.position[axis] + combined.size[axis] * float(edge) * 0.5
		for item: Dictionary in items:
			var bounds: Rect2 = item["bounds"]
			var delta: Vector2 = Vector2.ZERO
			delta[axis] = target - bounds.position[axis] - bounds.size[axis] * float(edge) * 0.5
			for id: int in item["ids"]: deltas[id] = delta
	else:
		items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var aa: Rect2 = a["bounds"]
			var bb: Rect2 = b["bounds"]
			return int(a["id"]) < int(b["id"]) if aa.position[axis] == bb.position[axis] else aa.position[axis] < bb.position[axis])
		var total: float = 0.0
		for item: Dictionary in items:
			var bounds: Rect2 = item["bounds"]
			total += bounds.size[axis]
		# Keep all items non-overlapping, expanding the occupied span if needed.
		var gap: float = maxf(0.0, (combined.size[axis] - total) / float(items.size() - 1))
		var cursor: float = combined.position[axis]
		for item: Dictionary in items:
			var bounds: Rect2 = item["bounds"]
			var delta: Vector2 = Vector2.ZERO
			delta[axis] = cursor - bounds.position[axis]
			for id: int in item["ids"]: deltas[id] = delta
			cursor += bounds.size[axis] + gap
	var ids: PackedInt64Array = runtime.selection.get_selected_ids()
	var before: Array[Rect2] = []
	var after: Array[Rect2] = []
	var rotations: PackedFloat32Array = PackedFloat32Array()
	var changed: bool = false
	for id: int in ids:
		var bounds: Rect2 = runtime.model.get_entity_bounds(id)
		var delta: Vector2 = deltas[id]
		before.append(bounds)
		after.append(Rect2(bounds.position + delta, bounds.size))
		rotations.append(runtime.model.transforms.get_rotation(id))
		changed = changed or not delta.is_zero_approx()
	if not changed: return false
	var command: TransformEntitiesCommand = TransformEntitiesCommand.new(ids, before, after, rotations, rotations)
	command.label = NotLightL10n.text(KEYS[mode])
	command.merge_key = StringName()
	command.before_routes = BoardGroupStore.capture_routes(runtime, ids)
	command.after_routes = command.before_routes.duplicate(true)
	# Translate manual bends only when both endpoints move equally. Otherwise
	# preserve the user's world-space route and let endpoints follow normally.
	for link: Variant in command.before_routes:
		var source_delta: Vector2 = deltas[runtime.model.connectors.get_source_entity_id(int(link))]
		var target_delta: Vector2 = deltas[runtime.model.connectors.get_target_entity_id(int(link))]
		if source_delta.is_equal_approx(target_delta):
			var points: PackedVector2Array = command.before_routes[link]
			points = points.duplicate()
			for index: int in range(points.size()): points[index] += source_delta
			command.after_routes[link] = points
	return runtime.commands.execute(command, runtime)

# Return the correction and two short world-space guide segments. The query
# is local and skipped at extreme zoom or for very large selections.
static func snap(runtime: BoardRuntime, moving: Rect2, excluded: Dictionary, zoom: float) -> Dictionary:
	var result: Dictionary = {"delta": Vector2.ZERO, "lines": PackedVector2Array()}
	if zoom < 0.12 or moving.size.x * zoom > 2400.0 or moving.size.y * zoom > 2400.0: return result
	var tolerance: float = SNAP_PIXELS / zoom
	var candidates: PackedInt64Array = runtime.spatial_index.query_rect(moving.grow(SEARCH_PIXELS / zoom))
	if candidates.size() > MAX_CANDIDATES: return result
	candidates.sort()
	var correction: Vector2 = Vector2.ZERO
	var lines: PackedVector2Array = PackedVector2Array()
	var matches: Array[Rect2] = [Rect2(), Rect2()]
	var found: Array[bool] = [false, false]
	var best: Vector2 = Vector2.ONE * (tolerance + 0.00001)
	for id: int in candidates:
		if excluded.has(id) or not runtime.model.contains(id) or runtime.model.get_entity_type(id) == BoardEntityTypes.CONNECTOR or not runtime.model.transforms.is_visible(id): continue
		var other: Rect2 = runtime.spatial_index.get_bounds(id)
		for axis: int in range(2):
			for source_edge: int in range(3):
				for target_edge: int in range(3):
					var difference: float = other.position[axis] + other.size[axis] * float(target_edge) * 0.5 - moving.position[axis] - moving.size[axis] * float(source_edge) * 0.5
					if absf(difference) < best[axis]:
						best[axis] = absf(difference)
						correction[axis] = difference
						matches[axis] = other
						found[axis] = true
						# Save the actual matched coordinate, not the closest box edge.
						result["coordinate_%d" % axis] = other.position[axis] + other.size[axis] * float(target_edge) * 0.5
	var shifted: Rect2 = Rect2(moving.position + correction, moving.size)
	for axis: int in range(2):
		if not found[axis]: continue
		var coordinate: float = result["coordinate_%d" % axis]
		var span: Rect2 = shifted.merge(matches[axis])
		if axis == 0:
			lines.append(Vector2(coordinate, span.position.y))
			lines.append(Vector2(coordinate, span.end.y))
		else:
			lines.append(Vector2(span.position.x, coordinate))
			lines.append(Vector2(span.end.x, coordinate))
	result["delta"] = correction
	result["lines"] = lines
	return result
