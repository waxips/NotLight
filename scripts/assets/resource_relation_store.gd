# SPDX-License-Identifier: GPL-3.0-or-later
class_name ResourceRelationStore
extends RefCounted

# Durable semantic relations for Resource Graph. They are intentionally stored by
# logical Resource/Asset ID, never by CAS hash and never by Board connector ID.
const SCHEMA_ID: String = "notlight.resource_relations"
const SCHEMA_VERSION: int = 1
const FILE_NAME: String = "resource_relations.json"
const MAX_RELATIONS: int = 200000

var _path: String = ""
var _relations: Array[Dictionary] = []
var _relation_keys: Dictionary = {}
var _last_error: String = ""


func setup(library_root: String) -> bool:
	_path = library_root.path_join(FILE_NAME)
	_last_error = ""
	if not _ensure_directory(_path.get_base_dir()):
		return false
	_relations.clear()
	_relation_keys.clear()
	if not FileAccess.file_exists(_path):
		return _save()
	var source: Dictionary = _read_json(_path)
	if source.is_empty():
		var backup: Dictionary = _read_json("%s.bak" % _path)
		if backup.is_empty():
			_fail(NotLightL10n.text("resource_graph.error.relations_load"))
			return false
		source = backup
	if str(source.get("schema", "")) != SCHEMA_ID or int(source.get("schema_version", 0)) != SCHEMA_VERSION:
		_fail(NotLightL10n.text("resource_graph.error.relations_schema"))
		return false
	var raw_relations: Variant = source.get("relations", [])
	if raw_relations is not Array:
		_fail(NotLightL10n.text("resource_graph.error.relations_load"))
		return false
	var seen: Dictionary = {}
	for raw: Variant in (raw_relations as Array):
		if _relations.size() >= MAX_RELATIONS:
			break
		if raw is not Dictionary:
			continue
		var relation: Dictionary = raw as Dictionary
		var source_id: String = str(relation.get("source", "")).strip_edges()
		var target_id: String = str(relation.get("target", "")).strip_edges()
		if source_id.is_empty() or target_id.is_empty() or source_id == target_id:
			continue
		var normalized: Dictionary = _normalized_relation(source_id, target_id)
		var key: String = _relation_key(str(normalized["source"]), str(normalized["target"]))
		if seen.has(key):
			continue
		seen[key] = true
		_relation_keys[key] = true
		_relations.append(normalized)
	return true


func get_last_error() -> String:
	return _last_error


func list_relations() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for relation: Dictionary in _relations:
		result.append(relation.duplicate(true))
	return result


func contains(source_id: String, target_id: String) -> bool:
	var clean_source: String = source_id.strip_edges()
	var clean_target: String = target_id.strip_edges()
	if clean_source.is_empty() or clean_target.is_empty() or clean_source == clean_target:
		return false
	return _relation_keys.has(_relation_key(clean_source, clean_target))


func add_relation(source_id: String, target_id: String) -> bool:
	var clean_source: String = source_id.strip_edges()
	var clean_target: String = target_id.strip_edges()
	if clean_source.is_empty() or clean_target.is_empty() or clean_source == clean_target:
		return false
	if contains(clean_source, clean_target):
		return true
	if _relations.size() >= MAX_RELATIONS:
		_fail(NotLightL10n.text("resource_graph.error.relation_limit"))
		return false
	var normalized: Dictionary = _normalized_relation(clean_source, clean_target)
	var key: String = _relation_key(str(normalized["source"]), str(normalized["target"]))
	_relations.append(normalized)
	_relation_keys[key] = true
	if _save():
		return true
	_relations.pop_back()
	_relation_keys.erase(key)
	return false


func remove_relation(source_id: String, target_id: String) -> bool:
	var clean_source: String = source_id.strip_edges()
	var clean_target: String = target_id.strip_edges()
	if clean_source.is_empty() or clean_target.is_empty() or clean_source == clean_target:
		return false
	var key: String = _relation_key(clean_source, clean_target)
	for index: int in range(_relations.size()):
		var relation: Dictionary = _relations[index]
		if _relation_key(str(relation.get("source", "")), str(relation.get("target", ""))) != key:
			continue
		var removed: Dictionary = relation
		_relations.remove_at(index)
		_relation_keys.erase(key)
		if _save():
			return true
		_relations.insert(index, removed)
		_relation_keys[key] = true
		return false
	return true


func reconcile(valid_resource_ids: Dictionary) -> bool:
	var next_relations: Array[Dictionary] = []
	var changed: bool = false
	for relation: Dictionary in _relations:
		var source_id: String = str(relation.get("source", ""))
		var target_id: String = str(relation.get("target", ""))
		if not valid_resource_ids.has(source_id) or not valid_resource_ids.has(target_id):
			changed = true
			continue
		next_relations.append(relation)
	if not changed:
		return false
	var previous: Array[Dictionary] = _relations
	var previous_keys: Dictionary = _relation_keys
	_relations = next_relations
	_rebuild_key_index()
	if _save():
		return true
	_relations = previous
	_relation_keys = previous_keys
	return false


func _rebuild_key_index() -> void:
	_relation_keys.clear()
	for relation: Dictionary in _relations:
		var source_id: String = str(relation.get("source", ""))
		var target_id: String = str(relation.get("target", ""))
		_relation_keys[_relation_key(source_id, target_id)] = true


func _normalized_relation(source_id: String, target_id: String) -> Dictionary:
	if source_id < target_id:
		return {"source": source_id, "target": target_id}
	return {"source": target_id, "target": source_id}


func _relation_key(source_id: String, target_id: String) -> String:
	if source_id < target_id:
		return "%s\u001f%s" % [source_id, target_id]
	return "%s\u001f%s" % [target_id, source_id]


func _save() -> bool:
	var payload: Dictionary = {
		"schema": SCHEMA_ID,
		"schema_version": SCHEMA_VERSION,
		"relations": _relations,
	}
	return _atomic_write_json(_path, payload)


func _atomic_write_json(path: String, payload: Dictionary) -> bool:
	var temp_path: String = "%s.tmp" % path
	var file: FileAccess = FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		_fail(NotLightL10n.text("resource_graph.error.relations_save"))
		return false
	file.store_string(JSON.stringify(payload, "\t", false))
	file.flush()
	file.close()
	var backup_path: String = "%s.bak" % path
	if FileAccess.file_exists(backup_path):
		DirAccess.remove_absolute(backup_path)
	if FileAccess.file_exists(path):
		if DirAccess.rename_absolute(path, backup_path) != OK:
			DirAccess.remove_absolute(temp_path)
			_fail(NotLightL10n.text("resource_graph.error.relations_save"))
			return false
	if DirAccess.rename_absolute(temp_path, path) != OK:
		if FileAccess.file_exists(backup_path):
			DirAccess.rename_absolute(backup_path, path)
		_fail(NotLightL10n.text("resource_graph.error.relations_save"))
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
	_fail(NotLightL10n.text("resource_graph.error.relations_save"))
	return false


func _fail(message: String) -> void:
	_last_error = message
