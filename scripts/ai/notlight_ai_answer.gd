# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightAiAnswer
extends RefCounted

# Convert a normal answer without another LLM request. Use the same scanner
# as the chat, with conservative standalone math detection. Code stays opaque.
static func to_plan(answer: String, require_math: bool = true) -> NotLightContentPlan:
	if answer.strip_edges().is_empty() or answer.length() > NotLightContentPlan.MAX_LOCAL_TOTAL_CHARS:
		return null
	var plan: NotLightContentPlan = NotLightContentPlan.new()
	var pending: String = ""
	var math_count: int = 0
	for segment: Dictionary in _presentation_segments(answer):
		var content: String = str(segment["content"])
		if segment["kind"] == &"table":
			if not _append_text(plan, pending):
				return null
			pending = ""
			plan.items.append(NotLightContentItem.new(&"table", content))
			if plan.items.size() > NotLightContentPlan.MAX_LOCAL_ITEMS:
				return null
			if has_math(content):
				math_count += 1
		elif segment["kind"] in [&"image", &"graph"]:
			pending += str(segment.get("raw", content))
		elif segment["kind"] == &"code":
			pending += content
		elif segment["kind"] == &"formula":
			var latex: String = content
			# Keep a single inline variable/number in its surrounding sentence.
			if bool(segment.get("inline", false)) and (latex.length() == 1 or latex.is_valid_float()):
				pending += latex
				continue
			if not _append_text(plan, pending):
				return null
			pending = ""
			plan.items.append(NotLightContentItem.new(&"formula", latex))
			math_count += 1
			if plan.items.size() > NotLightContentPlan.MAX_LOCAL_ITEMS:
				return null
		else:
			pending += content
	if not _append_text(plan, pending) or (require_math and math_count == 0) or plan.items.is_empty():
		return null
	return plan


static func _append_text(plan: NotLightContentPlan, value: String) -> bool:
	var remaining: String = value.strip_edges()
	while not remaining.is_empty():
		if plan.items.size() >= NotLightContentPlan.MAX_LOCAL_ITEMS:
			return false
		var count: int = mini(remaining.length(), NotLightContentPlan.MAX_ITEM_CHARS)
		if count < remaining.length():
			var boundary: int = remaining.rfind("\n", count - 1)
			if boundary < int(float(count) * 0.55):
				boundary = remaining.rfind(" ", count - 1)
			if boundary >= int(float(count) * 0.55):
				count = boundary + 1
		var piece: String = remaining.left(count).strip_edges()
		if not piece.is_empty():
			plan.items.append(NotLightContentItem.new(&"text", piece))
		remaining = remaining.substr(count).lstrip(" \n\r\t")
	return true


static func formulas_only(answer: String) -> NotLightContentPlan:
	return NotLightContentTransformations.extract(answer, NotLightContentTransformations.FORMULAS, true, false)


static func has_math(answer: String) -> bool:
	for segment: Dictionary in _math_segments(answer):
		if segment["kind"] != &"formula":
			continue
		var latex: String = str(segment["content"])
		if not bool(segment.get("inline", false)) or (latex.length() > 1 and not latex.is_valid_float()):
			return true
	return false


static func _presentation_segments(answer: String) -> Array[Dictionary]:
	var doc: NotLightRichContent = NotLightRichContent.from_source(answer)
	return doc.presentation_segments(false) if doc != null else NotLightAiMarkup.segments(answer)

static func _math_segments(answer: String) -> Array[Dictionary]:
	var doc: NotLightRichContent = NotLightRichContent.from_source(answer)
	return doc.math_segments() if doc != null else NotLightAiMarkup.segments(answer)

static func document_plan(answer: String) -> NotLightContentPlan:
	var doc: NotLightRichContent = NotLightRichContent.from_source(answer)
	if doc == null:
		return null
	var plan: NotLightContentPlan = NotLightContentPlan.new()
	plan.items.append(NotLightContentItem.new(&"table" if doc.is_table() else &"document", doc.source))
	return plan

static func tables_only(answer: String) -> NotLightContentPlan:
	return NotLightContentTransformations.extract(answer, NotLightContentTransformations.TABLES)
