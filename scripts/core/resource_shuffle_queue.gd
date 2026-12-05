# SPDX-License-Identifier: GPL-3.0-or-later
class_name ResourceShuffleQueue
extends RefCounted

var _resource_ids: PackedStringArray = PackedStringArray()
var _current_index: int = -1


func rebuild(source_ids: PackedStringArray, random: RandomNumberGenerator) -> void:
	_resource_ids = source_ids.duplicate()
	_current_index = -1
	if _resource_ids.is_empty():
		return
	var rng: RandomNumberGenerator = random
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	for index: int in range(_resource_ids.size() - 1, 0, -1):
		var swap_index: int = rng.randi_range(0, index)
		var temporary: String = _resource_ids[index]
		_resource_ids[index] = _resource_ids[swap_index]
		_resource_ids[swap_index] = temporary
	_current_index = 0


func clear() -> void:
	_resource_ids = PackedStringArray()
	_current_index = -1


func is_empty() -> bool:
	return _resource_ids.is_empty()


func size() -> int:
	return _resource_ids.size()


func index() -> int:
	return _current_index


func current() -> String:
	if _current_index < 0 or _current_index >= _resource_ids.size():
		return ""
	return _resource_ids[_current_index]


func next() -> String:
	return _move(1)


func previous() -> String:
	return _move(-1)


func peek(delta: int) -> String:
	if _resource_ids.is_empty():
		return ""
	var base_index: int = _current_index if _current_index >= 0 else 0
	return _resource_ids[posmod(base_index + delta, _resource_ids.size())]


func snapshot() -> PackedStringArray:
	return _resource_ids.duplicate()


func rotate_order(offset: int) -> void:
	if _resource_ids.size() <= 1:
		return
	var shift: int = posmod(offset, _resource_ids.size())
	if shift == 0:
		return
	var rotated: PackedStringArray = PackedStringArray()
	for index: int in range(_resource_ids.size()):
		rotated.append(_resource_ids[posmod(index + shift, _resource_ids.size())])
	_resource_ids = rotated
	_current_index = 0


func _move(delta: int) -> String:
	if _resource_ids.is_empty():
		_current_index = -1
		return ""
	_current_index = posmod(_current_index + delta, _resource_ids.size())
	return _resource_ids[_current_index]
