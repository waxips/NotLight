# SPDX-License-Identifier: GPL-3.0-or-later
class_name LibraryActionHandler
extends AppActionHandler


func handler_id() -> StringName:
	return &"library"


func handles(action_id: StringName) -> bool:
	match action_id:
		AppActionId.LIBRARY_IMPORT_RESOURCE, AppActionId.LIBRARY_PREVIEW_SELECTED, AppActionId.LIBRARY_OPEN_SPATIAL, AppActionId.LIBRARY_OPEN_RESOURCE_GRAPH, AppActionId.LIBRARY_COPY_SHA256, AppActionId.LIBRARY_COPY_MARKDOWN_REFERENCE, AppActionId.LIBRARY_RENAME_SELECTED, AppActionId.LIBRARY_CLEAR_SELECTION, AppActionId.RESOURCE_ADD_TO_BOARD, AppActionId.RESOURCE_ADD_TO_BOARD_AND_RETURN, AppActionId.SPATIAL_CLOSE, AppActionId.SPATIAL_FILTER_ALL, AppActionId.SPATIAL_FILTER_IMAGE, AppActionId.SPATIAL_FILTER_VIDEO, AppActionId.SPATIAL_FILTER_AUDIO, AppActionId.SPATIAL_FILTER_PDF, AppActionId.SPATIAL_FILTER_NOTE, AppActionId.SPATIAL_ADJUST_SCROLL_SPEED, AppActionId.SPATIAL_TOGGLE_CURSOR_NAVIGATION, AppActionId.SPATIAL_ACTIVATE_FOCUS, AppActionId.LIBRARY_FILTER_ALL, AppActionId.LIBRARY_FILTER_IMAGE, AppActionId.LIBRARY_FILTER_VIDEO, AppActionId.LIBRARY_FILTER_AUDIO, AppActionId.LIBRARY_FILTER_PDF, AppActionId.LIBRARY_FILTER_NOTE, AppActionId.LIBRARY_FILTER_USED, AppActionId.LIBRARY_FILTER_UNUSED:
			return true
	return false


func execute(invocation: AppActionInvocation, environment: AppActionEnvironment) -> AppActionResult:
	var hub: HubScreen = environment.hub_screen
	var board: BoardScreen = environment.board_screen
	var context: InteractionContext = invocation.context
	match invocation.action_id:
		AppActionId.LIBRARY_IMPORT_RESOURCE:
			return _bool_result((hub != null and hub.action_import_resource()) or (board != null and board.action_import_resource()))
		AppActionId.LIBRARY_PREVIEW_SELECTED:
			return _bool_result((hub != null and hub.action_preview_resource(context.selected_resource_id)) or (board != null and board.action_preview_resource(context.selected_resource_id)))
		AppActionId.LIBRARY_OPEN_SPATIAL:
			return _open_spatial_result(hub, board)
		AppActionId.LIBRARY_OPEN_RESOURCE_GRAPH:
			return _bool_result((hub != null and hub.action_open_resource_graph()) or (board != null and board.action_open_resource_graph()))
		AppActionId.LIBRARY_COPY_SHA256:
			if not ClipboardService.copy_text(context.selected_resource_hash):
				return AppActionResult.failure("pie.error.action_unavailable")
			return AppActionResult.success("pie.feedback.sha_copied")
		AppActionId.LIBRARY_COPY_MARKDOWN_REFERENCE:
			var markdown_reference: String = ResourceReferenceFormatter.markdown_embed(context.selected_resource_hash)
			if not ClipboardService.copy_text(markdown_reference):
				return AppActionResult.failure("pie.error.action_unavailable")
			return AppActionResult.success("pie.feedback.markdown_reference_copied")
		AppActionId.LIBRARY_RENAME_SELECTED:
			return _bool_result((hub != null and hub.action_rename_interaction_resource(context.selected_resource_id)) or (board != null and board.action_rename_interaction_resource(context.selected_resource_id)))
		AppActionId.LIBRARY_CLEAR_SELECTION:
			return _bool_result((hub != null and hub.action_clear_library_selection()) or (board != null and board.action_clear_library_selection()))
		AppActionId.RESOURCE_ADD_TO_BOARD:
			return _bool_result(board != null and context.can_add_selected_resource_to_board and board.action_add_current_resource_to_board(context.selected_resource_id, context.world_position))
		AppActionId.RESOURCE_ADD_TO_BOARD_AND_RETURN:
			return _bool_result(board != null and context.can_add_selected_resource_to_board and board.action_add_current_resource_to_board_and_return(context.selected_resource_id, context.world_position))
		AppActionId.SPATIAL_CLOSE:
			# South in the spatial grammar is Back: nested folders go up one level;
			# the root view exits the spatial library. The surface owns that distinction.
			return _bool_result((hub != null and hub.action_spatial_back()) or (board != null and board.action_spatial_back()))
		AppActionId.SPATIAL_FILTER_ALL:
			return _spatial_filter_result(hub, board, AssetKinds.ANY)
		AppActionId.SPATIAL_FILTER_IMAGE:
			return _spatial_filter_result(hub, board, AssetKinds.IMAGE)
		AppActionId.SPATIAL_FILTER_VIDEO:
			return _spatial_filter_result(hub, board, AssetKinds.VIDEO)
		AppActionId.SPATIAL_FILTER_AUDIO:
			return _spatial_filter_result(hub, board, AssetKinds.AUDIO)
		AppActionId.SPATIAL_FILTER_PDF:
			return _spatial_filter_result(hub, board, AssetKinds.PDF)
		AppActionId.SPATIAL_FILTER_NOTE:
			return _spatial_filter_result(hub, board, AssetKinds.NOTE)
		AppActionId.SPATIAL_ADJUST_SCROLL_SPEED:
			return _bool_result((hub != null and hub.action_adjust_spatial_scroll_speed()) or (board != null and board.action_adjust_spatial_scroll_speed()))
		AppActionId.SPATIAL_TOGGLE_CURSOR_NAVIGATION:
			return _bool_result((hub != null and hub.action_toggle_spatial_cursor_navigation()) or (board != null and board.action_toggle_spatial_cursor_navigation()))
		AppActionId.SPATIAL_ACTIVATE_FOCUS:
			if not context.selected_folder_id.is_empty():
				return _bool_result((hub != null and hub.action_open_selected_spatial_folder()) or (board != null and board.action_open_selected_spatial_folder()))
			return _bool_result((hub != null and hub.action_preview_resource(context.selected_resource_id)) or (board != null and board.action_preview_resource(context.selected_resource_id)))
		AppActionId.LIBRARY_FILTER_ALL:
			return _library_reset_filters_result(hub, board)
		AppActionId.LIBRARY_FILTER_IMAGE:
			return _library_kind_filter_result(hub, board, AssetKinds.IMAGE)
		AppActionId.LIBRARY_FILTER_VIDEO:
			return _library_kind_filter_result(hub, board, AssetKinds.VIDEO)
		AppActionId.LIBRARY_FILTER_AUDIO:
			return _library_kind_filter_result(hub, board, AssetKinds.AUDIO)
		AppActionId.LIBRARY_FILTER_PDF:
			return _library_kind_filter_result(hub, board, AssetKinds.PDF)
		AppActionId.LIBRARY_FILTER_NOTE:
			return _library_kind_filter_result(hub, board, AssetKinds.NOTE)
		AppActionId.LIBRARY_FILTER_USED:
			return _library_usage_filter_result(hub, board, AssetLibraryService.USAGE_USED)
		AppActionId.LIBRARY_FILTER_UNUSED:
			return _library_usage_filter_result(hub, board, AssetLibraryService.USAGE_UNUSED)
	return AppActionResult.failure("pie.error.action_unavailable")


func _library_reset_filters_result(hub: HubScreen, board: BoardScreen) -> AppActionResult:
	if hub != null:
		return _bool_result(hub.action_reset_library_filters())
	if board != null:
		return _bool_result(board.action_reset_library_filters())
	return AppActionResult.failure("pie.error.action_unavailable")


func _library_kind_filter_result(hub: HubScreen, board: BoardScreen, kind: int) -> AppActionResult:
	if hub != null:
		return _bool_result(hub.action_set_library_kind_filter(kind))
	if board != null:
		return _bool_result(board.action_set_library_kind_filter(kind))
	return AppActionResult.failure("pie.error.action_unavailable")


func _library_usage_filter_result(hub: HubScreen, board: BoardScreen, usage: int) -> AppActionResult:
	if hub != null:
		return _bool_result(hub.action_set_library_usage_filter(usage))
	if board != null:
		return _bool_result(board.action_set_library_usage_filter(usage))
	return AppActionResult.failure("pie.error.action_unavailable")


func _open_spatial_result(hub: HubScreen, board: BoardScreen) -> AppActionResult:
	if hub != null:
		return _bool_result(hub.action_open_spatial_library())
	if board != null:
		return _bool_result(board.action_open_spatial_library())
	return AppActionResult.failure("pie.error.action_unavailable")


func _spatial_filter_result(hub: HubScreen, board: BoardScreen, kind: int) -> AppActionResult:
	if hub != null:
		return _bool_result(hub.action_set_spatial_filter(kind))
	if board != null:
		return _bool_result(board.action_set_spatial_filter(kind))
	return AppActionResult.failure("pie.error.action_unavailable")
