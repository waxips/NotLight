# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree

var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _run() -> void:
	var token: String = NotLightRichContent.image_token("sample-image")
	var source: String = "| x | Graph |\n| --- | --- |\n| $x^2$ | Caption " + token + " |"
	check(NotLightRichContent.asset_references(source) == PackedStringArray(["sample-image"]), "Rich image reference")
	check(NotLightRichContent.asset_references("`" + token + "`").is_empty(), "Code remains opaque")
	check(NotLightRichContent.remap_image_references(source, {"sample-image": "new-image"}) == source.replace("sample-image", "new-image"), "Exact source remap")
	var doc: NotLightRichContent = NotLightRichContent.from_source(source)
	check(doc != null and doc.is_table(), "Mixed table parses")
	if doc == null:
		quit(1)
		return
	var layout: NotLightRichLayout = NotLightRichLayout.new()
	layout.build(doc)
	var images: int = 0
	for op: NotLightRichLayout.Op in layout.ops:
		if op.kind == &"image":
			images += 1
			check(op.text == "sample-image" and op.rect.has_area(), "Image geometry")
	check(images == 1, "Image op")
	var runtime: BoardRuntime = BoardRuntime.new()
	var table: NotLightRichCommand = NotLightRichCommand.new(source, Rect2(0, 0, 640, 320), 1, true)
	var text: CreateTextBlockCommand = CreateTextBlockCommand.new(Rect2(700, 0, 180, 60), "Caption")
	check(runtime.commands.execute(table, runtime), "Table created")
	check(runtime.commands.execute(text, runtime), "Text created")
	var ids: PackedInt64Array = PackedInt64Array([table.created_entity_id, text.created_entity_id])
	check(runtime.model.modules.get_asset_refs(ids[0]) == PackedStringArray(["sample-image"]), "Store derives references")
	var document: Dictionary = runtime.write_document(BoardDocumentSchema.make_empty())
	check(BoardDocumentSchema.collect_asset_references(document).has("sample-image"), "Board resource closure")
	var remapped: Dictionary = BoardDocumentSchema.remap_asset_references(document, {"sample-image": "new-image"})
	check(BoardDocumentSchema.collect_asset_references(remapped) == PackedStringArray(["new-image"]), "Remapped resource closure")
	check(runtime.commands.execute(ChangeBoardGroupCommand.new(ids, 0), runtime), "Source group")
	var group: int = runtime.groups.selected_group(ids)
	var link: int = runtime.create_connector(ids[0], ids[1], ConnectorGeometry.ANCHOR_RIGHT, ConnectorGeometry.ANCHOR_LEFT, ConnectorStore.DEFAULT_COLOR, 2.0, PackedVector2Array([Vector2(660, 70)]))
	check(link > 0, "Internal link")
	var plan: NotLightSpatialContentPlan = NotLightSpatialContentPlan.prepare(runtime, ids)
	check(plan.error_key.is_empty() and plan.can_replace(), "Prepare group")
	check(plan.place(runtime, false), "Copy placement")
	if not plan.error_key.is_empty() or not plan.bounds.has_area():
		quit(1)
		return
	var copy: NotLightSpatialContentCommand = NotLightSpatialContentCommand.new(plan, false)
	check(runtime.commands.execute(copy, runtime), "Copy group to embedded board")
	check(runtime.model.contains(ids[0]) and runtime.model.contains(ids[1]), "Copy preserves source")
	var state: Dictionary = runtime.model.modules.get_state(copy.created_entity_id)
	var child: BoardRuntime = NotLightBoardSpaceContent.load_runtime(state)
	check(child != null, "Read transformed child")
	if child != null:
		check(child.groups.selected_group(ids) == group, "Child group membership")
		check(child.model.connectors.get_router_points(link) == PackedVector2Array([Vector2(660, 70)]), "Child connector route")
		check(child.model.modules.get_asset_refs(ids[0]).has("sample-image"), "Child asset ref")
		check(child.model.get_entity_bounds(ids[0]) == runtime.model.get_entity_bounds(ids[0]), "Child coordinates")
	check(runtime.commands.undo(runtime), "Copy undo")
	check(runtime.commands.redo(runtime), "Copy redo")
	check(runtime.commands.undo(runtime), "Copy undo again")
	plan = NotLightSpatialContentPlan.prepare(runtime, ids)
	check(plan.place(runtime, true), "Replace placement")
	var replacement: NotLightSpatialContentCommand = NotLightSpatialContentCommand.new(plan, true)
	check(runtime.commands.execute(replacement, runtime), "Replace group")
	check(not runtime.model.contains(ids[0]) and not runtime.model.contains(link), "Originals replaced")
	check(runtime.commands.undo(runtime), "Replace undo")
	check(runtime.model.contains(link) and runtime.groups.selected_group(ids) == group, "Source restored")
	check(runtime.commands.redo(runtime), "Replace redo")
	check(runtime.commands.undo(runtime), "Replace undo again")
	var outside: CreateTextBlockCommand = CreateTextBlockCommand.new(Rect2(1000, 0, 180, 60), "Outside")
	check(runtime.commands.execute(outside, runtime), "External object")
	var external: int = runtime.create_connector(ids[1], outside.created_entity_id, ConnectorGeometry.ANCHOR_RIGHT, ConnectorGeometry.ANCHOR_LEFT, ConnectorStore.DEFAULT_COLOR, 2.0)
	check(external > 0, "External link")
	plan = NotLightSpatialContentPlan.prepare(runtime, ids)
	check(not plan.can_replace() and not plan.place(runtime, true) and plan.place(runtime, false), "Cross-boundary link blocks replacement")
	if failures == 0: print("NotLight rich images smoke test passed.")
	quit(0 if failures == 0 else 1)
