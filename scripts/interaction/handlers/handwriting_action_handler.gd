# SPDX-License-Identifier: GPL-3.0-or-later
class_name HandwritingActionHandler
extends AppActionHandler


func handler_id() -> StringName:
	return &"handwriting"


func handles(action_id: StringName) -> bool:
	return action_id in [
		AppActionId.HANDWRITING_COMMIT,
		AppActionId.HANDWRITING_RECOGNIZE,
		AppActionId.HANDWRITING_UNDO_STROKE,
		AppActionId.HANDWRITING_CLEAR,
		AppActionId.HANDWRITING_TOGGLE_REFERENCE,
		AppActionId.HANDWRITING_FOCUS_SOURCE,
		AppActionId.HANDWRITING_TOGGLE_DISPOSITION,
		AppActionId.HANDWRITING_CANCEL,
	]


func execute(invocation: AppActionInvocation, environment: AppActionEnvironment) -> AppActionResult:
	var board: BoardScreen = environment.board_screen
	if board == null:
		return AppActionResult.failure("pie.error.action_unavailable")
	match invocation.action_id:
		AppActionId.HANDWRITING_COMMIT:
			return _bool_result(board.action_handwriting_commit())
		AppActionId.HANDWRITING_RECOGNIZE:
			return _bool_result(board.action_handwriting_recognize())
		AppActionId.HANDWRITING_UNDO_STROKE:
			return _bool_result(board.action_handwriting_undo_stroke())
		AppActionId.HANDWRITING_CLEAR:
			return _bool_result(board.action_handwriting_clear())
		AppActionId.HANDWRITING_TOGGLE_REFERENCE:
			return _bool_result(board.action_handwriting_toggle_reference())
		AppActionId.HANDWRITING_FOCUS_SOURCE:
			return _bool_result(board.action_handwriting_focus_source())
		AppActionId.HANDWRITING_TOGGLE_DISPOSITION:
			return _bool_result(board.action_handwriting_toggle_disposition())
		AppActionId.HANDWRITING_CANCEL:
			return _bool_result(board.action_handwriting_cancel())
	return AppActionResult.failure("pie.error.action_unavailable")
