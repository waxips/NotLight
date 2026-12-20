# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightContentItem
extends RefCounted

var kind: StringName
var content: String
var bounds: Rect2
var background: Color = Color.TRANSPARENT
var foreground: Color = TextBlockStore.COLOR_TEXT
var literal: bool = false
var dimensions: Dictionary = {}
var rendered_text: String = ""
var style_runs: Array[Dictionary] = []


func _init(item_kind: StringName, item_content: String) -> void:
	kind = item_kind
	content = item_content
	rendered_text = item_content


func prepare_presentation(card: bool) -> void:
	foreground = NotLightTheme.semantic_color("text")
	background = Color.TRANSPARENT
	if kind != &"text":
		return
	if literal:
		rendered_text = content
		style_runs.clear()
		return
	if card:
		background = NotLightTheme.semantic_color("accent_soft").lerp(NotLightTheme.semantic_color("surface"), 0.30)
	var record: Dictionary = NotLightRichMarkup.board_record(content)
	rendered_text = str(record.get("text", content))
	style_runs.assign(record.get("style_runs", []))
	if rendered_text.strip_edges().is_empty():
		rendered_text = content
		style_runs.clear()


func text_record() -> Dictionary:
	return {"text": rendered_text, "font_size": TextBlockStore.DEFAULT_FONT_SIZE, "font_family": TextBlockStore.DEFAULT_FONT_FAMILY, "layout_mode": TextBlockStore.LAYOUT_FIXED_WIDTH, "background_color": background.to_html(true), "paragraphs": [], "style_runs": style_runs, "base_style_flags": 0}
