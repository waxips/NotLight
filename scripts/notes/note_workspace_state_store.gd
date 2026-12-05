# SPDX-License-Identifier: GPL-3.0-or-later
class_name NoteWorkspaceStateStore
extends RefCounted

# Durable presentation state for a full-screen Notes workspace. Hub and Board
# overlays use separate keys so independent live sessions cannot overwrite each
# other during shutdown. Only the set/order of open tabs and the active tab survive
# application restarts. Per-tab navigation
# history and caret/scroll memory remain intentionally transient.

const STATE_ROOT: String = "user://notlight"
const SCHEMA_VERSION: int = 1

var _workspace_key: String = "main"


func configure(workspace_key: String) -> void:
	var clean_key: String = workspace_key.strip_edges().to_lower()
	# Keep the file namespace deliberately tiny and deterministic. Callers only
	# distinguish the two full-screen Notes surfaces; unknown keys fall back to a
	# neutral main workspace rather than becoming arbitrary filesystem names.
	if clean_key == "hub" or clean_key == "board":
		_workspace_key = clean_key
	else:
		_workspace_key = "main"


func load_state() -> Dictionary:
	var state_path: String = _state_path()
	var payload: Dictionary = _read_payload(state_path)
	if payload.is_empty():
		payload = _read_payload(state_path + ".bak")
	if payload.is_empty() or int(payload.get("schema_version", 0)) != SCHEMA_VERSION:
		return {"tabs": PackedStringArray(), "active_index": 0}
	var tabs: PackedStringArray = PackedStringArray()
	var raw_tabs: Variant = payload.get("tabs", [])
	if raw_tabs is Array:
		var seen: Dictionary = {}
		for raw_id: Variant in raw_tabs as Array:
			var note_id: String = str(raw_id).strip_edges()
			if note_id.is_empty() or seen.has(note_id):
				continue
			seen[note_id] = true
			tabs.append(note_id)
			if tabs.size() >= NoteWorkspaceContract.MAX_TABS:
				break
	var active_index: int = clampi(int(payload.get("active_index", 0)), 0, maxi(0, tabs.size() - 1))
	return {"tabs": tabs, "active_index": active_index}


func save_state(tab_ids: PackedStringArray, active_index: int) -> bool:
	if not _ensure_parent_directory():
		return false
	var tabs: Array[String] = []
	var seen: Dictionary = {}
	for raw_id: String in tab_ids:
		var note_id: String = raw_id.strip_edges()
		if note_id.is_empty() or seen.has(note_id):
			continue
		seen[note_id] = true
		tabs.append(note_id)
		if tabs.size() >= NoteWorkspaceContract.MAX_TABS:
			break
	var payload: Dictionary = {
		"schema_version": SCHEMA_VERSION,
		"tabs": tabs,
		"active_index": clampi(active_index, 0, maxi(0, tabs.size() - 1)),
	}
	return _atomic_write(payload)


func _read_payload(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	return parsed as Dictionary if parsed is Dictionary else {}


func _atomic_write(payload: Dictionary) -> bool:
	var state_path: String = _state_path()
	var temporary_path: String = state_path + ".tmp"
	var backup_path: String = state_path + ".bak"
	var file: FileAccess = FileAccess.open(temporary_path, FileAccess.WRITE)
	if file == null:
		return false
	var write_ok: bool = file.store_string(JSON.stringify(payload, "  ", false, true))
	file.flush()
	file.close()
	if not write_ok:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary_path))
		return false
	var absolute_state: String = ProjectSettings.globalize_path(state_path)
	var absolute_temporary: String = ProjectSettings.globalize_path(temporary_path)
	var absolute_backup: String = ProjectSettings.globalize_path(backup_path)
	if FileAccess.file_exists(backup_path):
		DirAccess.remove_absolute(absolute_backup)
	var had_state: bool = FileAccess.file_exists(state_path)
	if had_state and DirAccess.rename_absolute(absolute_state, absolute_backup) != OK:
		DirAccess.remove_absolute(absolute_temporary)
		return false
	if DirAccess.rename_absolute(absolute_temporary, absolute_state) != OK:
		if had_state and FileAccess.file_exists(backup_path):
			DirAccess.rename_absolute(absolute_backup, absolute_state)
		return false
	return true


func _ensure_parent_directory() -> bool:
	var directory: String = ProjectSettings.globalize_path(STATE_ROOT)
	if DirAccess.dir_exists_absolute(directory):
		return true
	return DirAccess.make_dir_recursive_absolute(directory) == OK


func _state_path() -> String:
	return "%s/notes_workspace_%s.json" % [STATE_ROOT, _workspace_key]
