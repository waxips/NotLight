# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightSpatialContentPlan
extends RefCounted

# A spatial proposal uses the same native snapshots as clipboard and undo.
# No model mutation or global clipboard side effects occur before confirmation.
const MAX_ENTITIES: int = 512
var source_ids: PackedInt64Array = PackedInt64Array()
var snapshots: Array[BoardEntitySnapshot] = []
var external_links: PackedInt64Array = PackedInt64Array()
var locked: bool = false
var source_bounds: Rect2
var bounds: Rect2
var state: Dictionary = {}
var error_key: String = ""
var child: BoardRuntime

static func prepare(runtime: BoardRuntime, ids: PackedInt64Array) -> NotLightSpatialContentPlan:
	var plan: NotLightSpatialContentPlan = NotLightSpatialContentPlan.new()
	if runtime == null or runtime.is_embedded or ids.is_empty() or ids.size() > MAX_ENTITIES:
		plan.error_key = "transform.spatial_invalid"
		return plan
	var selected: Dictionary = {}
	for id: int in ids:
		if not runtime.model.contains(id):
			plan.error_key = "rich.conflict"
			return plan
		if runtime.model.get_entity_type(id) == BoardEntityTypes.CONNECTOR:
			continue
		selected[id] = true
		if not plan.source_ids.has(id):
			plan.source_ids.append(id)
	if plan.source_ids.size() < 2:
		plan.error_key = "transform.spatial_invalid"
		return plan
	# Refuse partial groups: never change membership of objects not in the proposal.
	for id: int in plan.source_ids:
		for member: int in runtime.groups.members(runtime.groups.raw_group(id)):
			if not selected.has(member):
				plan.error_key = "transform.spatial_partial"
				return plan
		var snap: BoardEntitySnapshot = BoardEntitySnapshot.capture(runtime, id)
		if not snap.is_valid() or snap.data_payload.is_empty() or not NotLightBoardSpaceContent.allows_entity(snap.type_id, snap.data_payload.get("record", {}) as Dictionary):
			plan.error_key = "transform.spatial_unsupported"
			return plan
		plan.locked = plan.locked or (snap.flags & BoardTransformStore.FLAG_LOCKED) != 0
		plan.snapshots.append(snap)
		var enclosing: Rect2 = BoardTransformGeometry.enclosing_aabb(snap.bounds, snap.rotation)
		plan.source_bounds = enclosing if not plan.source_bounds.has_area() else plan.source_bounds.merge(enclosing)
	var links: Dictionary = {}
	for id: int in plan.source_ids:
		for link: int in runtime.model.connectors.get_attached_connector_ids(id):
			if links.has(link):
				continue
			links[link] = true
			if selected.has(runtime.model.connectors.get_source_entity_id(link)) and selected.has(runtime.model.connectors.get_target_entity_id(link)):
				var snap: BoardEntitySnapshot = BoardEntitySnapshot.capture(runtime, link)
				plan.snapshots.append(snap)
				plan.locked = plan.locked or (snap.flags & BoardTransformStore.FLAG_LOCKED) != 0
				if snap.bounds.has_area():
					plan.source_bounds = plan.source_bounds.merge(snap.bounds)
			else:
				plan.external_links.append(link)
	if plan.snapshots.size() > MAX_ENTITIES or not plan.source_bounds.has_area() or not plan.source_bounds.position.is_finite() or not plan.source_bounds.size.is_finite():
		plan.error_key = "transform.spatial_invalid"
		return plan
	# Restore into an independent DOD namespace, preserving coordinates, flags,
	# z-order, IDs, internal connectors and group memberships exactly.
	plan.child = BoardRuntime.new()
	plan.child.is_embedded = true
	plan.child.render_policy = runtime.render_policy
	plan.child.begin_change_batch()
	for snap: BoardEntitySnapshot in plan.snapshots:
		if not snap.restore(plan.child):
			plan.child.end_change_batch()
			plan.error_key = "transform.failed"
			plan.child = null
			return plan
		if snap.group_id > 0:
			plan.child.model.allocator.reserve(snap.group_id)
	plan.child.refresh_all_connector_bounds()
	plan.child.end_change_batch()
	var center: Vector2 = plan.source_bounds.get_center()
	var fit_zoom: float = clampf(minf(560.0 / maxf(1.0, plan.source_bounds.size.x), 330.0 / maxf(1.0, plan.source_bounds.size.y)) * 0.9, 0.08, 2.0)
	var view: Dictionary = {"camera_position": {"x": center.x, "y": center.y}, "zoom": fit_zoom}
	plan.state = NotLightBoardSpaceContent.write_state(plan.child, view, NotLightBoardSpaceContent.make_embedded(), null)
	if plan.state.is_empty():
		plan.error_key = "spaces.limit"
		plan.child = null
	return plan

func can_replace() -> bool:
	return external_links.is_empty() and not locked

func is_current(runtime: BoardRuntime) -> bool:
	if runtime == null or runtime.is_embedded or state.is_empty():
		return false
	var expected_links: Dictionary = {}
	for id: int in external_links:
		expected_links[id] = true
	for old: BoardEntitySnapshot in snapshots:
		var now: BoardEntitySnapshot = BoardEntitySnapshot.capture(runtime, old.entity_id)
		if not now.is_valid() or now.type_id != old.type_id or now.group_id != old.group_id or now.flags != old.flags or now.rotation != old.rotation or now.z_order != old.z_order or now.data_payload != old.data_payload or not now.bounds.is_equal_approx(old.bounds):
			return false
		if old.type_id == BoardEntityTypes.CONNECTOR:
			expected_links[old.entity_id] = true
		else:
			for member: int in runtime.groups.members(old.group_id):
				if not source_ids.has(member):
					return false
	for id: int in source_ids:
		for link: int in runtime.model.connectors.get_attached_connector_ids(id):
			if not expected_links.has(link):
				return false
	for id: int in external_links:
		if not runtime.model.connectors.contains(id):
			return false
	return true

func place(runtime: BoardRuntime, replace: bool) -> bool:
	if not is_current(runtime) or (replace and not can_replace()):
		return false
	var extent: Vector2 = Vector2(640.0, 420.0)
	var first: Vector2 = source_bounds.get_center() - extent * 0.5 if replace else Vector2(source_bounds.end.x + 70.0, source_bounds.position.y)
	var stride: Vector2 = extent + Vector2(90.0, 90.0)
	var offsets: Array[Vector2] = [Vector2.ZERO]
	for ring: int in range(1, 5):
		for direction: Vector2 in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP, Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			offsets.append(direction * stride * float(ring))
	for offset: Vector2 in offsets:
		var candidate: Rect2 = Rect2(first + offset, extent)
		if is_space_free(runtime, candidate, replace):
			bounds = candidate
			return true
	return false

func is_space_free(runtime: BoardRuntime, candidate: Rect2, replace: bool) -> bool:
	var ignored: Dictionary = {}
	if replace:
		for snap: BoardEntitySnapshot in snapshots:
			ignored[snap.entity_id] = true
	for id: int in runtime.spatial_index.query_rect(candidate.grow(12.0)):
		if not ignored.has(id):
			return false
	return true

func state_with_preview(image: Image) -> Dictionary:
	if child == null or state.is_empty() or image == null or image.is_empty():
		return state
	var updated: Dictionary = NotLightBoardSpaceContent.write_state(child, (state.get("document", {}) as Dictionary).get("view", {}) as Dictionary, state, image)
	return state if updated.is_empty() else updated
