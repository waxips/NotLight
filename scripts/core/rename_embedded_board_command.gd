# SPDX-License-Identifier: GPL-3.0-or-later
class_name RenameEmbeddedBoardCommand
extends BoardCommand

var entity_id: int
var before: String
var after: String

func _init(id: int, old_title: String, new_title: String) -> void:
	entity_id = id
	before = old_title
	after = new_title
	label = NotLightL10n.text("spaces.rename")

func execute(runtime: BoardRuntime) -> bool:
	return _apply(runtime, after)

func undo(runtime: BoardRuntime) -> bool:
	return _apply(runtime, before)

func _apply(runtime: BoardRuntime, value: String) -> bool:
	return runtime != null and runtime.model.modules.get_module_id(entity_id) == NotLightBoardSpaceContent.EMBEDDED_ID and runtime.model.modules.rename_instance(entity_id, value)
