# SPDX-License-Identifier: GPL-3.0-or-later
class_name HubActionHandler
extends AppActionHandler


func handler_id() -> StringName:
	return &"hub"


func handles(action_id: StringName) -> bool:
	match action_id:
		AppActionId.HUB_CREATE_BOARD, AppActionId.HUB_SHOW_BOARDS, AppActionId.HUB_SHOW_LIBRARY, AppActionId.HUB_SHOW_MODULES, AppActionId.HUB_FOCUS_SEARCH, AppActionId.HUB_OPEN_SETTINGS, AppActionId.HUB_OPEN_BOARD:
			return true
	return false


func execute(invocation: AppActionInvocation, environment: AppActionEnvironment) -> AppActionResult:
	var hub: HubScreen = environment.hub_screen
	match invocation.action_id:
		AppActionId.HUB_CREATE_BOARD:
			return _bool_result(hub != null and hub.action_create_board())
		AppActionId.HUB_SHOW_BOARDS:
			return _bool_result(hub != null and hub.action_show_section(HubScreen.SECTION_BOARDS))
		AppActionId.HUB_SHOW_LIBRARY:
			return _bool_result(hub != null and hub.action_show_section(HubScreen.SECTION_LIBRARY))
		AppActionId.HUB_SHOW_MODULES:
			return _bool_result(hub != null and hub.action_show_section(HubScreen.SECTION_MODULES))
		AppActionId.HUB_FOCUS_SEARCH:
			return _bool_result(hub != null and hub.action_focus_search())
		AppActionId.HUB_OPEN_SETTINGS:
			return _bool_result(hub != null and hub.action_open_settings())
		AppActionId.HUB_OPEN_BOARD:
			return _bool_result(hub != null and hub.action_open_board(invocation.argument))
	return AppActionResult.failure("pie.error.action_unavailable")
