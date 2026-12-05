# SPDX-License-Identifier: GPL-3.0-or-later
class_name ResourcePreviewSequence
extends RefCounted

# A presentation-agnostic ordered cursor over Resource IDs. Library views, a
# future Feed, Recent Resources and other projections can provide their current
# ordering without AssetPreviewOverlay learning how those projections query data.
var _resource_ids: PackedStringArray = PackedStringArray()
var _current_index: int = -1
var _wrap: bool = false


func configure(resource_ids: PackedStringArray, current_resource_id: String, wrap: bool = false) -> void:
	_resource_ids = PackedStringArray()
	var seen: Dictionary = {}
	for raw_id: String in resource_ids:
		var clean_id: String = raw_id.strip_edges()
		if clean_id.is_empty() or seen.has(clean_id):
			continue
		seen[clean_id] = true
		_resource_ids.append(clean_id)
	_wrap = wrap
	_current_index = _resource_ids.find(current_resource_id.strip_edges())
	if _current_index < 0 and not _resource_ids.is_empty():
		_current_index = 0


func clear() -> void:
	_resource_ids = PackedStringArray()
	_current_index = -1
	_wrap = false


func is_active() -> bool:
	return _current_index >= 0 and _current_index < _resource_ids.size()


func current_id() -> String:
	return _resource_ids[_current_index] if is_active() else ""


func can_previous() -> bool:
	if not is_active() or _resource_ids.size() <= 1:
		return false
	return _wrap or _current_index > 0


func can_next() -> bool:
	if not is_active() or _resource_ids.size() <= 1:
		return false
	return _wrap or _current_index < _resource_ids.size() - 1


func previous_id() -> String:
	return _peek(-1)


func next_id() -> String:
	return _peek(1)


func move(delta: int) -> String:
	if delta == 0 or not is_active():
		return current_id()
	var target_index: int = _target_index(delta)
	if target_index < 0:
		return ""
	_current_index = target_index
	return _resource_ids[_current_index]


func sync_current(resource_id: String) -> bool:
	var index: int = _resource_ids.find(resource_id.strip_edges())
	if index < 0:
		return false
	_current_index = index
	return true


func snapshot_ids() -> PackedStringArray:
	return _resource_ids.duplicate()


func _peek(delta: int) -> String:
	var target_index: int = _target_index(delta)
	return _resource_ids[target_index] if target_index >= 0 else ""


func _target_index(delta: int) -> int:
	if not is_active() or _resource_ids.is_empty():
		return -1
	var target_index: int = _current_index + delta
	if _wrap:
		target_index = posmod(target_index, _resource_ids.size())
	elif target_index < 0 or target_index >= _resource_ids.size():
		return -1
	return target_index
