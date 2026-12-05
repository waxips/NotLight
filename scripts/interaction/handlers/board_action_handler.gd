# SPDX-License-Identifier: GPL-3.0-or-later
class_name BoardActionHandler
extends AppActionHandler


func handler_id() -> StringName:
	return &"board"


func handles(action_id: StringName) -> bool:
	match action_id:
		AppActionId.BOARD_CREATE_TEXT, AppActionId.BOARD_CREATE_FORMULA, AppActionId.BOARD_CREATE_HANDWRITTEN_FORMULA, AppActionId.BOARD_RECOGNIZE_FORMULA_CLIPBOARD, AppActionId.BOARD_IMPORT_IMAGE, AppActionId.BOARD_IMPORT_PDF, AppActionId.BOARD_IMPORT_VIDEO, AppActionId.BOARD_IMPORT_AUDIO, AppActionId.BOARD_CREATE_MODULE, AppActionId.BOARD_RECORD_VOICE, AppActionId.BOARD_TOOL_SELECT, AppActionId.BOARD_TOOL_HAND, AppActionId.BOARD_TOOL_TEXT, AppActionId.BOARD_TOOL_DRAW, AppActionId.BOARD_TOOL_FORMULA, AppActionId.BOARD_DRAW_PEN, AppActionId.BOARD_DRAW_PENCIL, AppActionId.BOARD_DRAW_HIGHLIGHTER, AppActionId.BOARD_DRAW_SPRAY, AppActionId.BOARD_DRAW_ERASER, AppActionId.BOARD_DRAW_ADJUST_WIDTH, AppActionId.BOARD_OPEN_LIBRARY, AppActionId.BOARD_OPEN_SPATIAL_LIBRARY, AppActionId.BOARD_OPEN_MODULES, AppActionId.BOARD_OPEN_NOTES, AppActionId.BOARD_OPEN_SEARCH, AppActionId.BOARD_OPEN_SETTINGS, AppActionId.BOARD_BACK_TO_HUB, AppActionId.BOARD_COPY_SELECTION, AppActionId.BOARD_COPY_OBJECTS, AppActionId.BOARD_COPY_PRIMARY_LATEX, AppActionId.BOARD_COPY_PRIMARY_SHA256, AppActionId.BOARD_PASTE, AppActionId.BOARD_PASTE_HISTORY, AppActionId.BOARD_UNDO, AppActionId.BOARD_REDO, AppActionId.BOARD_LIBRARY_CLOSE, AppActionId.BOARD_LIBRARY_FOCUS_SEARCH, AppActionId.BOARD_DUPLICATE_SELECTION, AppActionId.BOARD_DELETE_SELECTION, AppActionId.BOARD_CLEAR_SELECTION, AppActionId.BOARD_TEXT_TO_FORMULA, AppActionId.BOARD_RECOGNIZE_SELECTED_STROKES, AppActionId.BOARD_MOVE_SELECTION_SPATIAL, AppActionId.BOARD_ADJUST_ROTATION, AppActionId.BOARD_TOGGLE_CURSOR_NAVIGATION, AppActionId.BOARD_ADJUST_ZOOM, AppActionId.BOARD_ADJUST_SCALE, AppActionId.BOARD_MEDIA_TOGGLE_PLAYBACK, AppActionId.BOARD_MEDIA_TOGGLE_REPEAT, AppActionId.BOARD_MEDIA_ADJUST_SEEK, AppActionId.BOARD_MEDIA_ADJUST_VOLUME, AppActionId.BOARD_MEDIA_TOGGLE_FULLSCREEN, AppActionId.BOARD_MEDIA_CLOSE_PLAYER, AppActionId.BOARD_PDF_PREVIOUS, AppActionId.BOARD_PDF_NEXT, AppActionId.BOARD_PDF_ADJUST_PAGE, AppActionId.BOARD_LIBRARY_TOGGLE_CURSOR_NAVIGATION:
			return true
	return false


func execute(invocation: AppActionInvocation, environment: AppActionEnvironment) -> AppActionResult:
	var board: BoardScreen = environment.board_screen
	if board == null:
		return AppActionResult.failure("pie.error.action_unavailable")
	var context: InteractionContext = invocation.context
	match invocation.action_id:
		AppActionId.BOARD_CREATE_TEXT:
			return _bool_result(board.action_create_text(context.world_position))
		AppActionId.BOARD_CREATE_FORMULA:
			return _bool_result(board.action_create_formula(context.world_position))
		AppActionId.BOARD_CREATE_HANDWRITTEN_FORMULA:
			return _bool_result(board.action_create_handwritten_formula(context.world_position))
		AppActionId.BOARD_RECOGNIZE_FORMULA_CLIPBOARD:
			return _bool_result(board.action_recognize_formula_clipboard(context.world_position))
		AppActionId.BOARD_IMPORT_IMAGE:
			return _bool_result(board.action_import_image(context.world_position))
		AppActionId.BOARD_IMPORT_PDF:
			return _bool_result(board.action_import_pdf(context.world_position))
		AppActionId.BOARD_IMPORT_VIDEO:
			return _bool_result(board.action_import_video(context.world_position))
		AppActionId.BOARD_IMPORT_AUDIO:
			return _bool_result(board.action_import_audio(context.world_position))
		AppActionId.BOARD_CREATE_MODULE:
			return _bool_result(board.action_open_modules())
		AppActionId.BOARD_RECORD_VOICE:
			return _bool_result(board.action_record_voice(context.world_position))
		AppActionId.BOARD_TOOL_SELECT:
			return _bool_result(board.action_set_tool(BoardToolController.TOOL_SELECT))
		AppActionId.BOARD_TOOL_HAND:
			return _bool_result(board.action_set_tool(BoardToolController.TOOL_HAND))
		AppActionId.BOARD_TOOL_TEXT:
			return _bool_result(board.action_set_tool(BoardToolController.TOOL_TEXT))
		AppActionId.BOARD_TOOL_DRAW:
			return _bool_result(board.action_set_tool(BoardToolController.TOOL_DRAW))
		AppActionId.BOARD_TOOL_FORMULA:
			return _bool_result(board.action_set_tool(BoardToolController.TOOL_FORMULA))
		AppActionId.BOARD_DRAW_PEN:
			return _bool_result(board.action_select_drawing_style(StrokeStore.STYLE_PEN))
		AppActionId.BOARD_DRAW_PENCIL:
			return _bool_result(board.action_select_drawing_style(StrokeStore.STYLE_PENCIL))
		AppActionId.BOARD_DRAW_HIGHLIGHTER:
			return _bool_result(board.action_select_drawing_style(StrokeStore.STYLE_HIGHLIGHTER))
		AppActionId.BOARD_DRAW_SPRAY:
			return _bool_result(board.action_select_drawing_style(StrokeStore.STYLE_SPRAY))
		AppActionId.BOARD_DRAW_ERASER:
			return _bool_result(board.action_select_drawing_eraser())
		AppActionId.BOARD_DRAW_ADJUST_WIDTH:
			return _bool_result(board.action_adjust_drawing_width())
		AppActionId.BOARD_OPEN_LIBRARY:
			return _bool_result(board.action_open_library())
		AppActionId.BOARD_OPEN_SPATIAL_LIBRARY:
			return _bool_result(board.action_open_spatial_library())
		AppActionId.BOARD_OPEN_MODULES:
			return _bool_result(board.action_open_modules())
		AppActionId.BOARD_OPEN_NOTES:
			return _bool_result(board.action_open_notes())
		AppActionId.BOARD_OPEN_SEARCH:
			return _bool_result(board.action_open_search())
		AppActionId.BOARD_OPEN_SETTINGS:
			return _bool_result(board.action_open_settings())
		AppActionId.BOARD_BACK_TO_HUB:
			return _bool_result(board.action_back_to_hub())
		AppActionId.BOARD_COPY_SELECTION:
			return _bool_result(board.action_copy_selection())
		AppActionId.BOARD_COPY_OBJECTS:
			return _bool_result(board.action_copy_objects())
		AppActionId.BOARD_COPY_PRIMARY_LATEX:
			return _bool_result(board.action_copy_primary_latex())
		AppActionId.BOARD_COPY_PRIMARY_SHA256:
			return _bool_result(board.action_copy_primary_sha256())
		AppActionId.BOARD_PASTE:
			return _bool_result(board.action_paste(context.world_position))
		AppActionId.BOARD_PASTE_HISTORY:
			return _bool_result(board.action_open_clipboard_history(context.world_position))
		AppActionId.BOARD_UNDO:
			return _bool_result(board.action_undo())
		AppActionId.BOARD_REDO:
			return _bool_result(board.action_redo())
		AppActionId.BOARD_LIBRARY_CLOSE:
			return _bool_result(board.action_close_library_drawer())
		AppActionId.BOARD_LIBRARY_FOCUS_SEARCH:
			return _bool_result(board.action_focus_library_search())
		AppActionId.BOARD_DUPLICATE_SELECTION:
			return _bool_result(board.action_duplicate_selection())
		AppActionId.BOARD_DELETE_SELECTION:
			return _bool_result(board.action_delete_selection())
		AppActionId.BOARD_CLEAR_SELECTION:
			return _bool_result(board.action_clear_board_selection())
		AppActionId.BOARD_TEXT_TO_FORMULA:
			return _bool_result(board.action_text_to_formula())
		AppActionId.BOARD_RECOGNIZE_SELECTED_STROKES:
			return _bool_result(board.action_recognize_selected_strokes())
		AppActionId.BOARD_MOVE_SELECTION_SPATIAL:
			return _bool_result(board.action_move_selection_spatial())
		AppActionId.BOARD_ADJUST_ROTATION:
			return _bool_result(board.action_adjust_selection_rotation())
		AppActionId.BOARD_TOGGLE_CURSOR_NAVIGATION:
			return _bool_result(board.action_toggle_board_cursor_navigation())
		AppActionId.BOARD_ADJUST_ZOOM:
			return _bool_result(board.action_adjust_board_zoom())
		AppActionId.BOARD_ADJUST_SCALE:
			return _bool_result(board.action_adjust_selection_scale())
		AppActionId.BOARD_MEDIA_TOGGLE_PLAYBACK:
			return _bool_result(board.action_board_media_toggle_playback())
		AppActionId.BOARD_MEDIA_TOGGLE_REPEAT:
			return _bool_result(board.action_board_media_toggle_repeat())
		AppActionId.BOARD_MEDIA_ADJUST_SEEK:
			return _bool_result(board.action_board_media_adjust_seek())
		AppActionId.BOARD_MEDIA_ADJUST_VOLUME:
			return _bool_result(board.action_board_media_adjust_volume())
		AppActionId.BOARD_MEDIA_TOGGLE_FULLSCREEN:
			return _bool_result(board.action_board_media_toggle_fullscreen())
		AppActionId.BOARD_MEDIA_CLOSE_PLAYER:
			return _bool_result(board.action_board_media_close_player())
		AppActionId.BOARD_PDF_PREVIOUS:
			return _bool_result(board.action_board_pdf_previous())
		AppActionId.BOARD_PDF_NEXT:
			return _bool_result(board.action_board_pdf_next())
		AppActionId.BOARD_PDF_ADJUST_PAGE:
			return _bool_result(board.action_board_pdf_adjust_page())
		AppActionId.BOARD_LIBRARY_TOGGLE_CURSOR_NAVIGATION:
			return _bool_result(board.action_toggle_library_cursor_navigation())
	return AppActionResult.failure("pie.error.action_unavailable")
