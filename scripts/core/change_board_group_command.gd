# SPDX-License-Identifier: GPL-3.0-or-later
class_name ChangeBoardGroupCommand
extends BoardCommand

var _before: Dictionary = {}
var _after: Dictionary = {}
var _ids: PackedInt64Array
var _mode: int
var _prepared: bool = false

# 0 = group/merge; 1 = ungroup; 2 = detach selected child.
func _init(ids: PackedInt64Array, mode: int) -> void:
	_ids = ids.duplicate()
	_mode = mode
	label = NotLightL10n.text(["spaces.group", "spaces.ungroup", "spaces.detach"][_mode])

func execute(runtime: BoardRuntime) -> bool:
	if not _prepared:
		var candidates: PackedInt64Array = runtime.groups.expand(_ids) if _mode != 2 else _ids
		var valid: PackedInt64Array = PackedInt64Array()
		for entity_id: int in candidates:
			if runtime.model.contains(entity_id) and runtime.model.get_entity_type(entity_id) != BoardEntityTypes.CONNECTOR:
				valid.append(entity_id)
		if valid.is_empty() or (_mode == 0 and (valid.size() < 2 or runtime.groups.selected_group(valid) > 0)):
			return false
		var new_group: int = runtime.model.allocator.allocate() if _mode == 0 else 0
		for entity_id: int in valid:
			var previous: int = runtime.groups.raw_group(entity_id)
			if previous != new_group:
				_before[entity_id] = previous
				_after[entity_id] = new_group
		_prepared = not _after.is_empty()
	if not _prepared:
		return false
	return _apply(runtime, _after, _mode == 0)

func undo(runtime: BoardRuntime) -> bool:
	return _apply(runtime, _before, false)

func _apply(runtime: BoardRuntime, values: Dictionary, select_group: bool) -> bool:
	for key: Variant in values:
		if not runtime.model.contains(int(key)):
			return false
	for key: Variant in values:
		runtime.groups.set_member(int(key), int(values[key]))
	if select_group:
		runtime.selection.set_many(runtime.groups.expand(_ids))
	else:
		runtime.selection.set_many(_ids)
	runtime.notify_content_changed()
	return true
