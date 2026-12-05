# SPDX-License-Identifier: GPL-3.0-or-later
class_name FormulaRecognitionCache
extends RefCounted

const CACHE_ROOT: String = "user://notlight/cache/formula_recognition/results"
const MAX_RESULT_BYTES: int = 64 * 1024


func setup() -> bool:
	return DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CACHE_ROOT)) == OK


func lookup(cache_key: String, request_id: String, provider_signature: Dictionary) -> FormulaRecognitionResult:
	if cache_key.length() != 64:
		return null
	var path: String = _path_for_key(cache_key)
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var length: int = int(file.get_length())
	if length <= 0 or length > MAX_RESULT_BYTES:
		file.close()
		return null
	var text: String = file.get_buffer(length).get_string_from_utf8()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is not Dictionary:
		return null
	return FormulaRecognitionResult.from_cache_record(parsed as Dictionary, request_id, provider_signature)


func store(cache_key: String, result: FormulaRecognitionResult) -> bool:
	if cache_key.length() != 64 or result == null or not result.is_valid():
		return false
	var path: String = _path_for_key(cache_key)
	if FileAccess.file_exists(path):
		return true
	var directory: String = path.get_base_dir()
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		return false
	var temp_path: String = path + ".part"
	var file: FileAccess = FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return false
	var encoded: String = JSON.stringify(result.to_cache_record(), "  ") + "\n"
	var ok: bool = file.store_string(encoded)
	file.flush()
	file.close()
	if not ok:
		DirAccess.remove_absolute(temp_path)
		return false
	var rename_error: Error = DirAccess.rename_absolute(temp_path, path)
	if rename_error != OK:
		DirAccess.remove_absolute(temp_path)
		return FileAccess.file_exists(path)
	return true


func _path_for_key(cache_key: String) -> String:
	return ProjectSettings.globalize_path(CACHE_ROOT.path_join(cache_key.left(2)).path_join(cache_key + ".json"))
