# SPDX-License-Identifier: GPL-3.0-or-later
class_name SettingsActionHandler
extends AppActionHandler


func handler_id() -> StringName:
	return &"settings"


func handles(action_id: StringName) -> bool:
	match action_id:
		AppActionId.SETTINGS_SHOW_CONTROLS, AppActionId.SETTINGS_SHOW_INTERFACE, AppActionId.SETTINGS_SHOW_AUDIO, AppActionId.SETTINGS_SHOW_FEEL, AppActionId.SETTINGS_SHOW_PERFORMANCE, AppActionId.SETTINGS_SHOW_STORAGE, AppActionId.SETTINGS_SHOW_DEVELOPER, AppActionId.SETTINGS_CLOSE:
			return true
	return false


func execute(invocation: AppActionInvocation, environment: AppActionEnvironment) -> AppActionResult:
	var hub: HubScreen = environment.hub_screen
	var board: BoardScreen = environment.board_screen
	match invocation.action_id:
		AppActionId.SETTINGS_SHOW_CONTROLS:
			return _page_result(hub, board, SettingsDialog.PAGE_CONTROLS)
		AppActionId.SETTINGS_SHOW_INTERFACE:
			return _page_result(hub, board, SettingsDialog.PAGE_INTERFACE)
		AppActionId.SETTINGS_SHOW_AUDIO:
			return _page_result(hub, board, SettingsDialog.PAGE_AUDIO)
		AppActionId.SETTINGS_SHOW_FEEL:
			return _page_result(hub, board, SettingsDialog.PAGE_FEEL)
		AppActionId.SETTINGS_SHOW_PERFORMANCE:
			return _page_result(hub, board, SettingsDialog.PAGE_PERFORMANCE)
		AppActionId.SETTINGS_SHOW_STORAGE:
			return _page_result(hub, board, SettingsDialog.PAGE_STORAGE)
		AppActionId.SETTINGS_SHOW_DEVELOPER:
			return _page_result(hub, board, SettingsDialog.PAGE_DEVELOPER)
		AppActionId.SETTINGS_CLOSE:
			return _bool_result((hub != null and hub.action_close_settings()) or (board != null and board.action_close_settings()))
	return AppActionResult.failure("pie.error.action_unavailable")


func _page_result(hub: HubScreen, board: BoardScreen, page: int) -> AppActionResult:
	if hub != null:
		return _bool_result(hub.action_show_settings_page(page))
	if board != null:
		return _bool_result(board.action_show_settings_page(page))
	return AppActionResult.failure("pie.error.action_unavailable")
