# SPDX-License-Identifier: GPL-3.0-or-later
class_name SchoolMathLatexRenderNormalizer
extends RefCounted

## Presentation-only canonicalization for simultaneous school-math systems.
##
## Math semantics are owned by Math Contract, not by this class.  This helper
## only recognizes a bounded set of common TeX spellings for a system and turns
## them into MiTeX's native `cases` environment. The brace is therefore a real
## mathematical delimiter produced by the pinned MiTeX/Typst stack; NotLight does
## not draw, stretch or post-process a replacement SVG path. `cases` also avoids
## relying on a synthetic `\left\{ ... \right.` pair for simultaneous systems.

const _SYSTEM_ENVIRONMENTS: Array[String] = ["aligned", "aligned*", "array", "cases"]
const _LEFT_SYSTEM_BRACE: String = "\\left\\{"
const _RIGHT_INVISIBLE_DELIMITER: String = "\\right."
const _RIGHT_BARE_DELIMITER: String = "\\right"
const _RELATION_MARKERS: Array[String] = ["\\leqslant", "\\geqslant", "\\leq", "\\geq", "\\neq", "\\ne", "\\notin", "\\in", "<=", ">=", "!=", "=", "<", ">"]


static func render_plan(source: String) -> Dictionary:
	var normalized: String = FormulaStore.normalize_source(source).strip_edges()
	if normalized.is_empty():
		return {"source": source, "system_rows": 0}
	var has_outer_brace: bool = normalized.begins_with(_LEFT_SYSTEM_BRACE)
	var body_source: String = normalized.substr(_LEFT_SYSTEM_BRACE.length()).strip_edges() if has_outer_brace else normalized
	for environment: String in _SYSTEM_ENVIRONMENTS:
		var begin_prefix: String = "\\begin{%s}" % environment
		if not body_source.begins_with(begin_prefix):
			continue
		# `cases` has system semantics by itself only when every row is a relation.
		# aligned/array need the explicit leading system brace; otherwise they may be
		# a derivation/table and must render byte-for-byte as authored.
		if environment != "cases" and not has_outer_brace:
			continue
		var body_start: int = begin_prefix.length()
		if environment == "array":
			body_start = _skip_array_column_spec(body_source, body_start)
			if body_start < 0:
				return {"source": source, "system_rows": 0}
		var end_marker: String = "\\end{%s}" % environment
		var end_index: int = body_source.rfind(end_marker)
		if end_index < body_start:
			return {"source": source, "system_rows": 0}
		var tail: String = body_source.substr(end_index + end_marker.length()).strip_edges()
		if has_outer_brace and not _accepted_system_tail(tail):
			return {"source": source, "system_rows": 0}
		if not has_outer_brace and not tail.is_empty():
			return {"source": source, "system_rows": 0}
		var body: String = body_source.substr(body_start, end_index - body_start).strip_edges()
		if body.is_empty() or body.contains("\\begin{") or body.contains("\\end{"):
			return {"source": source, "system_rows": 0}
		var rows: Dictionary = _normalize_system_rows(body)
		var row_count: int = int(rows.get("count", 0))
		var row_source: String = str(rows.get("source", ""))
		if row_count < 2 or row_source.is_empty():
			return {"source": source, "system_rows": 0}
		return {
			"source": "\\begin{cases}%s\\end{cases}" % row_source,
			"system_rows": row_count,
		}
	return {"source": source, "system_rows": 0}


static func normalize_for_renderer(source: String) -> String:
	return str(render_plan(source).get("source", source))


static func system_row_count(source: String) -> int:
	return int(render_plan(source).get("system_rows", 0))


static func _accepted_system_tail(tail: String) -> bool:
	# OCR/editor text occasionally omits the invisible delimiter dot and leaves a
	# bare `\right`.  Once an explicit left brace + recognized system environment
	# is present, that token carries no school-math semantics; accept it only as a
	# presentation typo.  Anything visibly closing the system remains untouched.
	return tail.is_empty() or tail == _RIGHT_INVISIBLE_DELIMITER or tail == _RIGHT_BARE_DELIMITER


static func _skip_array_column_spec(source: String, cursor: int) -> int:
	var next: int = cursor
	while next < source.length() and source.substr(next, 1) in [" ", "\t", "\r", "\n"]:
		next += 1
	if next >= source.length() or source.substr(next, 1) != "{":
		return -1
	var end_index: int = _find_group_end(source, next)
	return end_index + 1 if end_index >= 0 else -1


static func _normalize_system_rows(body: String) -> Dictionary:
	var rows: PackedStringArray = body.split("\\\\", true)
	var normalized_rows: PackedStringArray = PackedStringArray()
	for raw_row: String in rows:
		var row: String = raw_row.strip_edges()
		if row.is_empty():
			continue
		# Ignore presentation-only row spacing such as `\\[4pt]`.
		if row.begins_with("["):
			var closing: int = row.find("]")
			if closing >= 0:
				row = row.substr(closing + 1).strip_edges()
		if row.is_empty():
			continue
		var normalized_row: String = _normalize_system_row(row)
		if normalized_row.is_empty():
			return {}
		normalized_rows.append(normalized_row)
	if normalized_rows.size() < 2:
		return {}
	return {"source": " \\\\ ".join(normalized_rows), "count": normalized_rows.size()}


static func _normalize_system_row(row: String) -> String:
	var first_alignment: int = row.find("&")
	if first_alignment >= 0:
		var left: String = row.substr(0, first_alignment).strip_edges()
		var right: String = row.substr(first_alignment + 1).replace("&", "").strip_edges()
		if left.is_empty() or right.is_empty() or not _begins_with_relation(right):
			# `cases` is also used for piecewise functions (`x & x>0`). It is not a
			# simultaneous system unless the alignment column begins with a relation.
			return ""
		return "%s & %s" % [left, right]
	return _insert_relation_alignment(row)


static func _begins_with_relation(text: String) -> bool:
	var value: String = text.strip_edges()
	for marker: String in _RELATION_MARKERS:
		if value.begins_with(marker):
			return true
	return false


static func _insert_relation_alignment(row: String) -> String:
	for marker: String in _RELATION_MARKERS:
		var index: int = row.find(marker)
		if index > 0:
			return "%s & %s" % [row.substr(0, index).strip_edges(), row.substr(index).strip_edges()]
	return ""


static func _find_group_end(source: String, open_index: int) -> int:
	var depth: int = 0
	for index: int in range(open_index, source.length()):
		var ch: String = source.substr(index, 1)
		if ch == "{":
			depth += 1
		elif ch == "}":
			depth -= 1
			if depth == 0:
				return index
	return -1
