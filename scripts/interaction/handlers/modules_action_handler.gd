# SPDX-License-Identifier: GPL-3.0-or-later
class_name ModulesActionHandler
extends AppActionHandler


func handler_id() -> StringName:
	return &"modules"


func handles(action_id: StringName) -> bool:
	match action_id:
		AppActionId.MODULES_INSTALL_PACKAGE, AppActionId.MODULES_PREVIEW_SELECTED, AppActionId.MODULES_CLEAR_SELECTION, AppActionId.BOARD_MODULES_CLOSE, AppActionId.BOARD_MODULES_FOCUS_SEARCH, AppActionId.BOARD_MODULE_CREATE_SELECTED, AppActionId.BOARD_MODULES_TOGGLE_CURSOR_NAVIGATION:
			return true
	return false


func execute(invocation: AppActionInvocation, environment: AppActionEnvironment) -> AppActionResult:
	var hub: HubScreen = environment.hub_screen
	var board: BoardScreen = environment.board_screen
	match invocation.action_id:
		AppActionId.MODULES_INSTALL_PACKAGE:
			return _bool_result(hub != null and hub.action_install_module())
		AppActionId.MODULES_PREVIEW_SELECTED:
			return _bool_result(hub != null and hub.action_preview_module(invocation.context.selected_module_id))
		AppActionId.MODULES_CLEAR_SELECTION:
			return _bool_result((hub != null and hub.action_clear_module_selection()) or (board != null and board.action_clear_module_selection()))
		AppActionId.BOARD_MODULES_CLOSE:
			return _bool_result(board != null and board.action_close_module_picker())
		AppActionId.BOARD_MODULES_FOCUS_SEARCH:
			return _bool_result(board != null and board.action_focus_module_search())
		AppActionId.BOARD_MODULE_CREATE_SELECTED:
			return _bool_result(board != null and board.action_create_selected_module())
		AppActionId.BOARD_MODULES_TOGGLE_CURSOR_NAVIGATION:
			return _bool_result(board != null and board.action_toggle_module_cursor_navigation())
	return AppActionResult.failure("pie.error.action_unavailable")
