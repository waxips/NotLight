# SPDX-License-Identifier: GPL-3.0-or-later
class_name NoteWorkspaceViewMemory
extends RefCounted

# Transient presentation state for a note inside a workspace. Durable note data
# stays in NoteRepository; Board NotePortal persistence stays in NotePortalStore.
# This object only preserves reading/editing position while the workspace lives.

var _state_by_note_id: Dictionary = {}


func capture(note_id: String, preview: NotePreviewEditor, source: CodeEdit) -> void:
	var clean_id: String = note_id.strip_edges()
	if clean_id.is_empty():
		return
	var state: Dictionary = {}
	if preview != null:
		state["preview_scroll"] = preview.scroll_vertical
	if source != null:
		state["source_line"] = source.get_caret_line()
		state["source_column"] = source.get_caret_column()
		state["source_scroll"] = source.scroll_vertical
	_state_by_note_id[clean_id] = state


func restore(note_id: String, preview: NotePreviewEditor, source: CodeEdit) -> void:
	var clean_id: String = note_id.strip_edges()
	if clean_id.is_empty() or not _state_by_note_id.has(clean_id):
		return
	var state: Dictionary = _state_by_note_id[clean_id] as Dictionary
	if preview != null:
		preview.request_scroll_restore(maxi(0, int(state.get("preview_scroll", 0))))
	if source == null:
		return
	var line_count: int = maxi(1, source.get_line_count())
	var line: int = clampi(int(state.get("source_line", 0)), 0, line_count - 1)
	var column: int = clampi(int(state.get("source_column", 0)), 0, source.get_line(line).length())
	source.set_caret_line(line)
	source.set_caret_column(column)
	source.scroll_vertical = maxf(0.0, float(state.get("source_scroll", 0.0)))


func retain(valid_note_ids: PackedStringArray) -> void:
	var valid: Dictionary = {}
	for note_id: String in valid_note_ids:
		valid[note_id] = true
	for raw_note_id: Variant in _state_by_note_id.keys():
		if not valid.has(str(raw_note_id)):
			_state_by_note_id.erase(raw_note_id)
