# SPDX-License-Identifier: GPL-3.0-or-later
class_name BoardGroupStore
extends RefCounted

# Flat logical groups: entity transforms and payloads stay in their DOD stores.
var _by_entity: Dictionary = {}
var _members: Dictionary = {}

func clear() -> void:
	_by_entity.clear()
	_members.clear()

func raw_group(entity_id: int) -> int:
	return int(_by_entity.get(entity_id, 0))

func group_of(entity_id: int) -> int:
	var group_id: int = raw_group(entity_id)
	return group_id if members(group_id).size() > 1 else 0

func members(group_id: int) -> PackedInt64Array:
	return _members.get(group_id, PackedInt64Array())

func set_member(entity_id: int, group_id: int) -> void:
	var previous: int = raw_group(entity_id)
	if previous == group_id:
		return
	if previous > 0:
		var old: PackedInt64Array = members(previous)
		var index: int = old.find(entity_id)
		if index >= 0:
			old.remove_at(index)
		if old.is_empty():
			_members.erase(previous)
		else:
			_members[previous] = old
	_by_entity.erase(entity_id)
	if group_id > 0:
		var next: PackedInt64Array = members(group_id)
		next.append(entity_id)
		_members[group_id] = next
		_by_entity[entity_id] = group_id

func expand(ids: PackedInt64Array) -> PackedInt64Array:
	var seen: Dictionary = {}
	var result: PackedInt64Array = PackedInt64Array()
	for entity_id: int in ids:
		var group_id: int = group_of(entity_id)
		var items: PackedInt64Array = members(group_id) if group_id > 0 else PackedInt64Array([entity_id])
		for item: int in items:
			if not seen.has(item):
				seen[item] = true
				result.append(item)
	return result

func selected_group(ids: PackedInt64Array) -> int:
	if ids.size() < 2:
		return 0
	var group_id: int = group_of(ids[0])
	if group_id <= 0 or members(group_id).size() != ids.size():
		return 0
	for entity_id: int in ids:
		if raw_group(entity_id) != group_id:
			return 0
	return group_id

func serialize() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for key: Variant in _members:
		var ids: PackedInt64Array = members(int(key))
		if ids.size() < 2:
			continue
		var strings: Array[String] = []
		for entity_id: int in ids:
			strings.append(str(entity_id))
		result.append({"id": str(key), "members": strings})
	return result

func deserialize(records: Variant, model: BoardModel) -> void:
	clear()
	if records is not Array:
		return
	for raw: Variant in records:
		if raw is not Dictionary:
			continue
		var record: Dictionary = raw as Dictionary
		var group_id: int = int(str(record.get("id", "0")))
		var ids: Variant = record.get("members", [])
		if group_id <= 0 or model.contains(group_id) or _members.has(group_id) or ids is not Array:
			continue
		var valid: PackedInt64Array = PackedInt64Array()
		for item: Variant in ids:
			var entity_id: int = int(str(item))
			if model.contains(entity_id) and model.get_entity_type(entity_id) != BoardEntityTypes.CONNECTOR and raw_group(entity_id) == 0 and not valid.has(entity_id):
				valid.append(entity_id)
		if valid.size() < 2:
			continue
		model.allocator.reserve(group_id)
		for entity_id: int in valid:
			set_member(entity_id, group_id)


static func capture_routes(runtime: BoardRuntime, ids: PackedInt64Array) -> Dictionary:
	var selected: Dictionary = {}
	var result: Dictionary = {}
	for id: int in ids:
		selected[id] = true
	for id: int in ids:
		for link: int in runtime.model.connectors.get_attached_connector_ids(id):
			if result.has(link) or not selected.has(runtime.model.connectors.get_source_entity_id(link)) or not selected.has(runtime.model.connectors.get_target_entity_id(link)):
				continue
			var points: PackedVector2Array = runtime.model.connectors.get_router_points(link)
			if not points.is_empty():
				result[link] = points
	return result

static func translated_routes(routes: Dictionary, delta: Vector2) -> Dictionary:
	var result: Dictionary = {}
	for link: Variant in routes:
		var points: PackedVector2Array = routes[link]
		points = points.duplicate()
		for index: int in range(points.size()):
			points[index] += delta
		result[link] = points
	return result

static func apply_routes(runtime: BoardRuntime, routes: Dictionary) -> void:
	for link: Variant in routes:
		var points: PackedVector2Array = routes[link]
		runtime.model.connectors.set_router_points(int(link), points)
