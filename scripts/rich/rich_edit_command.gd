# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightRichEditCommand
extends BoardCommand

var _id: int
var _before: Dictionary
var _after: Dictionary
var _before_bounds: Rect2
var _after_bounds: Rect2
var _rotation: float

func _init(entity_id: int, before: Dictionary, after: Dictionary, before_bounds: Rect2, after_bounds: Rect2, rotation: float) -> void:
	_id = entity_id
	_before = before.duplicate(true)
	_after = after.duplicate(true)
	_before_bounds = before_bounds
	_after_bounds = after_bounds
	_rotation = rotation
	label = NotLightL10n.text("rich.edit")

func execute(runtime: BoardRuntime) -> bool:
	return _apply(runtime, _after, _after_bounds)

func undo(runtime: BoardRuntime) -> bool:
	return _apply(runtime, _before, _before_bounds)

func _apply(runtime: BoardRuntime, record: Dictionary, bounds: Rect2) -> bool:
	if runtime == null or not runtime.model.modules.contains(_id) or not bounds.has_area():
		return false
	var previous: Dictionary = runtime.model.modules.get_record(_id)
	runtime.begin_change_batch()
	var success: bool = runtime.model.modules.apply_record(_id, record)
	if success and not runtime.set_entity_transform(_id, bounds, _rotation):
		runtime.model.modules.apply_record(_id, previous)
		success = false
	runtime.end_change_batch()
	return success
