# SPDX-License-Identifier: GPL-3.0-or-later
class_name InteractionUndoCommand
extends RefCounted

var label: String = ""
var _undo_callable: Callable
var _redo_callable: Callable


static func make(command_label: String, undo_callable: Callable, redo_callable: Callable) -> InteractionUndoCommand:
	var command: InteractionUndoCommand = InteractionUndoCommand.new()
	command.label = command_label
	command._undo_callable = undo_callable
	command._redo_callable = redo_callable
	return command


func undo() -> bool:
	if not _undo_callable.is_valid():
		return false
	return bool(_undo_callable.call())


func redo() -> bool:
	if not _redo_callable.is_valid():
		return false
	return bool(_redo_callable.call())
