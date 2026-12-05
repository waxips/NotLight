# SPDX-License-Identifier: GPL-3.0-or-later
class_name SeshatRuntimeLocator
extends RefCounted

const PROJECT_RUNTIME_RELATIVE: String = "tools/runtimes/seshat"


func resolve(config: SeshatRuntimeConfig) -> String:
	if config == null:
		return ""
	for candidate: String in candidates(config.runtime_root):
		if config.validation_error_key(candidate).is_empty():
			return candidate
	return ""


func candidates(saved_root: String = "") -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	var seen: Dictionary = {}
	_append_candidate(result, seen, saved_root)
	var executable_dir: String = OS.get_executable_path().get_base_dir()
	_append_candidate(result, seen, executable_dir.path_join("tools/runtimes/seshat"))
	_append_candidate(result, seen, executable_dir.path_join("runtimes/seshat"))
	_append_candidate(result, seen, executable_dir.path_join("seshat"))
	_append_candidate(result, seen, ProjectSettings.globalize_path("res://").path_join(PROJECT_RUNTIME_RELATIVE))
	return result


func _append_candidate(result: PackedStringArray, seen: Dictionary, path: String) -> void:
	var clean_path: String = SeshatRuntimeConfig.normalize_root(path)
	if clean_path.is_empty():
		return
	var key: String = clean_path.replace("\\", "/").to_lower()
	if seen.has(key):
		return
	seen[key] = true
	result.append(clean_path)
