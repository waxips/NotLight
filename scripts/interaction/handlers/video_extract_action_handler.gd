# SPDX-License-Identifier: GPL-3.0-or-later
class_name VideoExtractActionHandler
extends AppActionHandler


func handler_id() -> StringName:
	return &"video_extract"


func handles(action_id: StringName) -> bool:
	match action_id:
		AppActionId.VIDEO_EXTRACT_FRAME, AppActionId.VIDEO_EXTRACT_CLIP, AppActionId.EXTRACT_ADJUST_POSITION, AppActionId.EXTRACT_ADJUST_START, AppActionId.EXTRACT_ADJUST_END, AppActionId.EXTRACT_TOGGLE_PLAYBACK, AppActionId.EXTRACT_EXECUTE, AppActionId.EXTRACT_SAVE_RESULT, AppActionId.EXTRACT_PLACE_RESULT, AppActionId.EXTRACT_EDIT_AGAIN, AppActionId.EXTRACT_CLOSE:
			return true
	return false


func execute(invocation: AppActionInvocation, environment: AppActionEnvironment) -> AppActionResult:
	var hub: HubScreen = environment.hub_screen
	var board: BoardScreen = environment.board_screen
	match invocation.action_id:
		AppActionId.VIDEO_EXTRACT_FRAME:
			return _bool_result(_extract_frame(hub, board))
		AppActionId.VIDEO_EXTRACT_CLIP:
			return _bool_result(_extract_clip(hub, board))
		AppActionId.EXTRACT_ADJUST_POSITION:
			return _bool_result(_adjust_position(hub, board))
		AppActionId.EXTRACT_ADJUST_START:
			return _bool_result(_adjust_start(hub, board))
		AppActionId.EXTRACT_ADJUST_END:
			return _bool_result(_adjust_end(hub, board))
		AppActionId.EXTRACT_TOGGLE_PLAYBACK:
			return _bool_result(_toggle_playback(hub, board))
		AppActionId.EXTRACT_EXECUTE:
			return _bool_result(_execute_extract(hub, board))
		AppActionId.EXTRACT_SAVE_RESULT:
			return _bool_result(_save_result(hub, board))
		AppActionId.EXTRACT_PLACE_RESULT:
			return _bool_result(_place_result(hub, board))
		AppActionId.EXTRACT_EDIT_AGAIN:
			return _bool_result(_edit_again(hub, board))
		AppActionId.EXTRACT_CLOSE:
			return _bool_result(_close_extract(hub, board))
	return AppActionResult.failure("pie.error.action_unavailable")


func _extract_frame(hub: HubScreen, board: BoardScreen) -> bool:
	if hub != null:
		return hub.action_video_extract_frame()
	if board != null:
		return board.action_video_extract_frame()
	return false


func _extract_clip(hub: HubScreen, board: BoardScreen) -> bool:
	if hub != null:
		return hub.action_video_extract_clip()
	if board != null:
		return board.action_video_extract_clip()
	return false


func _adjust_position(hub: HubScreen, board: BoardScreen) -> bool:
	if hub != null:
		return hub.action_extract_adjust_position()
	if board != null:
		return board.action_extract_adjust_position()
	return false


func _adjust_start(hub: HubScreen, board: BoardScreen) -> bool:
	if hub != null:
		return hub.action_extract_adjust_start()
	if board != null:
		return board.action_extract_adjust_start()
	return false


func _adjust_end(hub: HubScreen, board: BoardScreen) -> bool:
	if hub != null:
		return hub.action_extract_adjust_end()
	if board != null:
		return board.action_extract_adjust_end()
	return false


func _toggle_playback(hub: HubScreen, board: BoardScreen) -> bool:
	if hub != null:
		return hub.action_extract_toggle_playback()
	if board != null:
		return board.action_extract_toggle_playback()
	return false


func _execute_extract(hub: HubScreen, board: BoardScreen) -> bool:
	if hub != null:
		return hub.action_extract_execute()
	if board != null:
		return board.action_extract_execute()
	return false


func _save_result(hub: HubScreen, board: BoardScreen) -> bool:
	if hub != null:
		return hub.action_extract_save_result()
	if board != null:
		return board.action_extract_save_result()
	return false


func _place_result(hub: HubScreen, board: BoardScreen) -> bool:
	if hub != null:
		return hub.action_extract_place_result()
	if board != null:
		return board.action_extract_place_result()
	return false


func _edit_again(hub: HubScreen, board: BoardScreen) -> bool:
	if hub != null:
		return hub.action_extract_edit_again()
	if board != null:
		return board.action_extract_edit_again()
	return false


func _close_extract(hub: HubScreen, board: BoardScreen) -> bool:
	if hub != null:
		return hub.action_extract_close()
	if board != null:
		return board.action_extract_close()
	return false
