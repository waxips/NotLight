# SPDX-License-Identifier: GPL-3.0-or-later
class_name InteractionContext
extends RefCounted

enum Surface {
	HUB_BOARDS,
	HUB_LIBRARY,
	HUB_MODULES,
	BOARD,
	SETTINGS,
	RESOURCE_PREVIEW,
	SPATIAL_LIBRARY,
	NOTES,
	NOTES_NOTE_TARGET,
	NOTES_TABS,
	RESOURCE_GRAPH,
	BOARD_LIBRARY,
	BOARD_MODULES,
	NOTES_GRAPH,
	FORMULA_COMPUTE_RESULT,
	FORMULA_EDITOR,
	FORMULA_REFERENCE,
	FORMULA_PASTE_DECISION,
	HANDWRITING,
	FEED,
	EXTRACT_EDITOR,
}

var surface: Surface = Surface.HUB_BOARDS
var screen_position: Vector2 = Vector2.ZERO
var world_position: Vector2 = Vector2.ZERO
var board_id: String = ""
var selected_resource_id: String = ""
var selected_resource_hash: String = ""
var selected_resource_kind: int = AssetKinds.OTHER
var resource_preview_can_playback: bool = false
var resource_preview_can_repeat: bool = false
var resource_preview_repeat_enabled: bool = false
var resource_preview_can_previous: bool = false
var resource_preview_can_next: bool = false
var resource_preview_can_previous_resource: bool = false
var resource_preview_can_next_resource: bool = false
var selected_module_id: String = ""
var selected_note_id: String = ""
var notes_tab_count: int = 0
var notes_graph_active: bool = false
var graph_local_scope_active: bool = false
var graph_local_hops: int = 0
var spatial_filter_kind: int = AssetKinds.ANY
var selected_folder_id: String = ""
var spatial_can_go_up: bool = false
var spatial_origin_active: bool = false
var cursor_navigation_enabled: bool = false
var can_add_selected_resource_to_board: bool = false
var context_history_can_undo: bool = false
var context_history_can_redo: bool = false
var settings_page: int = 0
var recent_board_ids: PackedStringArray = PackedStringArray()
var recent_board_names: PackedStringArray = PackedStringArray()
var selected_entity_ids: PackedInt64Array = PackedInt64Array()
var primary_entity_id: int = 0
var primary_entity_type: StringName = &""
var board_selection_can_spatial_move: bool = false
var board_selection_all_strokes: bool = false
var board_selection_math_ink: bool = false
var formula_reference_entry_id: StringName = &""
var formula_compute_has_result: bool = false
var formula_compute_can_place: bool = false
var formula_compute_can_replace: bool = false
var formula_compute_busy: bool = false
var formula_reference_spatial_mode: bool = false
var formula_has_semantic_math: bool = false
var formula_can_solve: bool = false
var formula_can_evaluate: bool = false
var board_media_player_active: bool = false
var board_media_repeat_enabled: bool = false
var board_media_duration: float = 0.0
var board_media_position: float = 0.0
var board_media_volume: float = 0.0
var board_media_expanded: bool = false
var board_pdf_page_index: int = 0
var board_pdf_page_count: int = 0
var handwriting_has_ink: bool = false
var handwriting_has_latex: bool = false
var handwriting_busy: bool = false
var handwriting_has_source_strokes: bool = false
var handwriting_replace_source: bool = false
var feed_resource_liked: bool = false
var feed_playing: bool = false
var feed_can_navigate: bool = false
var feed_duration: float = 0.0
var feed_position: float = 0.0
var video_extract_available: bool = false
var extract_mode: int = 0
var extract_can_execute: bool = false
var extract_preview_playing: bool = false
var extract_has_result: bool = false
var extract_can_place_result: bool = false


func duplicate_snapshot() -> InteractionContext:
	var result: InteractionContext = InteractionContext.new()
	result.surface = surface
	result.screen_position = screen_position
	result.world_position = world_position
	result.board_id = board_id
	result.selected_resource_id = selected_resource_id
	result.selected_resource_hash = selected_resource_hash
	result.selected_resource_kind = selected_resource_kind
	result.resource_preview_can_playback = resource_preview_can_playback
	result.resource_preview_can_repeat = resource_preview_can_repeat
	result.resource_preview_repeat_enabled = resource_preview_repeat_enabled
	result.resource_preview_can_previous = resource_preview_can_previous
	result.resource_preview_can_next = resource_preview_can_next
	result.resource_preview_can_previous_resource = resource_preview_can_previous_resource
	result.resource_preview_can_next_resource = resource_preview_can_next_resource
	result.selected_module_id = selected_module_id
	result.selected_note_id = selected_note_id
	result.notes_tab_count = notes_tab_count
	result.notes_graph_active = notes_graph_active
	result.graph_local_scope_active = graph_local_scope_active
	result.graph_local_hops = graph_local_hops
	result.spatial_filter_kind = spatial_filter_kind
	result.selected_folder_id = selected_folder_id
	result.spatial_can_go_up = spatial_can_go_up
	result.spatial_origin_active = spatial_origin_active
	result.cursor_navigation_enabled = cursor_navigation_enabled
	result.can_add_selected_resource_to_board = can_add_selected_resource_to_board
	result.context_history_can_undo = context_history_can_undo
	result.context_history_can_redo = context_history_can_redo
	result.settings_page = settings_page
	result.recent_board_ids = recent_board_ids.duplicate()
	result.recent_board_names = recent_board_names.duplicate()
	result.selected_entity_ids = selected_entity_ids.duplicate()
	result.primary_entity_id = primary_entity_id
	result.primary_entity_type = primary_entity_type
	result.board_selection_can_spatial_move = board_selection_can_spatial_move
	result.board_selection_all_strokes = board_selection_all_strokes
	result.board_selection_math_ink = board_selection_math_ink
	result.formula_reference_entry_id = formula_reference_entry_id
	result.formula_compute_has_result = formula_compute_has_result
	result.formula_compute_can_place = formula_compute_can_place
	result.formula_compute_can_replace = formula_compute_can_replace
	result.formula_compute_busy = formula_compute_busy
	result.formula_reference_spatial_mode = formula_reference_spatial_mode
	result.formula_has_semantic_math = formula_has_semantic_math
	result.formula_can_solve = formula_can_solve
	result.formula_can_evaluate = formula_can_evaluate
	result.board_media_player_active = board_media_player_active
	result.board_media_repeat_enabled = board_media_repeat_enabled
	result.board_media_duration = board_media_duration
	result.board_media_position = board_media_position
	result.board_media_volume = board_media_volume
	result.board_media_expanded = board_media_expanded
	result.board_pdf_page_index = board_pdf_page_index
	result.board_pdf_page_count = board_pdf_page_count
	result.handwriting_has_ink = handwriting_has_ink
	result.handwriting_has_latex = handwriting_has_latex
	result.handwriting_busy = handwriting_busy
	result.handwriting_has_source_strokes = handwriting_has_source_strokes
	result.handwriting_replace_source = handwriting_replace_source
	result.feed_resource_liked = feed_resource_liked
	result.feed_playing = feed_playing
	result.feed_can_navigate = feed_can_navigate
	result.feed_duration = feed_duration
	result.feed_position = feed_position
	result.video_extract_available = video_extract_available
	result.extract_mode = extract_mode
	result.extract_can_execute = extract_can_execute
	result.extract_preview_playing = extract_preview_playing
	result.extract_has_result = extract_has_result
	result.extract_can_place_result = extract_can_place_result
	return result
