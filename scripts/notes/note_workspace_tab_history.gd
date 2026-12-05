# SPDX-License-Identifier: GPL-3.0-or-later
class_name NoteWorkspaceTabHistory
extends RefCounted

# Transient navigation history owned by one workspace tab. History is deliberately
# not part of persistent workspace state: restarting NotLight restores open tabs,
# but starts each tab with a clean back/forward stack.

const MAX_ENTRIES: int = 64

var _current_note_id: String = ""
var _back: Array[String] = []
var _forward: Array[String] = []


func configure(note_id: String) -> void:
	_current_note_id = note_id.strip_edges()
	_back.clear()
	_forward.clear()


func current_note_id() -> String:
	return _current_note_id


func navigate(note_id: String) -> bool:
	var clean_id: String = note_id.strip_edges()
	if clean_id.is_empty() or clean_id == _current_note_id:
		return false
	if not _current_note_id.is_empty():
		_back.append(_current_note_id)
		_trim_oldest(_back)
	_current_note_id = clean_id
	_forward.clear()
	return true


func can_go_back() -> bool:
	return not _back.is_empty()


func can_go_forward() -> bool:
	return not _forward.is_empty()


func go_back() -> bool:
	if _back.is_empty():
		return false
	if not _current_note_id.is_empty():
		_forward.append(_current_note_id)
		_trim_oldest(_forward)
	_current_note_id = _back[_back.size() - 1]
	_back.remove_at(_back.size() - 1)
	return true


func go_forward() -> bool:
	if _forward.is_empty():
		return false
	if not _current_note_id.is_empty():
		_back.append(_current_note_id)
		_trim_oldest(_back)
	_current_note_id = _forward[_forward.size() - 1]
	_forward.remove_at(_forward.size() - 1)
	return true


func retain(valid_note_ids: Dictionary) -> bool:
	var next_back: Array[String] = _retained(_back, valid_note_ids)
	var next_forward: Array[String] = _retained(_forward, valid_note_ids)
	var changed: bool = next_back != _back or next_forward != _forward
	_back = next_back
	_forward = next_forward
	return changed


func _retained(source: Array[String], valid_note_ids: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for note_id: String in source:
		if valid_note_ids.has(note_id):
			result.append(note_id)
	return result


func _trim_oldest(entries: Array[String]) -> void:
	while entries.size() > MAX_ENTRIES:
		entries.remove_at(0)
