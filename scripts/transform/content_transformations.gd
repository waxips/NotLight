# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightContentTransformations
extends RefCounted

# Pure, local conversion. No session, network, UI or board mutations.
const FORMULAS: StringName = &"formulas"
const TABLES: StringName = &"tables"
const CODE: StringName = &"code"
const BLOCKS: StringName = &"blocks"
const DOCUMENT: StringName = &"document"
const TEXT: StringName = &"text"
const FORMULA: StringName = &"formula"
const TABLE: StringName = &"table"

static func extract(source: String, mode: StringName, include_inline: bool = true, include_simple: bool = true, unique: bool = true) -> NotLightContentPlan:
	var doc: NotLightRichContent = NotLightRichContent.from_source(source)
	if doc == null:
		return null
	var plan: NotLightContentPlan = NotLightContentPlan.new()
	var seen: Dictionary = {}
	for block: NotLightRichContent.Block in doc.blocks:
		if block.kind == &"table":
			if mode in [TABLES, BLOCKS]:
				plan.items.append(NotLightContentItem.new(&"table", block.source))
			# Combined mode extracts both the intact table and its math; the user can deselect duplicates.
			if mode in [FORMULAS, BLOCKS]:
				for row: PackedStringArray in block.rows:
					for cell: String in row:
						_append_segments(plan, NotLightRichMarkup.cell_segments(cell), mode, include_inline, include_simple, unique, seen)
						if plan.items.size() > NotLightContentPlan.MAX_LOCAL_ITEMS:
							return null
		else:
			_append_segments(plan, block.segments, mode, include_inline, include_simple, unique, seen)
		if plan.items.size() > NotLightContentPlan.MAX_LOCAL_ITEMS:
			return null
	return plan if _valid(plan) else null

static func _append_segments(plan: NotLightContentPlan, segments: Array[Dictionary], mode: StringName, include_inline: bool, include_simple: bool, unique: bool, seen: Dictionary) -> void:
	for segment: Dictionary in segments:
		var content: String = str(segment["content"])
		if segment["kind"] == &"formula" and mode in [FORMULAS, BLOCKS]:
			var inline: bool = bool(segment.get("inline", false))
			if inline and (not include_inline or (not include_simple and (content.length() == 1 or content.is_valid_float()))):
				continue
			if unique and seen.has(content):
				continue
			seen[content] = true
			plan.items.append(NotLightContentItem.new(&"formula", content))
		elif segment["kind"] == &"code" and mode in [CODE, BLOCKS]:
			# Fenced code is an independent Rich Document; inline code remains inline.
			if content.begins_with("```") or content.begins_with("~~~"):
				plan.items.append(NotLightContentItem.new(&"document", content))
		if plan.items.size() > NotLightContentPlan.MAX_LOCAL_ITEMS:
			return

static func paste_options(source: String) -> Dictionary:
	var options: Dictionary = {}
	if source.strip_edges().is_empty() or source.length() > NotLightRichContent.MAX_SOURCE:
		return options
	var text_plan: NotLightContentPlan = NotLightContentPlan.new()
	text_plan.card_style = false
	# Split only at line/word boundaries where possible; preserve every character.
	var cursor: int = 0
	while cursor < source.length():
		var end: int = mini(source.length(), cursor + NotLightContentPlan.MAX_ITEM_CHARS)
		if end < source.length():
			var boundary: int = source.rfind("\n", end - 1)
			if boundary <= cursor:
				boundary = source.rfind(" ", end - 1)
			if boundary > cursor:
				end = boundary + 1
		var item: NotLightContentItem = NotLightContentItem.new(&"text", source.substr(cursor, end - cursor))
		item.literal = true
		text_plan.items.append(item)
		cursor = end
	if _valid(text_plan):
		options[TEXT] = text_plan
	var normalized: String = NotLightRichClipboard.detect(source)
	if normalized.is_empty():
		normalized = source
	var doc: NotLightRichContent = NotLightRichContent.from_source(normalized)
	if doc != null:
		options[DOCUMENT] = _single(&"document", doc.source)
		if doc.is_table():
			options[TABLE] = _single(&"table", doc.source)
		else:
			var csv: String = NotLightRichClipboard._delimited(source, ",")
			if not csv.is_empty() and NotLightRichContent.from_source(csv) != null:
				options[TABLE] = _single(&"table", csv)
		for mode: StringName in [FORMULAS, TABLES, CODE, BLOCKS]:
			var plan: NotLightContentPlan = extract(doc.source, mode)
			if plan != null:
				options[mode] = plan
	# Standalone explicit math or the same conservative interpreter as Ctrl+V.
	var pieces: Array[Dictionary] = NotLightRichMarkup.segments(source.strip_edges())
	if pieces.size() == 1 and pieces[0]["kind"] == &"formula":
		options[FORMULA] = _single(&"formula", str(pieces[0]["content"]))
	elif not options.has(TABLE) and not source.contains("\n"):
		var interpreted: FormulaTextInterpretation = FormulaTextInputInterpreter.interpret(source)
		if interpreted.recognized and not interpreted.latex.is_empty() and interpreted.latex.length() <= NotLightContentPlan.MAX_ITEM_CHARS:
			options[FORMULA] = _single(&"formula", interpreted.latex)
	return options

static func _single(kind: StringName, source: String) -> NotLightContentPlan:
	var plan: NotLightContentPlan = NotLightContentPlan.new()
	plan.items.append(NotLightContentItem.new(kind, source))
	return plan

static func _valid(plan: NotLightContentPlan) -> bool:
	if plan.items.is_empty() or plan.items.size() > NotLightContentPlan.MAX_LOCAL_ITEMS:
		return false
	var total: int = 0
	for item: NotLightContentItem in plan.items:
		total += item.content.length()
		if item.kind == &"formula" and item.content.length() > NotLightContentPlan.MAX_ITEM_CHARS:
			return false
	return total <= NotLightContentPlan.MAX_LOCAL_TOTAL_CHARS

static func preferred_paste_mode(source: String, options: Dictionary) -> StringName:
	var normalized: String = NotLightRichClipboard.detect(source)
	if not normalized.is_empty():
		var doc: NotLightRichContent = NotLightRichContent.from_source(normalized)
		if doc != null:
			return TABLE if options.has(TABLE) and doc.is_table() else DOCUMENT
	if options.has(FORMULA):
		return FORMULA
	return TEXT


static func spatial_options(runtime: BoardRuntime, ids: PackedInt64Array) -> NotLightSpatialContentPlan:
	return NotLightSpatialContentPlan.prepare(runtime, ids)
