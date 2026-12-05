# SPDX-License-Identifier: GPL-3.0-or-later
class_name LatexSourceEditing
extends RefCounted

## Shared, selection-aware insertion for every LaTeX editing surface.
## Keeping this policy outside UI panels guarantees identical cursor and
## selection behaviour in the Formula Editor and handwriting workspace.
static func insert_reference_entry(edit: TextEdit, entry_id: StringName) -> bool:
	if edit == null:
		return false
	var entry: LatexReferenceEntry = LatexReferenceCatalog.by_id(entry_id)
	if entry == null:
		return false
	var start_offset: int = _offset_for_line_column(edit.text, edit.get_caret_line(), edit.get_caret_column())
	var end_offset: int = start_offset
	var selected_text: String = ""
	if edit.has_selection():
		start_offset = _offset_for_line_column(edit.text, edit.get_selection_from_line(), edit.get_selection_from_column())
		end_offset = _offset_for_line_column(edit.text, edit.get_selection_to_line(), edit.get_selection_to_column())
		if end_offset < start_offset:
			var swap_offset: int = start_offset
			start_offset = end_offset
			end_offset = swap_offset
		selected_text = edit.text.substr(start_offset, end_offset - start_offset)
	var plan: LatexInsertionPlan = entry.insertion_plan(selected_text)
	var source: String = edit.text
	edit.text = source.substr(0, start_offset) + plan.text + source.substr(end_offset)
	_set_caret_offset(edit, start_offset + plan.caret_offset)
	return true


static func _offset_for_line_column(source: String, line: int, column: int) -> int:
	var lines: PackedStringArray = source.split("\n", true)
	if lines.is_empty():
		return 0
	var safe_line: int = clampi(line, 0, lines.size() - 1)
	var offset: int = 0
	for index: int in range(safe_line):
		offset += lines[index].length() + 1
	return mini(source.length(), offset + clampi(column, 0, lines[safe_line].length()))


static func _set_caret_offset(edit: TextEdit, offset: int) -> void:
	var safe_offset: int = clampi(offset, 0, edit.text.length())
	var prefix: String = edit.text.substr(0, safe_offset)
	var lines: PackedStringArray = prefix.split("\n", true)
	var line: int = maxi(0, lines.size() - 1)
	var column: int = lines[line].length() if not lines.is_empty() else 0
	edit.deselect()
	edit.set_caret_line(line)
	edit.set_caret_column(column)
