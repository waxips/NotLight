# SPDX-License-Identifier: GPL-3.0-or-later
class_name ResourceGraphActionHandler
extends AppActionHandler


func handler_id() -> StringName:
	return &"resource_graph"


func handles(action_id: StringName) -> bool:
	match action_id:
		AppActionId.RESOURCE_GRAPH_CLOSE, AppActionId.RESOURCE_GRAPH_TOGGLE_CURSOR_NAVIGATION, AppActionId.RESOURCE_GRAPH_ADJUST_ZOOM, AppActionId.RESOURCE_GRAPH_TOGGLE_LINK_MODE, AppActionId.RESOURCE_GRAPH_TOGGLE_THUMBNAILS, AppActionId.RESOURCE_GRAPH_FIT_ALL, AppActionId.RESOURCE_GRAPH_FOCUS_SELECTED, AppActionId.RESOURCE_GRAPH_RESET_LAYOUT, AppActionId.RESOURCE_GRAPH_UNDO, AppActionId.RESOURCE_GRAPH_REDO, AppActionId.RESOURCE_GRAPH_SCOPE_GLOBAL, AppActionId.RESOURCE_GRAPH_SCOPE_LOCAL, AppActionId.RESOURCE_GRAPH_HOPS_1, AppActionId.RESOURCE_GRAPH_HOPS_2, AppActionId.RESOURCE_GRAPH_HOPS_3:
			return true
	return false


func execute(invocation: AppActionInvocation, environment: AppActionEnvironment) -> AppActionResult:
	var hub: HubScreen = environment.hub_screen
	var board: BoardScreen = environment.board_screen
	match invocation.action_id:
		AppActionId.RESOURCE_GRAPH_CLOSE:
			return _bool_result((hub != null and hub.action_close_resource_graph()) or (board != null and board.action_close_resource_graph()))
		AppActionId.RESOURCE_GRAPH_TOGGLE_CURSOR_NAVIGATION:
			return _bool_result((hub != null and hub.action_toggle_resource_graph_cursor_navigation()) or (board != null and board.action_toggle_resource_graph_cursor_navigation()))
		AppActionId.RESOURCE_GRAPH_ADJUST_ZOOM:
			return _bool_result((hub != null and hub.action_adjust_resource_graph_zoom()) or (board != null and board.action_adjust_resource_graph_zoom()))
		AppActionId.RESOURCE_GRAPH_TOGGLE_LINK_MODE:
			return _bool_result((hub != null and hub.action_toggle_resource_graph_link_mode()) or (board != null and board.action_toggle_resource_graph_link_mode()))
		AppActionId.RESOURCE_GRAPH_TOGGLE_THUMBNAILS:
			return _bool_result((hub != null and hub.action_toggle_resource_graph_thumbnails()) or (board != null and board.action_toggle_resource_graph_thumbnails()))
		AppActionId.RESOURCE_GRAPH_FIT_ALL:
			return _bool_result((hub != null and hub.action_resource_graph_fit_all()) or (board != null and board.action_resource_graph_fit_all()))
		AppActionId.RESOURCE_GRAPH_FOCUS_SELECTED:
			return _bool_result((hub != null and hub.action_resource_graph_focus_selected()) or (board != null and board.action_resource_graph_focus_selected()))
		AppActionId.RESOURCE_GRAPH_RESET_LAYOUT:
			return _bool_result((hub != null and hub.action_resource_graph_reset_layout()) or (board != null and board.action_resource_graph_reset_layout()))
		AppActionId.RESOURCE_GRAPH_UNDO:
			return _bool_result((hub != null and hub.action_resource_graph_undo()) or (board != null and board.action_resource_graph_undo()))
		AppActionId.RESOURCE_GRAPH_REDO:
			return _bool_result((hub != null and hub.action_resource_graph_redo()) or (board != null and board.action_resource_graph_redo()))
		AppActionId.RESOURCE_GRAPH_SCOPE_GLOBAL:
			return _bool_result((hub != null and hub.action_resource_graph_scope_global()) or (board != null and board.action_resource_graph_scope_global()))
		AppActionId.RESOURCE_GRAPH_SCOPE_LOCAL:
			return _bool_result((hub != null and hub.action_resource_graph_scope_local()) or (board != null and board.action_resource_graph_scope_local()))
		AppActionId.RESOURCE_GRAPH_HOPS_1:
			return _set_hops_result(hub, board, 1)
		AppActionId.RESOURCE_GRAPH_HOPS_2:
			return _set_hops_result(hub, board, 2)
		AppActionId.RESOURCE_GRAPH_HOPS_3:
			return _set_hops_result(hub, board, 3)
	return AppActionResult.failure("pie.error.action_unavailable")


func _set_hops_result(hub: HubScreen, board: BoardScreen, hops: int) -> AppActionResult:
	return _bool_result((hub != null and hub.action_resource_graph_set_hops(hops)) or (board != null and board.action_resource_graph_set_hops(hops)))
