# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightRichContent
extends RefCounted

# Versioned source-backed document. Blocks are typed; wire data stays JSON-safe.
const DOCUMENT_ID: String = "notlight.rich-document"
const TABLE_ID: String = "notlight.rich-table"
const VERSION: int = 1
const MAX_SOURCE: int = 24000
const MAX_ROWS: int = 64
const MAX_COLUMNS: int = 16
const MAX_CELLS: int = 512

class Block extends RefCounted:
	var kind: StringName = &"prose"
	var source: String = ""
	var rows: Array[PackedStringArray] = []
	var header: bool = false
	var alignment: PackedInt32Array = PackedInt32Array()
	var segments: Array[Dictionary] = []

var source: String = ""
var blocks: Array[Block] = []
var column_widths: PackedFloat32Array = PackedFloat32Array()
var row_heights: PackedFloat32Array = PackedFloat32Array()

static func is_builtin(module_id: String) -> bool:
	return module_id == DOCUMENT_ID or module_id == TABLE_ID

static func from_source(value: String) -> NotLightRichContent:
	if value.length() > MAX_SOURCE or value.strip_edges().is_empty():
		return null
	var doc: NotLightRichContent = NotLightRichContent.new()
	doc.source = value.replace("\r\n", "\n").replace("\r", "\n")
	var lines: PackedStringArray = doc.source.split("\n")
	var pending: PackedStringArray = PackedStringArray()
	var fence: bool = false
	var display_math: bool = false
	var i: int = 0
	while i < lines.size():
		var line: String = lines[i]
		var clean: String = line.strip_edges()
		if clean.begins_with("```") or clean.begins_with("~~~"):
			fence = not fence
		elif not fence:
			if clean == "$$" or clean == "\\[" or clean == "\\]":
				display_math = not display_math
		if not fence and not display_math and not clean.begins_with("```") and not clean.begins_with("~~~") and i + 1 < lines.size():
			var head: PackedStringArray = pipe_cells(line)
			var rule: PackedStringArray = pipe_cells(lines[i + 1])
			if head.size() >= 2 and head.size() <= MAX_COLUMNS and rule.size() == head.size() and _is_rule(rule):
				var block: Block = Block.new()
				block.kind = &"table"
				block.header = true
				block.rows.append(head)
				for cell: String in rule:
					block.alignment.append(1 if cell.begins_with(":") and cell.ends_with(":") else (2 if cell.ends_with(":") else (0 if cell.begins_with(":") else -1)))
				var j: int = i + 2
				while j < lines.size():
					var row: PackedStringArray = pipe_cells(lines[j])
					if row.size() != head.size():
						break
					block.rows.append(row)
					if block.rows.size() > MAX_ROWS or block.rows.size() * head.size() > MAX_CELLS:
						return null
					j += 1
				doc._flush(pending)
				pending.clear()
				block.source = "\n".join(lines.slice(i, j))
				doc.blocks.append(block)
				i = j
				continue
		pending.append(line)
		i += 1
	doc._flush(pending)
	return doc

func _flush(lines: PackedStringArray) -> void:
	var value: String = "\n".join(lines)
	if value.strip_edges().is_empty():
		return
	var block: Block = Block.new()
	block.source = value
	block.segments = NotLightRichMarkup.segments(value)
	blocks.append(block)

static func pipe_cells(line: String) -> PackedStringArray:
	# Pipes inside inline math/code and escaped pipes are content, not separators.
	var clean: String = line.strip_edges()
	if not clean.contains("|") or clean.is_empty():
		return PackedStringArray()
	var cells: PackedStringArray = PackedStringArray()
	var part: String = ""
	var math_mode: bool = false
	var code_mode: bool = false
	var bracket_math: bool = false
	var i: int = 0
	while i < clean.length():
		var ch: String = clean.substr(i, 1)
		var pair: String = clean.substr(i, 2)
		if pair == "\\|" and not math_mode and not bracket_math:
			part += "|"
			i += 2
			continue
		if ch == "\\" and i + 1 < clean.length():
			if not code_mode and pair in ["\\(", "\\["]:
				bracket_math = true
			elif not code_mode and pair in ["\\)", "\\]"]:
				bracket_math = false
			part += pair
			i += 2
			continue
		if ch == "`" and not math_mode and not bracket_math:
			code_mode = not code_mode
		elif ch == "$" and not code_mode and not bracket_math:
			math_mode = not math_mode
		elif ch == "|" and not math_mode and not code_mode and not bracket_math:
			cells.append(part.strip_edges())
			part = ""
			i += 1
			continue
		part += ch
		i += 1
	cells.append(part.strip_edges())
	if clean.begins_with("|") and not cells.is_empty():
		cells.remove_at(0)
	if clean.ends_with("|") and not cells.is_empty() and cells[-1].is_empty():
		cells.remove_at(cells.size() - 1)
	return cells if cells.size() > 1 else PackedStringArray()

static func _is_rule(row: PackedStringArray) -> bool:
	var pattern: RegEx = RegEx.new()
	pattern.compile("^:?-{3,}:?$")
	for cell: String in row:
		if pattern.search(cell) == null:
			return false
	return not row.is_empty()

func is_table() -> bool:
	return blocks.size() == 1 and blocks[0].kind == &"table"

func has_table() -> bool:
	for block: Block in blocks:
		if block.kind == &"table":
			return true
	return false

func math_segments() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for block: Block in blocks:
		if block.kind == &"table":
			for row: PackedStringArray in block.rows:
				for cell: String in row:
					result.append_array(NotLightRichMarkup.cell_segments(cell))
		else:
			result.append_array(block.segments)
	return result

static func markdown_table(rows: Array[PackedStringArray], alignment: PackedInt32Array = PackedInt32Array()) -> String:
	if rows.is_empty() or rows[0].size() < 2 or rows[0].size() > MAX_COLUMNS or rows.size() > MAX_ROWS or rows.size() * rows[0].size() > MAX_CELLS:
		return ""
	var result: PackedStringArray = PackedStringArray()
	for index: int in range(rows.size()):
		var row: PackedStringArray = rows[index]
		if row.size() != rows[0].size():
			return ""
		var escaped: PackedStringArray = PackedStringArray()
		for cell: String in row:
			if cell.contains("\n") or cell.contains("\r"):
				return ""
			# Keep math pipes intact; escaping plain pipes is safe outside math.
			var pieces: Array[Dictionary] = NotLightRichMarkup.segments(cell.replace("\n", " "))
			var value: String = ""
			for piece: Dictionary in pieces:
				value += str(piece.get("raw", piece["content"])) if piece["kind"] != &"text" else str(piece["content"]).replace("|", "\\|")
			escaped.append(value)
		result.append("| " + " | ".join(escaped) + " |")
		if index == 0:
			var rule: PackedStringArray = PackedStringArray()
			for col: int in range(row.size()):
				var a: int = alignment[col] if col < alignment.size() else -1
				rule.append(":---:" if a == 1 else ("---:" if a == 2 else (":---" if a == 0 else "---")))
			result.append("| " + " | ".join(rule) + " |")
	return "\n".join(result)

static func state_for(value: String, widths: PackedFloat32Array = PackedFloat32Array(), heights: PackedFloat32Array = PackedFloat32Array()) -> Dictionary:
	return {"version": VERSION, "source": value, "column_widths": Array(widths), "row_heights": Array(heights)}

static func dimensions(raw: Variant, count: int, maximum: float) -> PackedFloat32Array:
	var values: PackedFloat32Array = PackedFloat32Array()
	values.resize(count)
	if raw is Array or raw is PackedFloat32Array:
		for i: int in range(mini(count, raw.size())):
			if raw[i] is int or raw[i] is float:
				var value: float = float(raw[i])
				if is_finite(value) and value > 0.0:
					values[i] = clampf(value, 40.0, maximum)
	return values

func apply_dimensions(state: Dictionary) -> void:
	if is_table():
		var raw: Variant = state.get("column_widths", [])
		var count: int = blocks[0].rows[0].size()
		# Older AI-authored boards accidentally used fractions rather than pixels.
		# Treat a complete positive unit-sum vector as relative widths; preserve
		# explicit pixel widths and zero (auto) in every other case.
		if raw is Array and raw.size() == count:
			var total: float = 0.0
			var fractional: bool = true
			for value: Variant in raw:
				if not (value is float or value is int) or not is_finite(float(value)) or float(value) <= 0.0 or float(value) > 1.0:
					fractional = false
					break
				total += float(value)
			if fractional and absf(total - 1.0) < 0.001:
				var pixels: Array = []
				for value: Variant in raw:
					pixels.append(float(value) * 604.0)
				raw = pixels
		column_widths = dimensions(raw, count, 1200.0)
		row_heights = dimensions(state.get("row_heights", []), blocks[0].rows.size(), 1200.0)

static func source_from_state(state: Dictionary) -> String:
	if state.get("version", 0) != VERSION or state.get("source") is not String:
		return ""
	return str(state["source"]) if str(state["source"]).length() <= MAX_SOURCE else ""


func presentation_segments(styled: bool = true) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for block: Block in blocks:
		if block.kind == &"table":
			result.append({"kind": &"table", "content": block.source})
		else:
			result.append_array(NotLightRichMarkup.styled_segments(block.segments) if styled else block.segments)
	return result


# Only explicit local image references are interpreted; code and math stay opaque.
static func image_token(asset_id: String) -> String:
	var valid: RegEx = RegEx.new()
	valid.compile("^[A-Za-z0-9_-]{1,80}$")
	return "![image](notlight://asset/%s)" % asset_id if valid.search(asset_id) != null else ""

static func asset_references(value: String) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	if not value.contains("notlight://asset/"):
		return result
	for piece: Dictionary in NotLightRichMarkup.segments(value):
		if piece["kind"] == &"image" and not result.has(str(piece["content"])):
			result.append(str(piece["content"]))
	return result

static func remap_image_references(value: String, asset_map: Dictionary) -> String:
	if not value.contains("notlight://asset/") or asset_references(value).is_empty():
		return value
	var result: String = ""
	for piece: Dictionary in NotLightRichMarkup.segments(value):
		var raw: String = str(piece.get("raw", piece["content"]))
		if piece["kind"] == &"image":
			var id: String = str(piece["content"])
			var next_id: String = str(asset_map.get(id, id))
			if not image_token(next_id).is_empty():
				raw = "![%s](notlight://asset/%s)" % [str(piece.get("alt", "image")), next_id]
		result += raw
	return result
