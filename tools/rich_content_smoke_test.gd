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
	var source: String = "| Function | Derivative |\n| --- | :---: |\n| $x^2$ | $2x$ |\n| $\\ln|x|$ | a\\|b |"
	var doc: NotLightRichContent = NotLightRichContent.from_source(source)
	check(doc != null and doc.is_table(), "Markdown table rejected")
	if doc == null or not doc.is_table():
		quit(1)
		return
	check(doc.blocks[0].rows[2][1] == "a|b", "Escaped pipe lost")
	check(doc.blocks[0].rows[2][0] == "$\\ln|x|$", "Math pipe split")
	check(NotLightRichMarkup.looks_like_math("2x"), "Simple coefficient not recognized")
	check(NotLightRichClipboard.detect("A\tB\n1\t2").begins_with("|"), "TSV rejected")
	check(NotLightRichClipboard.detect("\\begin{tabular}{lc} A & B \\\\ $x$ & $2x$ \\end{tabular}").begins_with("|"), "Tabular rejected")
	check(NotLightRichClipboard.detect("\\begin{pmatrix}1&2\\\\3&4\\end{pmatrix}").is_empty(), "Matrix converted to table")
	var fenced: NotLightRichContent = NotLightRichContent.from_source("```text\n" + source + "\n```")
	check(fenced != null and not fenced.has_table(), "Code fence converted to table")
	var layout: NotLightRichLayout = NotLightRichLayout.new()
	layout.build(doc)
	check(layout.extent.x > 0.0 and layout.extent.y > 0.0, "Empty layout")
	var math_count: int = 0
	for op: NotLightRichLayout.Op in layout.ops:
		if op.kind == &"math":
			math_count += 1
	check(math_count == 3, "Unexpected number of math runs")
	var runtime: BoardRuntime = BoardRuntime.new()
	var bounds: Rect2 = Rect2(Vector2(50, 50), layout.extent)
	var command: NotLightRichCommand = NotLightRichCommand.new(source, bounds, 0, true)
	check(runtime.commands.execute(command, runtime), "Creation failed")
	var id: int = command.created_entity_id
	check(id > 0 and runtime.model.modules.contains(id), "Missing native table")
	var saved: Dictionary = runtime.write_document(BoardDocumentSchema.make_empty())
	check(BoardDocumentSchema.collect_module_references(saved).is_empty(), "Built-in requires external module")
	var restored: BoardRuntime = BoardRuntime.new()
	restored.load_document(saved)
	check(restored.model.modules.contains(id), "Reload failed")
	var record: Dictionary = restored.model.modules.get_record(id)
	check(NotLightRichContent.source_from_state(record.get("instance_state", {})) == source, "Source lost in roundtrip")
	var updated: Dictionary = record.duplicate(true)
	updated["instance_state"] = NotLightRichContent.state_for(source.replace("Derivative", "Slope"))
	var edit: NotLightRichEditCommand = NotLightRichEditCommand.new(id, record, updated, bounds, bounds, 0.0)
	check(restored.commands.execute(edit, restored), "Edit failed")
	check(restored.commands.undo(restored), "Edit undo failed")
	check(restored.model.modules.get_record(id) == record, "Edit undo lost content")
	check(runtime.commands.undo(runtime) and not runtime.model.modules.contains(id), "Create undo failed")
	check(runtime.commands.redo(runtime) and runtime.model.modules.contains(id), "Create redo failed")
	var answer: String = "# Derivatives\n\n" + source
	var plan: NotLightContentPlan = NotLightAiAnswer.document_plan(answer)
	check(plan != null and plan.items.size() == 1 and plan.items[0].kind == &"document", "AI document export failed")
	check(NotLightAiAnswer.tables_only(answer) != null, "AI table extraction failed")
	check(NotLightAiAnswer.formulas_only(answer) != null, "AI table formula extraction failed")
	# The shared presentation model must carry emphasis across opaque math runs.
	var styled: Array[Dictionary] = NotLightRichMarkup.styled_segments(NotLightRichMarkup.segments("## **Velocity $v(t)$ is known**\n==Speed $v_0$=="))
	var bold_math: bool = false
	var after_math: bool = false
	var highlighted_math: bool = false
	for piece: Dictionary in styled:
		var flags: int = int(piece.get("flags", 0))
		if piece["kind"] == &"formula" and piece["content"] == "v(t)":
			bold_math = (flags & TextBlockStore.FONT_STYLE_BOLD) != 0 and int(piece.get("heading", 0)) == 2
		if piece["kind"] == &"text" and str(piece["content"]).contains("is known"):
			after_math = (flags & TextBlockStore.FONT_STYLE_BOLD) != 0
		if piece["kind"] == &"formula" and piece["content"] == "v_0":
			highlighted_math = (flags & NotLightRichMarkup.STYLE_HIGHLIGHT) != 0
	check(bold_math and after_math and highlighted_math, "Styles lost around inline math")
	var inferred: Array[Dictionary] = NotLightRichMarkup.cell_segments("(s(t))")
	check(inferred.size() == 1 and inferred[0]["kind"] == &"formula" and inferred[0]["content"] == "s(t)", "Table function inference failed")
	var literal: Array[Dictionary] = NotLightRichMarkup.cell_segments("`(s(t))`")
	check(literal.size() == 1 and literal[0]["kind"] == &"code", "Literal cell converted to math")
	var code_doc: NotLightRichContent = NotLightRichContent.from_source("# Example\n```python\nif x == 3:\n    print(x)\n```\nText")
	layout.build(code_doc)
	var code_panel: bool = false
	var indented: bool = false
	for op: NotLightRichLayout.Op in layout.ops:
		if op.kind == &"code_panel":
			code_panel = true
		if op.role == "code_line" and op.text.begins_with("    print"):
			indented = true
	check(code_panel and indented, "Code panel or indentation missing")
	# Explicit math delimiters are authoritative even for short relations and bars.
	for example: String in ["$|x|$", "$D>0$"]:
		var explicit: Array[Dictionary] = NotLightRichMarkup.cell_segments(example)
		check(explicit.size() == 1 and explicit[0]["kind"] == &"formula", "Explicit math rejected: " + example)
	var relation: Array[Dictionary] = NotLightRichMarkup.styled_segments(NotLightRichMarkup.segments("**If $D>0$, two roots**"))
	var relation_ok: bool = false
	for piece: Dictionary in relation:
		if piece["kind"] == &"formula":
			relation_ok = piece["content"] == "D>0" and (int(piece.get("flags", 0)) & TextBlockStore.FONT_STYLE_BOLD) != 0
	check(relation_ok, "Relation inside bold text lost")
	var legacy_doc: NotLightRichContent = NotLightRichContent.from_source(source)
	legacy_doc.apply_dimensions({"column_widths": [0.7, 0.3]})
	check(is_equal_approx(legacy_doc.column_widths[0], 422.8) and is_equal_approx(legacy_doc.column_widths[1], 181.2), "Fractional legacy widths recovered")
	legacy_doc.apply_dimensions({"column_widths": [40, 0]})
	check(legacy_doc.column_widths == PackedFloat32Array([40.0, 0.0]), "Explicit narrow and auto widths preserved")
	var resized_doc: NotLightRichContent = NotLightRichContent.from_source(source)
	var dimensions: Dictionary = NotLightRichContent.state_for(source, PackedFloat32Array([180.0, 360.0]), PackedFloat32Array([64.0, 110.0, 0.0]))
	resized_doc.apply_dimensions(dimensions)
	layout.build(resized_doc)
	for op: NotLightRichLayout.Op in layout.ops:
		if op.kind == &"cell" and op.cell_row == 1:
			check(is_equal_approx(op.rect.size.x, 180.0 if op.cell_column == 0 else 360.0) and op.rect.size.y >= 110.0, "Table dimensions not applied")
	var dimension_command: NotLightRichCommand = NotLightRichCommand.new(source, Rect2(Vector2(50, 50), layout.extent), 0, true, dimensions)
	check(runtime.commands.execute(dimension_command, runtime), "Sized table creation failed")
	var dim_id: int = dimension_command.created_entity_id
	var dim_saved: Dictionary = runtime.write_document(BoardDocumentSchema.make_empty())
	var dim_restored: BoardRuntime = BoardRuntime.new()
	dim_restored.load_document(dim_saved)
	var dim_record: Dictionary = dim_restored.model.modules.get_record(dim_id)
	var dim_state: Dictionary = dim_record.get("instance_state", {})
	resized_doc.apply_dimensions(dim_state)
	check(resized_doc.column_widths == PackedFloat32Array([180.0, 360.0]) and resized_doc.row_heights[1] == 110.0, "Table dimensions lost in roundtrip")
	check(runtime.commands.undo(runtime) and not runtime.model.modules.contains(dim_id), "Sized table undo failed")
	check(runtime.commands.redo(runtime) and runtime.model.modules.get_record(dim_id).get("instance_state", {}) == dim_state, "Sized table redo failed")
	for background: Color in [Color("#dff1e5"), Color("#237f52"), Color("#151e19"), Color("#fffef8")]:
		var pair: Array[Color] = NotLightTheme.selection_palette(background, Color("#202a24"))
		check(NotLightTheme.contrast_ratio(pair[0], pair[1]) >= 4.5, "Selected text contrast below 4.5")
		check(NotLightTheme.contrast_ratio(pair[0], background) >= 3.0, "Selection indistinguishable from background")
	# Even-odd geometry must preserve holes instead of filling the entire loop.
	var contours: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(10, 10), Vector2(0, 10)]),
		PackedVector2Array([Vector2(3, 3), Vector2(3, 7), Vector2(7, 7), Vector2(7, 3)])
	]
	var triangles: PackedVector2Array = NotLightTranslucentInk.tessellate(contours)
	var coverage: float = 0.0
	for i: int in range(0, triangles.size(), 3):
		coverage += absf((triangles[i + 1] - triangles[i]).cross(triangles[i + 2] - triangles[i])) * 0.5
	check(is_equal_approx(coverage, 84.0), "Translucent ink hole or overlapping triangle coverage")
	# Local transformation shares the plan and transactional command with AI.
	var mixed: String = "# Motion\n\n**Value $x^2$**\n\n| A | B |\n|---|---|\n| $x^2$ | $D>0$ |\n\n$$v_0=3$$\n\n```python\nprint('$not_math$')\n```"
	var extracted: NotLightContentPlan = NotLightContentTransformations.extract(mixed, &"blocks")
	check(extracted != null and extracted.items.size() == 5, "Mixed extraction or deduplication failed")
	if extracted != null:
		var converted: BoardRuntime = BoardRuntime.new()
		var original_command: NotLightRichCommand = NotLightRichCommand.new(mixed, Rect2(0, 0, 700, 400), 0)
		check(converted.commands.execute(original_command, converted), "Source creation failed")
		var source_id: int = original_command.created_entity_id
		var snapshot: Dictionary = converted.model.modules.get_record(source_id)
		check(extracted.layout(converted, Vector2(900, 0)), "Extraction placement failed")
		check(converted.model.modules.get_record(source_id) == snapshot, "Layout changed source")
		var transform_command: NotLightContentCreateCommand = NotLightContentCreateCommand.new(extracted)
		check(converted.commands.execute(transform_command, converted), "Extraction commit failed")
		check(transform_command.created_ids.size() == extracted.items.size(), "Extraction object count wrong")
		check(converted.commands.undo(converted), "Extraction undo failed")
		for entity_id: int in transform_command.created_ids:
			check(not converted.model.contains(entity_id), "Undo left an extracted object")
		check(converted.model.modules.get_record(source_id) == snapshot, "Undo altered original")
		check(converted.commands.redo(converted), "Extraction redo failed")
	var paste: Dictionary = NotLightContentTransformations.paste_options("A\tB\n$x^2$\t$2x$")
	check(paste.has(&"table") and paste.has(&"document") and paste.has(&"text") and paste.has(&"formulas"), "TSV alternatives missing")
	var literal_options: Dictionary = NotLightContentTransformations.paste_options("**literal**")
	var text_plan: NotLightContentPlan = literal_options.get(&"text")
	check(text_plan != null, "Plain paste missing")
	if text_plan != null:
		text_plan.items[0].prepare_presentation(false)
		check(text_plan.items[0].rendered_text == "**literal**", "Plain paste silently formatted source")
	var csv_options: Dictionary = NotLightContentTransformations.paste_options("name,value\nx,2")
	check(csv_options.has(&"table"), "Explicit CSV alternative missing")
	_test_formula_cell_centers()
	if failures == 0:
		print("Rich Content smoke test passed")
	quit(0 if failures == 0 else 1)


func _test_formula_cell_centers() -> void:
	var source: String = "| A | B | C |\n| :--- | ---: | :---: |\n| $\\cos x$ | $\\frac{1}{x}$ | $x^2$ |\n| $y$ | Text with a long description on several lines | $\\sin x$ |"
	var doc: NotLightRichContent = NotLightRichContent.from_source(source)
	check(doc != null and doc.is_table(), "Center test source rejected")
	if doc == null or not doc.is_table(): return
	doc.row_heights = PackedFloat32Array([0, 130, 180])
	var layout: NotLightRichLayout = NotLightRichLayout.new()
	layout.build(doc, 420.0)
	var cell: Rect2
	var count: int = 0
	for op: NotLightRichLayout.Op in layout.ops:
		if op.kind == &"cell":
			cell = op.rect
		elif op.kind == &"math":
			count += 1
			check(op.rect.get_center().is_equal_approx(cell.get_center()), "Formula not centered in actual cell: " + op.text)
	check(count == 5, "Expected five centered formula cells")
