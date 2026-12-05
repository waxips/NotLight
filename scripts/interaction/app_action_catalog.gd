# SPDX-License-Identifier: GPL-3.0-or-later
class_name AppActionCatalog
extends RefCounted

# Pie layout/presentation is data-driven under res://config/pie. The catalog is
# intentionally only the typed resolver between editable definitions and the
# current InteractionContext. What an action *does* is owned by typed handlers
# behind AppActionRouter; the catalog never executes domain logic.

static var _repository: PieDefinitionRepository


static func actions_for_context(context: InteractionContext) -> Array[AppActionDefinition]:
	var result: Array[AppActionDefinition] = []
	if context == null:
		return result
	var repository: PieDefinitionRepository = _definitions()
	if repository == null or not repository.is_loaded():
		return result
	var context_spec: PieContextSpec = repository.context_spec(_surface_key(context.surface))
	if context_spec == null:
		return result
	for entry: PieContextEntry in context_spec.entries:
		var definition: AppActionDefinition = _resolve_action(repository, entry.action_id, context, entry.slot, 0)
		if definition != null:
			result.append(definition)
	return result


static func reload_definitions() -> bool:
	var candidate: PieDefinitionRepository = PieDefinitionRepository.new()
	var loaded: bool = candidate.load_definitions()
	# Hot-reload/debug experiments must never discard a previously valid control
	# language because of one malformed edit. Initial startup still fails closed.
	if loaded or _repository == null:
		_repository = candidate
	return loaded


static func definition_errors() -> PackedStringArray:
	var repository: PieDefinitionRepository = _definitions()
	return repository.errors() if repository != null else PackedStringArray()


static func _definitions() -> PieDefinitionRepository:
	if _repository == null:
		reload_definitions()
	return _repository


static func _resolve_action(
	repository: PieDefinitionRepository,
	action_id: StringName,
	context: InteractionContext,
	slot: int,
	depth: int
) -> AppActionDefinition:
	if depth > 1:
		return null
	var spec: PieActionSpec = repository.action_spec(action_id)
	if spec == null or not _is_available(spec.availability_rule, context):
		return null
	var result: AppActionDefinition = AppActionDefinition.make(
		spec.action_id,
		spec.label_key,
		clampi(slot, 0, 7),
		spec.icon_path,
		spec.destructive
	)
	_apply_label_policy(result, spec.label_policy, context)
	if spec.dynamic_children == PieActionSpec.DynamicChildren.RECENT_BOARDS:
		result.children = _recent_board_children(repository, context)
	elif spec.dynamic_children == PieActionSpec.DynamicChildren.BOARD_SELECTION_CONTEXT:
		result.children = _board_selection_context_children(repository, context, depth)
	elif spec.dynamic_children == PieActionSpec.DynamicChildren.BOARD_CONTEXT_TOOLS:
		result.children = _board_context_tool_children(repository, context, depth)
	else:
		for child_id: StringName in spec.child_action_ids:
			var child: AppActionDefinition = _resolve_action(repository, child_id, context, 0, depth + 1)
			if child != null:
				result.children.append(child)
	if spec.has_children():
		if result.children.is_empty():
			return null
		result.submenu_style = spec.submenu_style
	return result


static func _recent_board_children(repository: PieDefinitionRepository, context: InteractionContext) -> Array[AppActionDefinition]:
	var result: Array[AppActionDefinition] = []
	var board_action: PieActionSpec = repository.action_spec(AppActionId.HUB_OPEN_BOARD)
	if board_action == null:
		return result
	var count: int = mini(context.recent_board_ids.size(), context.recent_board_names.size())
	for index: int in range(mini(count, AppSettingsStore.MAX_RECENT_BOARDS)):
		var board_id: String = context.recent_board_ids[index].strip_edges()
		if board_id.is_empty():
			continue
		var display_name: String = context.recent_board_names[index].strip_edges()
		if display_name.is_empty():
			display_name = board_id
		var child: AppActionDefinition = AppActionDefinition.make_dynamic(
			board_action.action_id,
			display_name,
			0,
			board_id,
			board_action.icon_path
		)
		result.append(child)
	return result


static func _apply_label_policy(definition: AppActionDefinition, policy: PieActionSpec.LabelPolicy, context: InteractionContext) -> void:
	if definition == null:
		return
	if policy == PieActionSpec.LabelPolicy.BOARD_SELECTION_COPY:
		definition.label_key = _board_selection_copy_label_key(context)
	elif policy == PieActionSpec.LabelPolicy.BOARD_SELECTION_CONTEXT:
		definition.label_key = "pie.group.formula_selected" if context.primary_entity_type == BoardEntityTypes.FORMULA else "pie.group.selection"
	elif policy == PieActionSpec.LabelPolicy.BOARD_CONTEXT_TOOLS:
		if context.primary_entity_type == BoardEntityTypes.FORMULA and context.formula_has_semantic_math:
			definition.label_key = "formula.compute.group"
		else:
			definition.label_key = "board.media.pie_group" if context.primary_entity_type in [BoardEntityTypes.VIDEO, BoardEntityTypes.AUDIO, BoardEntityTypes.PDF] else "pie.group.tools"
	elif policy == PieActionSpec.LabelPolicy.BOARD_MEDIA_PLAYBACK:
		definition.label_key = "board.media.play_pause" if context.board_media_player_active else "board.media.open_player"
	elif policy == PieActionSpec.LabelPolicy.BOARD_MEDIA_REPEAT:
		definition.label_key = "media.repeat.disable" if context.board_media_repeat_enabled else "media.repeat.enable"
	elif policy == PieActionSpec.LabelPolicy.BOARD_MEDIA_FULLSCREEN:
		if context.board_media_expanded:
			definition.label_key = "board.media.restore_from_fullscreen"
		elif context.board_media_player_active:
			definition.label_key = "board.media.fullscreen"
		else:
			definition.label_key = "board.media.open_fullscreen"
	elif policy == PieActionSpec.LabelPolicy.RESOURCE_PREVIEW_REPEAT:
		definition.label_key = "media.repeat.disable" if context.resource_preview_repeat_enabled else "media.repeat.enable"
	elif policy == PieActionSpec.LabelPolicy.SPATIAL_FOCUS_ACTIVATE:
		definition.label_key = "spatial_folders.open_action" if not context.selected_folder_id.is_empty() else "spatial_library.preview_action"
	elif policy == PieActionSpec.LabelPolicy.SPATIAL_BACK:
		definition.label_key = "spatial_folders.up_action" if context.spatial_can_go_up else "spatial_library.close"
	elif policy == PieActionSpec.LabelPolicy.HANDWRITING_RECOGNIZE:
		definition.label_key = "handwriting.recognize_again" if context.handwriting_has_latex else "handwriting.recognize"
	elif policy == PieActionSpec.LabelPolicy.HANDWRITING_DISPOSITION:
		definition.label_key = "handwriting.keep_strokes" if context.handwriting_replace_source else "handwriting.replace_strokes"
	elif policy == PieActionSpec.LabelPolicy.FEED_PLAYBACK:
		definition.label_key = "feed.pause" if context.feed_playing else "feed.play"
	elif policy == PieActionSpec.LabelPolicy.FEED_LIKE:
		definition.label_key = "feed.unlike" if context.feed_resource_liked else "feed.like"
	elif policy == PieActionSpec.LabelPolicy.EXTRACT_PLAYBACK:
		definition.label_key = "feed.pause" if context.extract_preview_playing else "feed.play"


static func _board_selection_context_children(
	repository: PieDefinitionRepository,
	context: InteractionContext,
	depth: int
) -> Array[AppActionDefinition]:
	var result: Array[AppActionDefinition] = []
	var group_id: StringName = &"group.board.selection.generic"
	if context.selected_entity_ids.size() == 1 and context.primary_entity_type == BoardEntityTypes.FORMULA:
		group_id = &"group.board.selection.formula"
	var group: PieActionSpec = repository.action_spec(group_id)
	if group == null:
		return result
	for child_id: StringName in group.child_action_ids:
		var child: AppActionDefinition = _resolve_action(repository, child_id, context, 0, depth + 1)
		if child != null:
			result.append(child)
	return result


static func _board_context_tool_children(
	repository: PieDefinitionRepository,
	context: InteractionContext,
	depth: int
) -> Array[AppActionDefinition]:
	# Contextual tool families occupy the same single submenu level. Media controls
	# never replace the generic Selection family, so copy/transform/delete/deselect
	# remain available while playback/page controls get their own motor vocabulary.
	var group_id: StringName = &"group.board.tools.generic"
	if context.selected_entity_ids.size() == 1:
		match context.primary_entity_type:
			BoardEntityTypes.FORMULA:
				if context.formula_has_semantic_math:
					group_id = &"group.formula.compute"
			BoardEntityTypes.VIDEO, BoardEntityTypes.AUDIO:
				group_id = &"group.board.tools.media"
			BoardEntityTypes.PDF:
				group_id = &"group.board.tools.pdf"
	var group: PieActionSpec = repository.action_spec(group_id)
	var result: Array[AppActionDefinition] = []
	if group == null:
		return result
	for child_id: StringName in group.child_action_ids:
		var child: AppActionDefinition = _resolve_action(repository, child_id, context, 0, depth + 1)
		if child != null:
			result.append(child)
	return result


static func _board_selection_copy_label_key(context: InteractionContext) -> String:
	if context.selected_entity_ids.size() != 1:
		return "pie.action.copy_content"
	match context.primary_entity_type:
		BoardEntityTypes.TEXT:
			return "pie.action.copy_text"
		BoardEntityTypes.FORMULA:
			return "pie.action.copy_latex"
		BoardEntityTypes.IMAGE, BoardEntityTypes.VIDEO, BoardEntityTypes.AUDIO, BoardEntityTypes.PDF:
			return "pie.action.copy_resource_path"
		BoardEntityTypes.NOTE_PORTAL:
			return "pie.action.copy_note_id"
	return "pie.action.copy_content"


static func _is_available(rule: PieActionSpec.AvailabilityRule, context: InteractionContext) -> bool:
	match rule:
		PieActionSpec.AvailabilityRule.ALWAYS:
			return true
		PieActionSpec.AvailabilityRule.RECENT_BOARDS:
			return not context.recent_board_ids.is_empty()
		PieActionSpec.AvailabilityRule.SELECTED_RESOURCE:
			return not context.selected_resource_id.is_empty()
		PieActionSpec.AvailabilityRule.SELECTED_RESOURCE_HASH:
			return not context.selected_resource_hash.is_empty()
		PieActionSpec.AvailabilityRule.SELECTED_MODULE:
			return not context.selected_module_id.is_empty()
		PieActionSpec.AvailabilityRule.SELECTED_NOTE:
			return not context.selected_note_id.is_empty()
		PieActionSpec.AvailabilityRule.BOARD_SELECTION:
			return not context.selected_entity_ids.is_empty()
		PieActionSpec.AvailabilityRule.BOARD_STROKE_SELECTION:
			return context.board_selection_all_strokes
		PieActionSpec.AvailabilityRule.BOARD_MATH_INK_SELECTION:
			return context.board_selection_math_ink
		PieActionSpec.AvailabilityRule.BOARD_MOVABLE_SELECTION:
			return context.board_selection_can_spatial_move
		PieActionSpec.AvailabilityRule.BOARD_PRIMARY_MEDIA:
			return context.primary_entity_type in [BoardEntityTypes.IMAGE, BoardEntityTypes.VIDEO, BoardEntityTypes.AUDIO, BoardEntityTypes.PDF]
		PieActionSpec.AvailabilityRule.BOARD_PRIMARY_TEXT:
			return context.selected_entity_ids.size() == 1 and context.primary_entity_type == BoardEntityTypes.TEXT
		PieActionSpec.AvailabilityRule.BOARD_SINGLE_ROTATABLE:
			return context.selected_entity_ids.size() == 1 and context.primary_entity_type != BoardEntityTypes.CONNECTOR
		PieActionSpec.AvailabilityRule.BOARD_SINGLE_SCALABLE:
			return context.selected_entity_ids.size() == 1 and context.primary_entity_type != BoardEntityTypes.CONNECTOR
		PieActionSpec.AvailabilityRule.BOARD_PRIMARY_PLAYABLE:
			return context.selected_entity_ids.size() == 1 and context.primary_entity_type in [BoardEntityTypes.VIDEO, BoardEntityTypes.AUDIO]
		PieActionSpec.AvailabilityRule.BOARD_ACTIVE_MEDIA_PLAYER:
			return context.selected_entity_ids.size() == 1 and context.primary_entity_type in [BoardEntityTypes.VIDEO, BoardEntityTypes.AUDIO] and context.board_media_player_active
		PieActionSpec.AvailabilityRule.BOARD_ACTIVE_PLAYABLE:
			return context.selected_entity_ids.size() == 1 and context.primary_entity_type in [BoardEntityTypes.VIDEO, BoardEntityTypes.AUDIO] and context.board_media_player_active and context.board_media_duration > 0.01
		PieActionSpec.AvailabilityRule.BOARD_PRIMARY_VIDEO:
			return context.selected_entity_ids.size() == 1 and context.primary_entity_type == BoardEntityTypes.VIDEO
		PieActionSpec.AvailabilityRule.BOARD_PRIMARY_PDF:
			return context.selected_entity_ids.size() == 1 and context.primary_entity_type == BoardEntityTypes.PDF
		PieActionSpec.AvailabilityRule.BOARD_PDF_PREVIOUS:
			return context.selected_entity_ids.size() == 1 and context.primary_entity_type == BoardEntityTypes.PDF and context.board_pdf_page_index > 0
		PieActionSpec.AvailabilityRule.BOARD_PDF_NEXT:
			return context.selected_entity_ids.size() == 1 and context.primary_entity_type == BoardEntityTypes.PDF and context.board_pdf_page_count > 0 and context.board_pdf_page_index < context.board_pdf_page_count - 1
		PieActionSpec.AvailabilityRule.BOARD_PDF_MULTIPAGE:
			return context.selected_entity_ids.size() == 1 and context.primary_entity_type == BoardEntityTypes.PDF and context.board_pdf_page_count > 1
		PieActionSpec.AvailabilityRule.FORMULA_REFERENCE_ENTRY:
			return not context.formula_reference_entry_id.is_empty()
		PieActionSpec.AvailabilityRule.FORMULA_SEMANTIC_MATH:
			return context.formula_has_semantic_math
		PieActionSpec.AvailabilityRule.FORMULA_SOLVABLE:
			return context.formula_can_solve
		PieActionSpec.AvailabilityRule.FORMULA_EVALUABLE:
			return context.formula_can_evaluate
		PieActionSpec.AvailabilityRule.FORMULA_COMPUTE_HAS_RESULT:
			return context.formula_compute_has_result
		PieActionSpec.AvailabilityRule.FORMULA_COMPUTE_CAN_PLACE:
			return context.formula_compute_can_place
		PieActionSpec.AvailabilityRule.FORMULA_COMPUTE_CAN_REPLACE:
			return context.formula_compute_can_replace
		PieActionSpec.AvailabilityRule.FORMULA_COMPUTE_BUSY:
			return context.formula_compute_busy
		PieActionSpec.AvailabilityRule.FORMULA_COMPUTE_NOT_BUSY:
			return not context.formula_compute_busy
		PieActionSpec.AvailabilityRule.RESOURCE_PREVIEW_PLAYBACK:
			return context.resource_preview_can_playback
		PieActionSpec.AvailabilityRule.RESOURCE_PREVIEW_REPEAT:
			return context.resource_preview_can_repeat
		PieActionSpec.AvailabilityRule.RESOURCE_PREVIEW_PDF_PREVIOUS:
			return context.resource_preview_can_previous
		PieActionSpec.AvailabilityRule.RESOURCE_PREVIEW_PDF_NEXT:
			return context.resource_preview_can_next
		PieActionSpec.AvailabilityRule.RESOURCE_PREVIEW_PREVIOUS_RESOURCE:
			return context.resource_preview_can_previous_resource
		PieActionSpec.AvailabilityRule.RESOURCE_PREVIEW_NEXT_RESOURCE:
			return context.resource_preview_can_next_resource
		PieActionSpec.AvailabilityRule.RESOURCE_CAN_ADD_TO_BOARD:
			return context.can_add_selected_resource_to_board and not context.selected_resource_id.is_empty()
		PieActionSpec.AvailabilityRule.SPATIAL_SELECTED_RESOURCE:
			return context.spatial_origin_active and not context.selected_resource_id.is_empty()
		PieActionSpec.AvailabilityRule.SPATIAL_FOCUS:
			return context.spatial_origin_active and (not context.selected_folder_id.is_empty() or not context.selected_resource_id.is_empty())
		PieActionSpec.AvailabilityRule.NOTES_GRAPH_ACTIVE:
			return context.notes_graph_active
		PieActionSpec.AvailabilityRule.NOTES_MULTIPLE_TABS:
			return context.notes_tab_count > 1
		PieActionSpec.AvailabilityRule.CONTEXT_HISTORY_UNDO:
			return context.context_history_can_undo
		PieActionSpec.AvailabilityRule.CONTEXT_HISTORY_REDO:
			return context.context_history_can_redo
		PieActionSpec.AvailabilityRule.GRAPH_GLOBAL_SCOPE:
			return context.graph_local_scope_active
		PieActionSpec.AvailabilityRule.GRAPH_LOCAL_SCOPE:
			return not context.graph_local_scope_active
		PieActionSpec.AvailabilityRule.GRAPH_LOCAL_SCOPE_TARGET:
			return not context.graph_local_scope_active and (not context.selected_resource_id.is_empty() or not context.selected_note_id.is_empty())
		PieActionSpec.AvailabilityRule.GRAPH_LOCAL_DEPTH_1:
			return context.graph_local_scope_active and context.graph_local_hops != 1
		PieActionSpec.AvailabilityRule.GRAPH_LOCAL_DEPTH_2:
			return context.graph_local_scope_active and context.graph_local_hops != 2
		PieActionSpec.AvailabilityRule.GRAPH_LOCAL_DEPTH_3:
			return context.graph_local_scope_active and context.graph_local_hops != 3
		PieActionSpec.AvailabilityRule.HANDWRITING_HAS_INK:
			return context.handwriting_has_ink and not context.handwriting_busy
		PieActionSpec.AvailabilityRule.HANDWRITING_CAN_RECOGNIZE:
			return context.handwriting_has_ink and not context.handwriting_busy
		PieActionSpec.AvailabilityRule.HANDWRITING_CAN_COMMIT:
			return context.handwriting_has_latex and not context.handwriting_busy
		PieActionSpec.AvailabilityRule.HANDWRITING_HAS_SOURCE_STROKES:
			return context.handwriting_has_source_strokes and not context.handwriting_busy
		PieActionSpec.AvailabilityRule.FEED_HAS_VIDEO:
			return not context.selected_resource_id.is_empty() and context.selected_resource_kind == AssetKinds.VIDEO
		PieActionSpec.AvailabilityRule.VIDEO_RESOURCE:
			return not context.selected_resource_id.is_empty() and context.selected_resource_kind == AssetKinds.VIDEO
		PieActionSpec.AvailabilityRule.VIDEO_EXTRACTABLE_RESOURCE:
			return context.video_extract_available and not context.selected_resource_id.is_empty() and context.selected_resource_kind == AssetKinds.VIDEO
		PieActionSpec.AvailabilityRule.FEED_CAN_NAVIGATE:
			return context.feed_can_navigate
		PieActionSpec.AvailabilityRule.EXTRACT_FRAME_MODE:
			return context.extract_mode == VideoExtractEditor.Mode.FRAME and not context.extract_has_result
		PieActionSpec.AvailabilityRule.EXTRACT_CLIP_MODE:
			return context.extract_mode == VideoExtractEditor.Mode.CLIP and not context.extract_has_result
		PieActionSpec.AvailabilityRule.EXTRACT_CAN_EXECUTE:
			return context.extract_can_execute
		PieActionSpec.AvailabilityRule.EXTRACT_NO_RESULT:
			return not context.extract_has_result
		PieActionSpec.AvailabilityRule.EXTRACT_HAS_RESULT:
			return context.extract_has_result
		PieActionSpec.AvailabilityRule.EXTRACT_CAN_PLACE_RESULT:
			return context.extract_can_place_result
	return false


static func _surface_key(surface: InteractionContext.Surface) -> StringName:
	match surface:
		InteractionContext.Surface.HUB_BOARDS:
			return &"hub_boards"
		InteractionContext.Surface.HUB_LIBRARY:
			return &"hub_library"
		InteractionContext.Surface.HUB_MODULES:
			return &"hub_modules"
		InteractionContext.Surface.BOARD:
			return &"board"
		InteractionContext.Surface.SETTINGS:
			return &"settings"
		InteractionContext.Surface.RESOURCE_PREVIEW:
			return &"resource_preview"
		InteractionContext.Surface.SPATIAL_LIBRARY:
			return &"spatial_library"
		InteractionContext.Surface.NOTES:
			return &"notes"
		InteractionContext.Surface.NOTES_NOTE_TARGET:
			return &"notes_note_target"
		InteractionContext.Surface.NOTES_TABS:
			return &"notes_tabs"
		InteractionContext.Surface.NOTES_GRAPH:
			return &"notes_graph"
		InteractionContext.Surface.RESOURCE_GRAPH:
			return &"resource_graph"
		InteractionContext.Surface.BOARD_LIBRARY:
			return &"board_library"
		InteractionContext.Surface.BOARD_MODULES:
			return &"board_modules"
		InteractionContext.Surface.FORMULA_COMPUTE_RESULT:
			return &"formula_compute_result"
		InteractionContext.Surface.FORMULA_EDITOR:
			return &"formula_editor"
		InteractionContext.Surface.FORMULA_REFERENCE:
			return &"formula_reference"
		InteractionContext.Surface.FORMULA_PASTE_DECISION:
			return &"formula_paste_decision"
		InteractionContext.Surface.HANDWRITING:
			return &"handwriting"
		InteractionContext.Surface.FEED:
			return &"feed"
		InteractionContext.Surface.EXTRACT_EDITOR:
			return &"extract_editor"
	return &""
