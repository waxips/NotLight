# SPDX-License-Identifier: GPL-3.0-or-later
class_name LatexReferenceEntry
extends RefCounted

const CARET_MARKER: String = "{{caret}}"
const SELECTION_MARKER: String = "{{selection}}"

var entry_id: StringName = &""
var label_key: String = ""
var syntax: String = ""
var preview_latex: String = ""
var empty_template: String = ""
var selection_template: String = ""


static func make(
	id_value: StringName,
	label: String,
	syntax_value: String,
	preview: String,
	empty_value: String,
	selection_value: String
) -> LatexReferenceEntry:
	var entry: LatexReferenceEntry = LatexReferenceEntry.new()
	entry.entry_id = id_value
	entry.label_key = label
	entry.syntax = syntax_value
	entry.preview_latex = preview
	entry.empty_template = empty_value
	entry.selection_template = selection_value
	return entry


func insertion_plan(selection: String) -> LatexInsertionPlan:
	var template: String = selection_template if not selection.is_empty() else empty_template
	template = template.replace(SELECTION_MARKER, selection)
	var marker_index: int = template.find(CARET_MARKER)
	if marker_index < 0:
		marker_index = template.length()
	return LatexInsertionPlan.make(template.replace(CARET_MARKER, ""), marker_index)
