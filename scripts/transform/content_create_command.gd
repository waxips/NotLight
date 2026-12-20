# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightContentCreateCommand
extends BoardCommand

# One history entry for an approved create-only plan. Existing object edits
# are deliberately not exposed. Child commands own their normal serialization.
var _items: Array[NotLightContentItem] = []
var _links: Array[Vector2i] = []
var _children: Array[BoardCommand] = []
var created_ids: PackedInt64Array = PackedInt64Array()


func _init(plan: NotLightContentPlan, command_label: String = "") -> void:
	label = command_label if not command_label.is_empty() else NotLightL10n.text("transform.command")
	for item: NotLightContentItem in plan.items:
		var copied: NotLightContentItem = NotLightContentItem.new(item.kind, item.content)
		copied.literal = item.literal
		copied.dimensions = item.dimensions.duplicate(true)
		copied.bounds = item.bounds
		copied.background = item.background
		copied.foreground = item.foreground
		copied.rendered_text = item.rendered_text
		copied.style_runs.assign(item.style_runs.duplicate(true))
		_items.append(copied)
	_links.assign(plan.links)


func execute(runtime: BoardRuntime) -> bool:
	if runtime == null or _items.is_empty():
		return false
	if not _children.is_empty():
		return _redo_children(runtime)
	runtime.begin_change_batch()
	var z_order: int = runtime.model.get_max_z_order() + 1
	for item: NotLightContentItem in _items:
		var command: BoardCommand
		if item.kind == &"text":
			command = CreateTextBlockCommand.new(item.bounds, item.rendered_text, TextBlockStore.DEFAULT_FONT_SIZE, HORIZONTAL_ALIGNMENT_LEFT, TextBlockStore.STYLE_PLAIN, TextBlockStore.LAYOUT_FIXED_WIDTH, item.background, item.foreground, z_order, TextBlockStore.DEFAULT_FONT_FAMILY, 0, item.style_runs)
		elif item.kind in [&"document", &"table"]:
			command = NotLightRichCommand.new(item.content, item.bounds, z_order, item.kind == &"table", item.dimensions)
		else:
			command = CreateFormulaCommand.new(item.bounds, item.content, FormulaStore.DEFAULT_DISPLAY_MODE, FormulaStore.DEFAULT_FONT_SCALE, item.foreground, z_order)
		if not command.execute(runtime):
			_rollback(runtime, _children.size())
			_children.clear()
			created_ids.clear()
			runtime.end_change_batch()
			return false
		_children.append(command)
		if command is CreateTextBlockCommand:
			created_ids.append((command as CreateTextBlockCommand).created_entity_id)
		elif command is NotLightRichCommand:
			created_ids.append((command as NotLightRichCommand).created_entity_id)
		else:
			created_ids.append((command as CreateFormulaCommand).created_entity_id)
		z_order += 1
	for edge: Vector2i in _links:
		var anchors: Vector2i = NotLightContentPlan.connection_anchors(_items[edge.x].bounds, _items[edge.y].bounds)
		var link: CreateConnectorCommand = CreateConnectorCommand.new(created_ids[edge.x], created_ids[edge.y], anchors.x, anchors.y)
		if not link.execute(runtime):
			_rollback(runtime, _children.size())
			_children.clear()
			created_ids.clear()
			runtime.end_change_batch()
			return false
		_children.append(link)
		created_ids.append(link.created_entity_id)
	runtime.end_change_batch()
	return true


func undo(runtime: BoardRuntime) -> bool:
	if runtime == null or _children.is_empty():
		return false
	# Avoid deleting later external links implicitly via remove_entity().
	for entity_id: int in created_ids:
		if not runtime.model.contains(entity_id):
			return false
		for attached: int in runtime.model.connectors.get_attached_connector_ids(entity_id):
			if not created_ids.has(attached):
				return false
	runtime.begin_change_batch()
	var success: bool = _rollback(runtime, _children.size())
	runtime.end_change_batch()
	return success


func _rollback(runtime: BoardRuntime, count: int) -> bool:
	for index: int in range(count - 1, -1, -1):
		if not _children[index].undo(runtime):
			return false
	return true


func _redo_children(runtime: BoardRuntime) -> bool:
	for entity_id: int in created_ids:
		if runtime.model.contains(entity_id):
			return false
	runtime.begin_change_batch()
	var applied: int = 0
	for command: BoardCommand in _children:
		if not command.redo(runtime):
			_rollback(runtime, applied)
			runtime.end_change_batch()
			return false
		applied += 1
	runtime.end_change_batch()
	return true
