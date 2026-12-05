# SPDX-License-Identifier: GPL-3.0-or-later
class_name VideoFeedActionHandler
extends AppActionHandler


func handler_id() -> StringName:
	return &"video_feed"


func handles(action_id: StringName) -> bool:
	match action_id:
		AppActionId.LIBRARY_OPEN_FEED, AppActionId.FEED_PREVIOUS, AppActionId.FEED_NEXT, AppActionId.FEED_TOGGLE_PLAYBACK, AppActionId.FEED_TOGGLE_LIKE, AppActionId.FEED_ADJUST_SEEK, AppActionId.FEED_CLOSE:
			return true
	return false


func execute(invocation: AppActionInvocation, environment: AppActionEnvironment) -> AppActionResult:
	var hub: HubScreen = environment.hub_screen
	var board: BoardScreen = environment.board_screen
	match invocation.action_id:
		AppActionId.LIBRARY_OPEN_FEED:
			return _bool_result(_open_feed(hub, board))
		AppActionId.FEED_PREVIOUS:
			return _bool_result(_feed_previous(hub, board))
		AppActionId.FEED_NEXT:
			return _bool_result(_feed_next(hub, board))
		AppActionId.FEED_TOGGLE_PLAYBACK:
			return _bool_result(_feed_toggle_playback(hub, board))
		AppActionId.FEED_TOGGLE_LIKE:
			var liked_before: bool = invocation.context.feed_resource_liked
			if not _feed_toggle_like(hub, board):
				return AppActionResult.failure("pie.error.action_unavailable")
			return AppActionResult.success("feed.feedback.unliked" if liked_before else "feed.feedback.liked")
		AppActionId.FEED_ADJUST_SEEK:
			return _bool_result(_feed_adjust_seek(hub, board))
		AppActionId.FEED_CLOSE:
			return _bool_result(_feed_close(hub, board))
	return AppActionResult.failure("pie.error.action_unavailable")


func _open_feed(hub: HubScreen, board: BoardScreen) -> bool:
	if hub != null:
		return hub.action_open_feed()
	if board != null:
		return board.action_open_feed()
	return false


func _feed_previous(hub: HubScreen, board: BoardScreen) -> bool:
	if hub != null:
		return hub.action_feed_previous()
	if board != null:
		return board.action_feed_previous()
	return false


func _feed_next(hub: HubScreen, board: BoardScreen) -> bool:
	if hub != null:
		return hub.action_feed_next()
	if board != null:
		return board.action_feed_next()
	return false


func _feed_toggle_playback(hub: HubScreen, board: BoardScreen) -> bool:
	if hub != null:
		return hub.action_feed_toggle_playback()
	if board != null:
		return board.action_feed_toggle_playback()
	return false


func _feed_toggle_like(hub: HubScreen, board: BoardScreen) -> bool:
	if hub != null:
		return hub.action_feed_toggle_like()
	if board != null:
		return board.action_feed_toggle_like()
	return false


func _feed_adjust_seek(hub: HubScreen, board: BoardScreen) -> bool:
	if hub != null:
		return hub.action_feed_adjust_seek()
	if board != null:
		return board.action_feed_adjust_seek()
	return false


func _feed_close(hub: HubScreen, board: BoardScreen) -> bool:
	if hub != null:
		return hub.action_close_feed()
	if board != null:
		return board.action_close_feed()
	return false
