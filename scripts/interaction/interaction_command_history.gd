# SPDX-License-Identifier: GPL-3.0-or-later
class_name InteractionCommandHistory
extends RefCounted

signal history_changed(can_undo: bool, can_redo: bool, undo_label: String, redo_label: String)

const DEFAULT_LIMIT: int = 256

var limit: int = DEFAULT_LIMIT
var _undo_stack: Array[InteractionUndoCommand] = []
var _redo_stack: Array[InteractionUndoCommand] = []


func record_applied(command: InteractionUndoCommand) -> bool:
	if command == null:
		return false
	_undo_stack.append(command)
	_trim()
	_redo_stack.clear()
	_emit_changed()
	return true


func undo() -> bool:
	if _undo_stack.is_empty():
		return false
	var index: int = _undo_stack.size() - 1
	var command: InteractionUndoCommand = _undo_stack[index]
	_undo_stack.remove_at(index)
	if command == null or not command.undo():
		_undo_stack.append(command)
		return false
	_redo_stack.append(command)
	_emit_changed()
	return true


func redo() -> bool:
	if _redo_stack.is_empty():
		return false
	var index: int = _redo_stack.size() - 1
	var command: InteractionUndoCommand = _redo_stack[index]
	_redo_stack.remove_at(index)
	if command == null or not command.redo():
		_redo_stack.append(command)
		return false
	_undo_stack.append(command)
	_trim()
	_emit_changed()
	return true


func can_undo() -> bool:
	return not _undo_stack.is_empty()


func can_redo() -> bool:
	return not _redo_stack.is_empty()


func get_undo_label() -> String:
	return _undo_stack[_undo_stack.size() - 1].label if can_undo() else ""


func get_redo_label() -> String:
	return _redo_stack[_redo_stack.size() - 1].label if can_redo() else ""


func get_recent_undo_labels(max_count: int = 5) -> PackedStringArray:
	return _recent_labels(_undo_stack, max_count)


func get_recent_redo_labels(max_count: int = 5) -> PackedStringArray:
	return _recent_labels(_redo_stack, max_count)


func clear() -> void:
	_undo_stack.clear()
	_redo_stack.clear()
	_emit_changed()


func _recent_labels(stack: Array[InteractionUndoCommand], max_count: int) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	var count: int = mini(stack.size(), maxi(0, max_count))
	for offset: int in range(count):
		var command: InteractionUndoCommand = stack[stack.size() - 1 - offset]
		result.append(command.label if command != null else "")
	return result


func _trim() -> void:
	while _undo_stack.size() > maxi(limit, 1):
		_undo_stack.remove_at(0)


func _emit_changed() -> void:
	history_changed.emit(can_undo(), can_redo(), get_undo_label(), get_redo_label())
