# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightRichCommand
extends BoardCommand

# Built-in documents use ModuleStore as a native persisted envelope, not an
# installed executable module. Reuse its entity lifecycle and history contract.
var _source: String
var _bounds: Rect2
var _z: int
var _kind: String
var _dimensions: Dictionary
var _child: CreateModuleCommand
var created_entity_id: int = 0

func _init(source: String, bounds: Rect2, z_order: int, table: bool = false, dimensions: Dictionary = {}) -> void:
	_source = source
	_dimensions = dimensions.duplicate(true)
	_bounds = bounds
	_z = z_order
	_kind = NotLightRichContent.TABLE_ID if table else NotLightRichContent.DOCUMENT_ID
	label = NotLightL10n.text("rich.create_table" if table else "rich.create_document")

func execute(runtime: BoardRuntime) -> bool:
	if _child == null:
		var doc: NotLightRichContent = NotLightRichContent.from_source(_source)
		if doc == null or (_kind == NotLightRichContent.TABLE_ID and not doc.is_table()):
			return false
		_child = CreateModuleCommand.new(_bounds, _kind, NotLightRichContent.VERSION, NotLightRichContent.state_for(doc.source, NotLightRichContent.dimensions(_dimensions.get("column_widths", []), doc.blocks[0].rows[0].size(), 1200.0) if doc.is_table() else PackedFloat32Array(), NotLightRichContent.dimensions(_dimensions.get("row_heights", []), doc.blocks[0].rows.size(), 1200.0) if doc.is_table() else PackedFloat32Array()), NotLightL10n.text("rich.table" if _kind == NotLightRichContent.TABLE_ID else "rich.document"), PackedStringArray(), _z)
	if not _child.execute(runtime):
		return false
	created_entity_id = _child.created_entity_id
	return true

func undo(runtime: BoardRuntime) -> bool:
	return _child != null and _child.undo(runtime)
