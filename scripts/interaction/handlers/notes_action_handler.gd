# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotesActionHandler
extends AppActionHandler


func handler_id() -> StringName:
	return &"notes"


func handles(action_id: StringName) -> bool:
	match action_id:
		AppActionId.NOTES_CREATE, AppActionId.NOTES_SHOW_BROWSER, AppActionId.NOTES_OPEN_CURRENT, AppActionId.NOTES_OPEN_NEW_TAB, AppActionId.NOTES_SWITCH_TAB_SPATIAL, AppActionId.NOTES_CLOSE_TAB, AppActionId.NOTES_SHOW_PREVIEW, AppActionId.NOTES_SHOW_SOURCE, AppActionId.NOTES_SHOW_HYBRID, AppActionId.NOTES_SHOW_GRAPH, AppActionId.NOTES_TOGGLE_CURSOR_NAVIGATION, AppActionId.NOTES_GRAPH_ADJUST_ZOOM, AppActionId.NOTES_TOGGLE_LINK_MODE, AppActionId.NOTES_GRAPH_FIT_ALL, AppActionId.NOTES_GRAPH_FOCUS_SELECTED, AppActionId.NOTES_GRAPH_RESET_LAYOUT, AppActionId.NOTES_GRAPH_SCOPE_GLOBAL, AppActionId.NOTES_GRAPH_SCOPE_LOCAL, AppActionId.NOTES_GRAPH_HOPS_1, AppActionId.NOTES_GRAPH_HOPS_2, AppActionId.NOTES_GRAPH_HOPS_3, AppActionId.NOTES_GRAPH_UNDO, AppActionId.NOTES_GRAPH_REDO, AppActionId.NOTES_CLOSE:
			return true
	return false


func execute(invocation: AppActionInvocation, environment: AppActionEnvironment) -> AppActionResult:
	if environment.hub_screen != null:
		return _execute_hub(invocation, environment.hub_screen)
	if environment.board_screen != null:
		return _execute_board(invocation, environment.board_screen)
	return AppActionResult.failure("pie.error.action_unavailable")


func _execute_hub(invocation: AppActionInvocation, hub: HubScreen) -> AppActionResult:
	var note_id: String = invocation.context.selected_note_id
	match invocation.action_id:
		AppActionId.NOTES_CREATE:
			return _bool_result(hub.action_notes_create())
		AppActionId.NOTES_SHOW_BROWSER:
			return _bool_result(hub.action_notes_browser())
		AppActionId.NOTES_OPEN_CURRENT:
			return _bool_result(hub.action_notes_open_current(note_id))
		AppActionId.NOTES_OPEN_NEW_TAB:
			return _bool_result(hub.action_notes_open_new_tab(note_id))
		AppActionId.NOTES_SWITCH_TAB_SPATIAL:
			return _bool_result(hub.action_notes_switch_tab_spatial())
		AppActionId.NOTES_CLOSE_TAB:
			return _bool_result(hub.action_notes_close_tab())
		AppActionId.NOTES_SHOW_PREVIEW:
			return _bool_result(hub.action_notes_preview(note_id))
		AppActionId.NOTES_SHOW_SOURCE:
			return _bool_result(hub.action_notes_source(note_id))
		AppActionId.NOTES_SHOW_HYBRID:
			return _bool_result(hub.action_notes_hybrid(note_id))
		AppActionId.NOTES_SHOW_GRAPH:
			return _bool_result(hub.action_notes_graph())
		AppActionId.NOTES_TOGGLE_CURSOR_NAVIGATION:
			return _bool_result(hub.action_toggle_notes_graph_cursor_navigation())
		AppActionId.NOTES_GRAPH_ADJUST_ZOOM:
			return _bool_result(hub.action_adjust_notes_graph_zoom())
		AppActionId.NOTES_TOGGLE_LINK_MODE:
			return _bool_result(hub.action_toggle_notes_graph_link_mode())
		AppActionId.NOTES_GRAPH_FIT_ALL:
			return _bool_result(hub.action_notes_graph_fit_all())
		AppActionId.NOTES_GRAPH_FOCUS_SELECTED:
			return _bool_result(hub.action_notes_graph_focus_selected(note_id))
		AppActionId.NOTES_GRAPH_RESET_LAYOUT:
			return _bool_result(hub.action_notes_graph_reset_layout())
		AppActionId.NOTES_GRAPH_SCOPE_GLOBAL:
			return _bool_result(hub.action_notes_graph_scope_global())
		AppActionId.NOTES_GRAPH_SCOPE_LOCAL:
			return _bool_result(hub.action_notes_graph_scope_local(note_id))
		AppActionId.NOTES_GRAPH_HOPS_1:
			return _bool_result(hub.action_notes_graph_set_hops(1))
		AppActionId.NOTES_GRAPH_HOPS_2:
			return _bool_result(hub.action_notes_graph_set_hops(2))
		AppActionId.NOTES_GRAPH_HOPS_3:
			return _bool_result(hub.action_notes_graph_set_hops(3))
		AppActionId.NOTES_GRAPH_UNDO:
			return _bool_result(hub.action_notes_graph_undo())
		AppActionId.NOTES_GRAPH_REDO:
			return _bool_result(hub.action_notes_graph_redo())
		AppActionId.NOTES_CLOSE:
			return _bool_result(hub.action_notes_close())
	return AppActionResult.failure("pie.error.action_unavailable")


func _execute_board(invocation: AppActionInvocation, board: BoardScreen) -> AppActionResult:
	var note_id: String = invocation.context.selected_note_id
	match invocation.action_id:
		AppActionId.NOTES_CREATE:
			return _bool_result(board.action_notes_create())
		AppActionId.NOTES_SHOW_BROWSER:
			return _bool_result(board.action_notes_browser())
		AppActionId.NOTES_OPEN_CURRENT:
			return _bool_result(board.action_notes_open_current(note_id))
		AppActionId.NOTES_OPEN_NEW_TAB:
			return _bool_result(board.action_notes_open_new_tab(note_id))
		AppActionId.NOTES_SWITCH_TAB_SPATIAL:
			return _bool_result(board.action_notes_switch_tab_spatial())
		AppActionId.NOTES_CLOSE_TAB:
			return _bool_result(board.action_notes_close_tab())
		AppActionId.NOTES_SHOW_PREVIEW:
			return _bool_result(board.action_notes_preview(note_id))
		AppActionId.NOTES_SHOW_SOURCE:
			return _bool_result(board.action_notes_source(note_id))
		AppActionId.NOTES_SHOW_HYBRID:
			return _bool_result(board.action_notes_hybrid(note_id))
		AppActionId.NOTES_SHOW_GRAPH:
			return _bool_result(board.action_notes_graph())
		AppActionId.NOTES_TOGGLE_CURSOR_NAVIGATION:
			return _bool_result(board.action_toggle_notes_graph_cursor_navigation())
		AppActionId.NOTES_GRAPH_ADJUST_ZOOM:
			return _bool_result(board.action_adjust_notes_graph_zoom())
		AppActionId.NOTES_TOGGLE_LINK_MODE:
			return _bool_result(board.action_toggle_notes_graph_link_mode())
		AppActionId.NOTES_GRAPH_FIT_ALL:
			return _bool_result(board.action_notes_graph_fit_all())
		AppActionId.NOTES_GRAPH_FOCUS_SELECTED:
			return _bool_result(board.action_notes_graph_focus_selected(note_id))
		AppActionId.NOTES_GRAPH_RESET_LAYOUT:
			return _bool_result(board.action_notes_graph_reset_layout())
		AppActionId.NOTES_GRAPH_SCOPE_GLOBAL:
			return _bool_result(board.action_notes_graph_scope_global())
		AppActionId.NOTES_GRAPH_SCOPE_LOCAL:
			return _bool_result(board.action_notes_graph_scope_local(note_id))
		AppActionId.NOTES_GRAPH_HOPS_1:
			return _bool_result(board.action_notes_graph_set_hops(1))
		AppActionId.NOTES_GRAPH_HOPS_2:
			return _bool_result(board.action_notes_graph_set_hops(2))
		AppActionId.NOTES_GRAPH_HOPS_3:
			return _bool_result(board.action_notes_graph_set_hops(3))
		AppActionId.NOTES_GRAPH_UNDO:
			return _bool_result(board.action_notes_graph_undo())
		AppActionId.NOTES_GRAPH_REDO:
			return _bool_result(board.action_notes_graph_redo())
		AppActionId.NOTES_CLOSE:
			return _bool_result(board.action_notes_close())
	return AppActionResult.failure("pie.error.action_unavailable")
