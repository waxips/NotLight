# SPDX-License-Identifier: GPL-3.0-or-later
class_name NoteWorkspaceTabSession
extends RefCounted

# Presentation-agnostic tab state shared by the full Notes workspace and the
# retained Board workspace. Note identity remains owned by NoteRepository; each
# tab owns only transient navigation history around a current Note identity.

const OPEN_UNCHANGED: int = 0
const OPEN_CHANGED: int = 1
const OPEN_LIMIT_REACHED: int = 2

var _entries: Array[NoteWorkspaceTabHistory] = []
var _active_index: int = 0


func configure(tab_ids: PackedStringArray, active_index: int = 0) -> void:
	_entries.clear()
	var seen: Dictionary = {}
	for raw_id: String in tab_ids:
		var clean_id: String = raw_id.strip_edges()
		if clean_id.is_empty() or seen.has(clean_id):
			continue
		seen[clean_id] = true
		var entry: NoteWorkspaceTabHistory = NoteWorkspaceTabHistory.new()
		entry.configure(clean_id)
		_entries.append(entry)
		if _entries.size() >= NoteWorkspaceContract.MAX_TABS:
			break
	_active_index = clampi(active_index, 0, maxi(0, _entries.size() - 1))


func clear() -> void:
	_entries.clear()
	_active_index = 0


func tabs() -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for entry: NoteWorkspaceTabHistory in _entries:
		result.append(entry.current_note_id())
	return result


func active_index() -> int:
	return _active_index


func active_note_id() -> String:
	var entry: NoteWorkspaceTabHistory = _active_entry()
	return entry.current_note_id() if entry != null else ""


func can_go_back() -> bool:
	var entry: NoteWorkspaceTabHistory = _active_entry()
	return entry != null and entry.can_go_back()


func can_go_forward() -> bool:
	var entry: NoteWorkspaceTabHistory = _active_entry()
	return entry != null and entry.can_go_forward()


func go_back() -> bool:
	var entry: NoteWorkspaceTabHistory = _active_entry()
	return entry != null and entry.go_back()


func go_forward() -> bool:
	var entry: NoteWorkspaceTabHistory = _active_entry()
	return entry != null and entry.go_forward()


func open(note_id: String, new_tab: bool) -> int:
	var clean_id: String = note_id.strip_edges()
	if clean_id.is_empty():
		return OPEN_UNCHANGED
	if new_tab:
		var existing: int = _find_current_note(clean_id)
		if existing >= 0:
			if existing == _active_index:
				return OPEN_UNCHANGED
			_active_index = existing
			return OPEN_CHANGED
		if _entries.size() >= NoteWorkspaceContract.MAX_TABS:
			return OPEN_LIMIT_REACHED
		var new_entry: NoteWorkspaceTabHistory = NoteWorkspaceTabHistory.new()
		new_entry.configure(clean_id)
		_entries.append(new_entry)
		_active_index = _entries.size() - 1
		return OPEN_CHANGED
	if _entries.is_empty():
		var initial: NoteWorkspaceTabHistory = NoteWorkspaceTabHistory.new()
		initial.configure(clean_id)
		_entries.append(initial)
		_active_index = 0
		return OPEN_CHANGED
	var active: NoteWorkspaceTabHistory = _active_entry()
	if active == null or active.current_note_id() == clean_id:
		return OPEN_UNCHANGED
	# Replacing the current tab is navigation inside that tab, so it creates a
	# transient back entry. If the target is already visible in another tab, keep
	# the long-standing no-duplicate-open contract by removing that other tab first.
	var duplicate_index: int = _find_current_note(clean_id)
	if duplicate_index >= 0 and duplicate_index != _active_index:
		_entries.remove_at(duplicate_index)
		if duplicate_index < _active_index:
			_active_index -= 1
		active = _active_entry()
	if active == null or not active.navigate(clean_id):
		return OPEN_UNCHANGED
	return OPEN_CHANGED


func activate(index: int) -> bool:
	if index < 0 or index >= _entries.size() or index == _active_index:
		return false
	_active_index = index
	return true


func activate_relative(delta: int) -> bool:
	if _entries.size() <= 1 or delta == 0:
		return false
	var count: int = _entries.size()
	var next_index: int = wrapi(_active_index + delta, 0, count)
	return activate(next_index)


func close(index: int) -> bool:
	if _entries.size() <= 1 or index < 0 or index >= _entries.size():
		return false
	_entries.remove_at(index)
	if index < _active_index:
		_active_index -= 1
	elif index == _active_index:
		_active_index = mini(_active_index, _entries.size() - 1)
	return true


func retain(valid_note_ids: PackedStringArray) -> bool:
	var valid: Dictionary = {}
	for note_id: String in valid_note_ids:
		valid[note_id] = true
	var previous_active: NoteWorkspaceTabHistory = _active_entry()
	var previous_active_id: String = previous_active.current_note_id() if previous_active != null else ""
	var changed: bool = false
	var next_entries: Array[NoteWorkspaceTabHistory] = []
	for entry: NoteWorkspaceTabHistory in _entries:
		if not valid.has(entry.current_note_id()):
			changed = true
			continue
		if entry.retain(valid):
			changed = true
		next_entries.append(entry)
	_entries = next_entries
	if _entries.is_empty():
		_active_index = 0
		return changed
	var retained_index: int = _find_current_note(previous_active_id)
	_active_index = retained_index if retained_index >= 0 else mini(_active_index, _entries.size() - 1)
	return changed


func _active_entry() -> NoteWorkspaceTabHistory:
	if _entries.is_empty() or _active_index < 0 or _active_index >= _entries.size():
		return null
	return _entries[_active_index]


func _find_current_note(note_id: String) -> int:
	for index: int in range(_entries.size()):
		if _entries[index].current_note_id() == note_id:
			return index
	return -1
