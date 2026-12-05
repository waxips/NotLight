# SPDX-License-Identifier: GPL-3.0-or-later
class_name FormulaActionHandler
extends AppActionHandler

func handler_id() -> StringName:
	return &"formula"

func handles(action_id: StringName) -> bool:
	return action_id in [
		AppActionId.FORMULA_APPLY, AppActionId.FORMULA_CANCEL, AppActionId.FORMULA_RECOGNIZE_CLIPBOARD,
		AppActionId.FORMULA_COPY_LATEX, AppActionId.FORMULA_FOCUS_SOURCE, AppActionId.FORMULA_MODE_INLINE,
		AppActionId.FORMULA_MODE_BLOCK, AppActionId.FORMULA_ADJUST_SCALE, AppActionId.FORMULA_COLOR,
		AppActionId.FORMULA_SIMPLIFY, AppActionId.FORMULA_SOLVE, AppActionId.FORMULA_FACTOR, AppActionId.FORMULA_EXPAND, AppActionId.FORMULA_EVALUATE,
		AppActionId.FORMULA_COMPUTE_RESULT_PLACE, AppActionId.FORMULA_COMPUTE_RESULT_REPLACE, AppActionId.FORMULA_COMPUTE_RESULT_COPY,
		AppActionId.FORMULA_COMPUTE_RESULT_CANCEL, AppActionId.FORMULA_COMPUTE_RESULT_CLOSE,
		AppActionId.FORMULA_OPEN_REFERENCE, AppActionId.FORMULA_OPEN_HANDWRITING,
		AppActionId.FORMULA_REFERENCE_INSERT, AppActionId.FORMULA_REFERENCE_FOCUS_SEARCH, AppActionId.FORMULA_REFERENCE_CLOSE,
		AppActionId.FORMULA_REFERENCE_TOGGLE_MODE, AppActionId.FORMULA_PASTE_AS_FORMULA, AppActionId.FORMULA_PASTE_AS_TEXT,
		AppActionId.FORMULA_PASTE_EDIT, AppActionId.FORMULA_PASTE_CANCEL,
	]

func execute(invocation: AppActionInvocation, environment: AppActionEnvironment) -> AppActionResult:
	var board: BoardScreen = environment.board_screen
	if board == null:
		return AppActionResult.failure("pie.error.action_unavailable")
	match invocation.action_id:
		AppActionId.FORMULA_APPLY:
			return _bool_result(board.action_formula_apply())
		AppActionId.FORMULA_CANCEL:
			return _bool_result(board.action_formula_cancel())
		AppActionId.FORMULA_RECOGNIZE_CLIPBOARD:
			return _bool_result(board.action_formula_recognize_clipboard())
		AppActionId.FORMULA_COPY_LATEX:
			return _bool_result(board.action_formula_copy_latex())
		AppActionId.FORMULA_FOCUS_SOURCE:
			return _bool_result(board.action_formula_focus_source())
		AppActionId.FORMULA_MODE_INLINE:
			return _bool_result(board.action_formula_set_display_mode(FormulaStore.DISPLAY_INLINE))
		AppActionId.FORMULA_MODE_BLOCK:
			return _bool_result(board.action_formula_set_display_mode(FormulaStore.DISPLAY_BLOCK))
		AppActionId.FORMULA_ADJUST_SCALE:
			return _bool_result(board.action_formula_adjust_scale())
		AppActionId.FORMULA_COLOR:
			return _bool_result(board.action_formula_open_color())
		AppActionId.FORMULA_SIMPLIFY:
			return _bool_result(board.action_formula_compute(MathComputationOperation.SIMPLIFY))
		AppActionId.FORMULA_SOLVE:
			return _bool_result(board.action_formula_compute(MathComputationOperation.SOLVE))
		AppActionId.FORMULA_FACTOR:
			return _bool_result(board.action_formula_compute(MathComputationOperation.FACTOR))
		AppActionId.FORMULA_EXPAND:
			return _bool_result(board.action_formula_compute(MathComputationOperation.EXPAND))
		AppActionId.FORMULA_EVALUATE:
			return _bool_result(board.action_formula_compute(MathComputationOperation.EVALUATE))
		AppActionId.FORMULA_COMPUTE_RESULT_PLACE:
			return _bool_result(board.action_formula_compute_result_place())
		AppActionId.FORMULA_COMPUTE_RESULT_REPLACE:
			return _bool_result(board.action_formula_compute_result_replace())
		AppActionId.FORMULA_COMPUTE_RESULT_COPY:
			return _bool_result(board.action_formula_compute_result_copy())
		AppActionId.FORMULA_COMPUTE_RESULT_CANCEL:
			return _bool_result(board.action_formula_compute_result_cancel())
		AppActionId.FORMULA_COMPUTE_RESULT_CLOSE:
			return _bool_result(board.action_formula_compute_result_close())
		AppActionId.FORMULA_OPEN_REFERENCE:
			return _bool_result(board.action_formula_open_reference(true))
		AppActionId.FORMULA_OPEN_HANDWRITING:
			return _bool_result(board.action_formula_open_handwriting())
		AppActionId.FORMULA_REFERENCE_INSERT:
			return _bool_result(board.action_formula_reference_insert_current())
		AppActionId.FORMULA_REFERENCE_FOCUS_SEARCH:
			return _bool_result(board.action_formula_reference_focus_search())
		AppActionId.FORMULA_REFERENCE_CLOSE:
			return _bool_result(board.action_formula_reference_close())
		AppActionId.FORMULA_REFERENCE_TOGGLE_MODE:
			return _bool_result(board.action_formula_reference_toggle_mode())
		AppActionId.FORMULA_PASTE_AS_FORMULA:
			return _bool_result(board.action_formula_paste_direct())
		AppActionId.FORMULA_PASTE_AS_TEXT:
			return _bool_result(board.action_formula_paste_as_text())
		AppActionId.FORMULA_PASTE_EDIT:
			return _bool_result(board.action_formula_paste_edit())
		AppActionId.FORMULA_PASTE_CANCEL:
			return _bool_result(board.action_formula_paste_cancel())
	return AppActionResult.failure("pie.error.action_unavailable")
