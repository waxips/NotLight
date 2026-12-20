# SPDX-License-Identifier: GPL-3.0-or-later
class_name SeshatRuntimeConfig
extends RefCounted

const SETTINGS_PATH: String = "user://notlight/settings/handwritten_seshat.json"
const BACKUP_PATH: String = SETTINGS_PATH + ".bak"

var runtime_root: String = ""


func load_from_disk() -> void:
	runtime_root = _read_runtime_root(SETTINGS_PATH)
	if runtime_root.is_empty():
		runtime_root = _read_runtime_root(BACKUP_PATH)
	if not runtime_root.is_empty() and not is_valid_runtime():
		# A moved/deleted external runtime is not silently treated as available.
		# Keep the path so the setup UI can show it, but availability remains false.
		return


func save_to_disk() -> bool:
	var dir_path: String = SETTINGS_PATH.get_base_dir()
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path)) != OK:
		return false
	var temp_path: String = SETTINGS_PATH + ".tmp"
	var file: FileAccess = FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return false
	var write_ok: bool = file.store_string(JSON.stringify({"runtime_root": runtime_root}, "  ", false, true))
	file.flush()
	var write_error: Error = file.get_error()
	file.close()
	if not write_ok or write_error != OK:
		_remove_if_exists(temp_path)
		return false

	var absolute_temp: String = ProjectSettings.globalize_path(temp_path)
	var absolute_final: String = ProjectSettings.globalize_path(SETTINGS_PATH)
	var absolute_backup: String = ProjectSettings.globalize_path(BACKUP_PATH)
	_remove_if_exists(BACKUP_PATH)
	var had_final: bool = FileAccess.file_exists(SETTINGS_PATH)
	if had_final and DirAccess.rename_absolute(absolute_final, absolute_backup) != OK:
		_remove_if_exists(temp_path)
		return false
	if DirAccess.rename_absolute(absolute_temp, absolute_final) != OK:
		if had_final and FileAccess.file_exists(BACKUP_PATH):
			DirAccess.rename_absolute(absolute_backup, absolute_final)
		_remove_if_exists(temp_path)
		return false
	return true


func executable_path() -> String:
	return executable_path_for_root(runtime_root)


func config_path() -> String:
	return config_path_for_root(runtime_root)


func is_valid_runtime() -> bool:
	return validation_error_key(runtime_root).is_empty()


func validation_error_key(path: String) -> StringName:
	var clean_path: String = normalize_root(path)
	if clean_path.is_empty():
		return &"handwriting.error.invalid_seshat_runtime"
	# Seshat's upstream CONFIG parser reads path values with fscanf("%s").
	# The Windows bridge uses relative tokens in the runtime working directory.
	# Without that bridge the legacy absolute rewrite still requires no spaces.
	if _contains_whitespace(clean_path) and windows_bridge_path().is_empty():
		return &"handwriting.error.seshat_path_spaces"
	if executable_path_for_root(clean_path).is_empty() or config_path_for_root(clean_path).is_empty():
		return &"handwriting.error.invalid_seshat_runtime"
	if not _referenced_resources_exist(clean_path):
		return &"handwriting.error.incomplete_seshat_runtime"
	return &""


static func windows_bridge_path() -> String:
	if not OS.has_feature("windows"):
		return ""
	var relative: String = "tools/seshat/run_windows.ps1"
	var exported: String = OS.get_executable_path().get_base_dir().path_join(relative)
	if FileAccess.file_exists(exported):
		return exported
	var source: String = ProjectSettings.globalize_path("res://" + relative)
	return source if FileAccess.file_exists(source) else ""


func executable_path_for_root(path: String) -> String:
	var clean_path: String = normalize_root(path)
	if clean_path.is_empty():
		return ""
	var windows_path: String = clean_path.path_join("seshat.exe")
	if FileAccess.file_exists(windows_path):
		return windows_path
	var portable_path: String = clean_path.path_join("seshat")
	return portable_path if FileAccess.file_exists(portable_path) else ""


func config_path_for_root(path: String) -> String:
	var clean_path: String = normalize_root(path)
	if clean_path.is_empty():
		return ""
	var result: String = clean_path.path_join("Config/CONFIG")
	return result if FileAccess.file_exists(result) else ""


static func normalize_root(path: String) -> String:
	return path.strip_edges().trim_suffix("/").trim_suffix("\\")


static func _contains_whitespace(path: String) -> bool:
	return path.contains(" ") or path.contains("\t") or path.contains("\n") or path.contains("\r")


func _referenced_resources_exist(root: String) -> bool:
	var config_file: FileAccess = FileAccess.open(root.path_join("Config/CONFIG"), FileAccess.READ)
	if config_file == null:
		return false
	var checked_count: int = 0
	while not config_file.eof_reached():
		var line: String = config_file.get_line().strip_edges()
		if line.is_empty() or line.begins_with("#"):
			continue
		var marker: int = line.find("Config/")
		if marker < 0:
			continue
		var path_end: int = marker
		while path_end < line.length() and line.substr(path_end, 1) not in [" ", "\t", "\r", "\n"]:
			path_end += 1
		var relative_path: String = line.substr(marker, path_end - marker)
		if relative_path.is_empty() or not FileAccess.file_exists(root.path_join(relative_path)):
			config_file.close()
			return false
		checked_count += 1
	config_file.close()
	return checked_count > 0


func _read_runtime_root(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is not Dictionary:
		return ""
	return normalize_root(str((parsed as Dictionary).get("runtime_root", "")))


func _remove_if_exists(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
