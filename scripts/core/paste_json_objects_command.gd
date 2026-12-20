# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightPasteJsonObjectsCommand
extends BoardCommand

# A single history operation for an entire validated batch. Every member is
# laid out using its actual bounds; a failed child rolls back previous children.
var _children: Array[BoardCommand]=[]
var created_ids: PackedInt64Array=PackedInt64Array()

func _init(objects: Array[Dictionary], at: Vector2, runtime: BoardRuntime) -> void:
	label=NotLightL10n.text("clipboard.objects_paste")
	if not at.is_finite() or objects.is_empty(): return
	var sizes: Array[Vector2]=[]
	for item: Dictionary in objects:
		var extent: Vector2=Vector2(560,400)
		if item.get("type","")=="formula": extent=Vector2(360,90)
		elif NotLightRichContent.is_builtin(item["module_id"]):
			var doc: NotLightRichContent=NotLightRichContent.from_source(item["state"]["source"])
			if doc==null: return
			doc.apply_dimensions(item["state"])
			var layout: NotLightRichLayout=NotLightRichLayout.new(); layout.build(doc); extent=layout.extent.max(Vector2(240,180))
		else:
			extent=NotLightVisualObjects.default_size(item["module_id"],item["state"])
			if item["module_id"]!=NotLightVisualObjects.SHAPE_ID: extent=extent.max(Vector2(240,180))
		if not extent.is_finite() or extent.x<=0 or extent.y<=0: return
		sizes.append(extent)
	var origin: Vector2=at-sizes[0]*0.5
	var cursor: Vector2=origin
	var row_height: float=0.0
	var z: int=runtime.model.get_max_z_order()+1
	for i: int in range(objects.size()):
		var item: Dictionary=objects[i]
		var bounds: Rect2=Rect2(cursor,sizes[i])
		if item.get("type","")=="formula":
			_children.append(CreateFormulaCommand.new(bounds,item["state"]["source_latex"],FormulaStore.DEFAULT_DISPLAY_MODE,FormulaStore.DEFAULT_FONT_SCALE,FormulaStore.DEFAULT_FOREGROUND,z+i))
		elif NotLightRichContent.is_builtin(item["module_id"]):
			_children.append(NotLightRichCommand.new(item["state"]["source"],bounds,z+i,item["module_id"]==NotLightRichContent.TABLE_ID,item["state"]))
		else:
			_children.append(CreateModuleCommand.new(bounds,item["module_id"],1,item["state"],NotLightL10n.text(NotLightVisualObjects.title_key(item["module_id"])),PackedStringArray(),z+i))
		row_height=maxf(row_height,sizes[i].y)
		if i%2==1:
			cursor=Vector2(origin.x,cursor.y+row_height+32.0); row_height=0.0
		else: cursor.x+=sizes[i].x+32.0

func execute(runtime: BoardRuntime) -> bool:
	if _children.is_empty(): return false
	created_ids.clear()
	runtime.begin_change_batch()
	var completed: Array[BoardCommand]=[]
	for child: BoardCommand in _children:
		if not child.execute(runtime):
			for i: int in range(completed.size()-1,-1,-1): completed[i].undo(runtime)
			created_ids.clear(); runtime.end_change_batch(); return false
		completed.append(child)
		if child is CreateModuleCommand: created_ids.append((child as CreateModuleCommand).created_entity_id)
		elif child is NotLightRichCommand: created_ids.append((child as NotLightRichCommand).created_entity_id)
		elif child is CreateFormulaCommand: created_ids.append((child as CreateFormulaCommand).created_entity_id)
	runtime.end_change_batch()
	return true

func undo(runtime: BoardRuntime) -> bool:
	if created_ids.is_empty(): return false
	for id: int in created_ids:
		if not runtime.model.contains(id): return false
	runtime.begin_change_batch()
	for i: int in range(_children.size()-1,-1,-1): _children[i].undo(runtime)
	runtime.end_change_batch(); return true
