# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightAiPlan
extends RefCounted

const MAX_ITEMS: int = 12
const MAX_TOTAL_CHARS: int = 9000
const PROTOCOL: String = "notlight.board.create.v1"
const PLAN_INSTRUCTION: String = "Return ONLY a JSON object with exactly these keys: {\"protocol\":\"notlight.board.create.v1\",\"objects\":[{\"type\":\"text\",\"content\":\"Explanation\"},{\"type\":\"formula\",\"content\":\"x^2=4\"}],\"links\":[[0,1]]}. Objects are ordered top-to-bottom. Links use zero-based indices of NEW objects only. Use plain text or LaTeX (escape backslashes in JSON). No Markdown fences, no code, no file paths, no existing object edits. Max 12 objects, 20 links, 1800 characters per object. At least one object. Keep content in the user's language."

static func parse(raw: String, local_edit: bool = false) -> NotLightContentPlan:
	if raw.length() > (160000 if local_edit else 48000):
		return null
	var clean: String = raw.strip_edges()
	# Accept one complete fenced JSON block, never extract arbitrary substrings.
	if clean.begins_with("```json\n") and clean.ends_with("```"):
		clean = clean.substr(8, clean.length() - 11).strip_edges()
	elif clean.begins_with("```\n") and clean.ends_with("```"):
		clean = clean.substr(4, clean.length() - 7).strip_edges()
	var parsed: Variant = JSON.parse_string(clean)
	if parsed is not Dictionary or parsed.size() != 3 or parsed.get("protocol") != PROTOCOL:
		return null
	var objects: Variant = parsed.get("objects")
	var edges: Variant = parsed.get("links")
	if objects is not Array or edges is not Array or objects.is_empty() or objects.size() > (NotLightContentPlan.MAX_LOCAL_ITEMS if local_edit else MAX_ITEMS) or edges.size() > NotLightContentPlan.MAX_LINKS:
		return null
	var plan: NotLightContentPlan = NotLightContentPlan.new()
	var used: int = 0
	for entry: Variant in objects:
		if entry is not Dictionary or entry.size() != 2:
			return null
		var kind: Variant = entry.get("type")
		var content: Variant = entry.get("content")
		if kind not in ["text", "formula", "document", "table"] or content is not String or content.strip_edges().is_empty():
			return null
		if not local_edit and kind not in ["text", "formula"]:
			return null
		var rich: bool = kind in ["document", "table"]
		if content.length() > (NotLightContentPlan.MAX_LOCAL_TOTAL_CHARS if rich and local_edit else NotLightContentPlan.MAX_ITEM_CHARS):
			return null
		if rich:
			var document: NotLightRichContent = NotLightRichContent.from_source(content)
			if document == null or (kind == "table" and not document.is_table()):
				return null
		if kind == "formula" and content.length() > NotLightContentPlan.MAX_ITEM_CHARS:
			return null
		used += content.length()
		if used > (NotLightContentPlan.MAX_LOCAL_TOTAL_CHARS if local_edit else MAX_TOTAL_CHARS):
			return null
		plan.items.append(NotLightContentItem.new(StringName(kind), content))
	var seen: Dictionary = {}
	for edge: Variant in edges:
		if edge is not Array or edge.size() != 2 or not _valid_index(edge[0], plan.items.size()) or not _valid_index(edge[1], plan.items.size()):
			return null
		var pair: Vector2i = Vector2i(int(edge[0]), int(edge[1]))
		if pair.x == pair.y or seen.has(pair):
			return null
		seen[pair] = true
		plan.links.append(pair)
	return plan


static func _valid_index(value: Variant, count: int) -> bool:
	if value is not int and value is not float:
		return false
	var number: float = float(value)
	return is_finite(number) and number >= 0.0 and number < float(count) and floorf(number) == number

