# SPDX-License-Identifier: GPL-3.0-or-later
class_name ResourceGraphLayoutStore
extends RefCounted

# Spatial presentation state is kept separate from semantic Resource relations so
# moving one node never rewrites a potentially large relation document.
const SCHEMA_ID: String = "notlight.resource_graph_layout"
const SCHEMA_VERSION: int = 1
const FILE_NAME: String = "resource_graph_layout.json"

var _path: String = ""
var _positions: Dictionary = {}
var _last_error: String = ""


func setup(library_root: String) -> bool:
	_path = library_root.path_join(FILE_NAME)
	_last_error = ""
	_positions.clear()
	if not _ensure_directory(_path.get_base_dir()):
		return false
	if not FileAccess.file_exists(_path):
		return _save()
	var source: Dictionary = _read_json(_path)
	if source.is_empty():
		var backup: Dictionary = _read_json("%s.bak" % _path)
		if backup.is_empty():
			_fail(NotLightL10n.text("resource_graph.error.layout_load"))
			return false
		source = backup
	if str(source.get("schema", "")) != SCHEMA_ID or int(source.get("schema_version", 0)) != SCHEMA_VERSION:
		_fail(NotLightL10n.text("resource_graph.error.layout_schema"))
		return false
	var raw_positions: Variant = source.get("positions", {})
	if raw_positions is not Dictionary:
		_fail(NotLightL10n.text("resource_graph.error.layout_load"))
		return false
	for raw_id: Variant in (raw_positions as Dictionary).keys():
		if _positions.size() >= DenseGraphLimits.MAX_NODES:
			break
		var resource_id: String = str(raw_id).strip_edges()
		var raw_position: Variant = (raw_positions as Dictionary).get(raw_id)
		if resource_id.is_empty() or raw_position is not Array:
			continue
		var coordinates: Array = raw_position as Array
		if coordinates.size() < 2:
			continue
		var position: Vector2 = Vector2(float(coordinates[0]), float(coordinates[1]))
		if not is_finite(position.x) or not is_finite(position.y):
			continue
		_positions[resource_id] = position
	return true


func get_last_error() -> String:
	return _last_error


func position_snapshot() -> Dictionary:
	return _positions.duplicate(true)


func set_position(resource_id: String, position: Vector2) -> bool:
	var clean_id: String = resource_id.strip_edges()
	if clean_id.is_empty() or not is_finite(position.x) or not is_finite(position.y):
		return false
	var had_previous: bool = _positions.has(clean_id)
	var previous: Variant = _positions.get(clean_id, Vector2.ZERO)
	if had_previous and (previous as Vector2).is_equal_approx(position):
		return true
	_positions[clean_id] = position
	if _save():
		return true
	if had_previous:
		_positions[clean_id] = previous
	else:
		_positions.erase(clean_id)
	return false


func set_positions_batch(positions: Dictionary) -> bool:
	if positions.is_empty():
		return true
	var previous: Dictionary = _positions.duplicate(true)
	var changed: bool = false
	var accepted: int = 0
	for raw_id: Variant in positions.keys():
		if accepted >= DenseGraphLimits.MAX_NODES:
			break
		var resource_id: String = str(raw_id).strip_edges()
		var raw_position: Variant = positions.get(raw_id)
		if resource_id.is_empty() or raw_position is not Vector2:
			continue
		var position: Vector2 = raw_position as Vector2
		if not is_finite(position.x) or not is_finite(position.y):
			continue
		accepted += 1
		var current: Variant = _positions.get(resource_id, null)
		if current is Vector2 and (current as Vector2).is_equal_approx(position):
			continue
		_positions[resource_id] = position
		changed = true
	if not changed:
		return true
	if _save():
		return true
	_positions = previous
	return false


func reconcile(valid_resource_ids: Dictionary) -> bool:
	var next_positions: Dictionary = {}
	var changed: bool = false
	for raw_id: Variant in _positions.keys():
		var resource_id: String = str(raw_id)
		if valid_resource_ids.has(resource_id):
			next_positions[resource_id] = _positions[raw_id]
		else:
			changed = true
	if not changed:
		return false
	var previous: Dictionary = _positions
	_positions = next_positions
	if _save():
		return true
	_positions = previous
	return false


func _save() -> bool:
	var serialized_positions: Dictionary = {}
	for raw_id: Variant in _positions.keys():
		var position: Vector2 = _positions[raw_id] as Vector2
		serialized_positions[str(raw_id)] = [position.x, position.y]
	var payload: Dictionary = {
		"schema": SCHEMA_ID,
		"schema_version": SCHEMA_VERSION,
		"positions": serialized_positions,
	}
	var temp_path: String = "%s.tmp" % _path
	var file: FileAccess = FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		_fail(NotLightL10n.text("resource_graph.error.layout_save"))
		return false
	file.store_string(JSON.stringify(payload, "\t", false))
	file.flush()
	file.close()
	var backup_path: String = "%s.bak" % _path
	if FileAccess.file_exists(backup_path):
		DirAccess.remove_absolute(backup_path)
	if FileAccess.file_exists(_path):
		if DirAccess.rename_absolute(_path, backup_path) != OK:
			DirAccess.remove_absolute(temp_path)
			_fail(NotLightL10n.text("resource_graph.error.layout_save"))
			return false
	if DirAccess.rename_absolute(temp_path, _path) != OK:
		if FileAccess.file_exists(backup_path):
			DirAccess.rename_absolute(backup_path, _path)
		_fail(NotLightL10n.text("resource_graph.error.layout_save"))
		return false
	return true


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed as Dictionary if parsed is Dictionary else {}


func _ensure_directory(path: String) -> bool:
	if DirAccess.dir_exists_absolute(path):
		return true
	var error: Error = DirAccess.make_dir_recursive_absolute(path)
	if error == OK:
		return true
	_fail(NotLightL10n.text("resource_graph.error.layout_save"))
	return false


func _fail(message: String) -> void:
	_last_error = message
