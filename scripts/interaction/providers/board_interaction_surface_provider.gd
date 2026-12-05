# SPDX-License-Identifier: GPL-3.0-or-later
class_name BoardInteractionSurfaceProvider
extends InteractionSurfaceProvider


func provider_id() -> StringName:
	return &"board"


func supports(screen: Control) -> bool:
	return screen is BoardScreen


func is_interaction_available(screen: Control) -> bool:
	var board: BoardScreen = screen as BoardScreen
	return board != null and board.is_global_interaction_available()


func build_context(screen: Control, screen_position: Vector2) -> InteractionContext:
	var board: BoardScreen = screen as BoardScreen
	return board.build_interaction_context(screen_position) if board != null else null


func build_action_environment(screen: Control) -> AppActionEnvironment:
	var board: BoardScreen = screen as BoardScreen
	return AppActionEnvironment.from_screens(null, board) if board != null else null


func present_action_result(screen: Control, result: AppActionResult) -> void:
	var board: BoardScreen = screen as BoardScreen
	if board == null or result == null or result.message_key.is_empty() or result.succeeded:
		return
	board.show_action_error(result.message_key, result.message_values)
