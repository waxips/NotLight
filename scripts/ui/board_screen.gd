# SPDX-License-Identifier: GPL-3.0-or-later
class_name BoardScreen
extends Control

signal back_requested

var session: BoardSession
var settings: AppSettingsStore
var asset_library: AssetLibraryService
var image_cache: ImageAssetCache
var pdf_media: PdfMediaService
var pdf_optimizer: PdfOptimizationService
var video_media: VideoMediaService
var video_extract: VideoExtractService
var audio_media: AudioMediaService
var app_audio: AppAudioService
var voice_recording: VoiceRecordingService
var formula_render: FormulaRenderService
var formula_recognition: FormulaRecognitionService
var math_computation: MathComputationService
var handwritten_math: HandwrittenMathRecognitionService
var power_status: PowerStatusService
var module_registry: ModuleRegistry
var note_repository: NoteRepository
var telemetry: PerformanceTelemetryService
var repository: BoardRepository
var _board_view: NativeBoardView
signal board_switch_requested(board_id: String)
var _navigator: NotLightBoardNavigatorPanel
var _workspace_menu: PopupMenu
var _workspace_floating: bool = false
var _workspace_anchor: Vector2 = Vector2.ZERO
var _workspace_warmup: ControlLayoutWarmup = ControlLayoutWarmup.new()
var _workspace_fit_queued: bool = false
var _navigation_back_button: Button
var _navigation_history: Array[Dictionary] = []
var _navigation_departure_view: Dictionary = {}
var _navigation_restore_view: Dictionary = {}
var _navigation_previous_id: String = ""
var _navigating_back: bool = false
var _group_toolbar: PanelContainer
var _group_label: Label
var _group_action_button: Button
var _group_transform_button: Button
var _group_copy_button: Button
var _group_delete_button: Button
var _space_backdrop: Control
var _space_editor: NotLightEmbeddedBoardEditor
var _space_open_button: Button
var _space_rename_button: Button
var _space_rename_dialog: NameDialog
var _space_rename_id: int = 0
var _space_rename_owner: String = ""
var _transform_panel: NotLightContentTransformPanel
var _transform_preview: NotLightContentPreview
var _rich_editor: NotLightRichEditor
var _visual_editor: NotLightVisualEditor
var _shape_button: Button
var _shape_menu: PopupMenu
var _rich_extract_button: Button
var _rich_copy_button: Button
var _rich_toolbar: PanelContainer
var _visual_tools: NotLightVisualContextTools
var _rich_edit_button: Button
var _rich_toolbar_type: Label
var _ai_panel: NotLightAiPanel
var _syncing_spatial_ownership: bool = false
var _spatial_sync_queued: bool = false
var _ai_preview: NotLightContentPreview
var _video_player_pool: VideoPlayerPool
var _audio_player_pool: AudioPlayerPool
var _top_panel: PanelContainer
var _main_ui_hidden: bool = false
var _focus_hint_shown: bool = false
var _drawing_palette_restore: bool = false
var _title_button: Button
var _alignment_toggle: Button
var _alignment_menu: MenuButton
var _zoom_label: Label
var _zoom_reset_button: Button
var _board_spatial_button: Button
var _monitor_strip: PerformanceMonitorStrip
var _developer_panel: DeveloperDiagnosticsPanel
var _status_panel: PanelContainer
var _monitor_panel: PanelContainer
var _developer_panel_container: PanelContainer
var _hint_panel: PanelContainer
var _hint_label: Label
var _welcome_panel: PanelContainer
var _rename_dialog: NameDialog
var _asset_rename_dialog: NameDialog
var _image_import_dialog: FileDialog
var _pdf_import_dialog: FileDialog
var _video_import_dialog: FileDialog
var _audio_import_dialog: FileDialog
var _settings_dialog: SettingsDialog
var _microphone_permission_dialog: MicrophonePermissionDialog
var _possible_formula_paste_dialog: PossibleFormulaPasteDialog
var _possible_formula_paste_world_position: Vector2 = Vector2.ZERO
var _error_panel: PanelContainer
var _error_label: Label
var _error_timer: Timer
var _hand_button: Button
var _select_button: Button
var _text_button: Button
var _draw_button: Button
var _formula_button: Button
var _image_import_button: Button
var _pdf_import_button: Button
var _video_import_button: Button
var _audio_import_button: Button
var _voice_record_button: Button
var _tool_rail: PanelContainer
var _utility_panel: PanelContainer
var _text_toolbar: TextContextToolbar
var _connector_toolbar: ConnectorContextToolbar
var _image_toolbar: ImageContextToolbar
var _pdf_toolbar: PdfContextToolbar
var _video_toolbar: VideoContextToolbar
var _audio_toolbar: AudioContextToolbar
var _stroke_toolbar: StrokeContextToolbar
var _formula_toolbar: FormulaContextToolbar
var _formula_compute_panel: FormulaComputationResultPanel
var _applied_render_policy_signature: int = -1
var _drawing_palette: DrawingToolPalette
var _color_popover: BoardColorPopover
var _formula_editor: FormulaEditorPanel
var _latex_reference_panel: FormulaLatexReferencePanel
var _formula_ocr_overlay: FormulaRecognitionProgressOverlay
var _handwritten_formula_overlay: HandwrittenFormulaOverlay
var _board_spatial_move_overlay: BoardSpatialMoveOverlay
var _formula_ocr_request_id: String = ""
var _formula_ocr_source_image: Image
var _formula_ocr_target_world: Vector2 = Vector2.ZERO
enum FormulaComputeOrigin {
	NONE,
	BOARD,
	EDITOR,
}
var _formula_compute_origin: int = FormulaComputeOrigin.NONE
var _formula_compute_request_id: String = ""
var _formula_compute_source_entity_id: int = 0
var _formula_compute_source_record: Dictionary = {}
var _formula_compute_target_world: Vector2 = Vector2.ZERO
var _formula_new_world_position: Vector2 = Vector2.ZERO
var _formula_edit_entity_id: int = 0
var _handwriting_return_to_editor: bool = false
var _color_popover_mode: int = 0
var _editing_text_entity_id: int = 0
var _text_toolbar_anchor: Rect2 = Rect2()
var _text_toolbar_should_show: bool = false
var _undo_button: Button
var _redo_button: Button
var _settings_button: Button
var _save_button: Button
var _library_button: Button
var _notes_button: Button
var _module_button: Button
var _library_drawer: PanelContainer
var _asset_view: AssetLibraryView
var _asset_preview: AssetPreviewOverlay
var _feed: VideoFeedOverlay
var _spatial_library: SpatialResourceLibraryOverlay
var _spatial_board_anchor_world: Vector2 = Vector2.ZERO
var _resource_graph: ResourceGraphOverlay
var _resource_graph_board_anchor_world: Vector2 = Vector2.ZERO
var _notes_workspace: NoteWorkspaceOverlay
var _library_drawer_open: bool = false
var _library_drawer_tween: Tween
var _module_picker: ModulePickerPanel
var _module_picker_open: bool = false
var _module_picker_tween: Tween
var _module_surface_pool: ModuleSurfacePool
var _note_surface_pool: NoteBoardSurfacePool
var _board_search_panel: BoardSearchPanel
var _board_search_snapshot_dirty: bool = true
var _board_search_snapshot_signature: String = ""
var _board_display_name: String = NotLightL10n.text("modules.library.board_fallback")
var _save_state: BoardSession.SaveState = BoardSession.SaveState.CLOSED
var _pending_image_jobs: Dictionary = {}
var _pending_pdf_jobs: Dictionary = {}
var _pending_pdf_placements: Dictionary = {}
var _pending_video_jobs: Dictionary = {}
var _pending_audio_jobs: Dictionary = {}
var _pending_note_jobs: Dictionary = {}
var _pending_voice_jobs: Dictionary = {}
var _pending_asset_placements: Dictionary = {}
var _pending_rename_entity_id: int = 0
var _image_import_target_world: Vector2 = Vector2.ZERO
var _pdf_import_target_world: Vector2 = Vector2.ZERO
var _video_import_target_world: Vector2 = Vector2.ZERO
var _audio_import_target_world: Vector2 = Vector2.ZERO
var _voice_record_target_world: Vector2 = Vector2.ZERO
var _voice_record_has_explicit_target: bool = false
var _voice_record_panel: PanelContainer
var _voice_record_label: Label
var _voice_record_timer: Timer
var _last_text_tap_msec: int = -100000
var _command_history_overlay: CommandHistoryOverlay
var _clipboard_history_overlay: ClipboardHistoryOverlay
var _drawing_value_overlay: GestureValueOverlay
var _formula_value_overlay: GestureValueOverlay
var _rotation_value_overlay: GestureValueOverlay
var _interaction_value_overlay: GestureValueOverlay
var _rotation_entity_id: int = 0
var _rotation_before_bounds: Rect2 = Rect2()
var _rotation_before_rotation: float = 0.0
enum InteractionValueTarget {
	NONE,
	BOARD_ZOOM,
	BOARD_SCALE,
	VIDEO_SEEK,
	VIDEO_VOLUME,
	AUDIO_SEEK,
	AUDIO_VOLUME,
	PDF_PAGE,
}
var _interaction_value_target: int = InteractionValueTarget.NONE
var _interaction_value_entity_id: int = 0
var _interaction_value_original: float = 0.0
var _interaction_value_before_bounds: Rect2 = Rect2()
var _interaction_value_before_rotation: float = 0.0
var _interaction_value_before_pdf_page: int = 0
var _formula_scale_original: float = FormulaStore.DEFAULT_FONT_SCALE
enum FormulaScaleTarget {
	NONE,
	EDITOR,
	SELECTED_FORMULA,
}
var _formula_scale_target: int = FormulaScaleTarget.NONE
var _formula_scale_entity_id: int = 0
var _formula_scale_before_record: Dictionary = {}
var _resource_rename_controller: ResourceRenameController
var _drawing_width_original: float = 0.0
var _history_hold_timer: Timer
var _history_hold_keycode: Key = KEY_NONE
var _history_hold_key_down: bool = false
var _applied_palette_signature: String = ""
var _global_spatial_input_suspended: bool = false

const TEXT_DOUBLE_TAP_MSEC: int = 300
const HISTORY_HOLD_SECONDS: float = 0.22
const HISTORY_VISIBLE_COMMANDS: int = 5
const COLOR_POPOVER_NONE: int = 0
const COLOR_POPOVER_TEXT: int = 1
const COLOR_POPOVER_BACKGROUND: int = 2
const COLOR_POPOVER_CONNECTOR: int = 3
const COLOR_POPOVER_DRAWING: int = 4
const COLOR_POPOVER_STROKE: int = 5
const COLOR_POPOVER_FORMULA_EDITOR: int = 6
const COLOR_POPOVER_FORMULA_OBJECT: int = 7
const FORMULA_COMPANION_MARGIN: float = 22.0
const FORMULA_COMPANION_GAP: float = 14.0
const FORMULA_COMPANION_REFERENCE_PREFERRED_WIDTH: float = 540.0
const FORMULA_COMPANION_REFERENCE_MINIMUM_WIDTH: float = 380.0
const FORMULA_COMPANION_WORKSPACE_PREFERRED_SIZE: Vector2 = Vector2(1060.0, 680.0)
const FORMULA_COMPANION_WORKSPACE_MINIMUM_SIZE: Vector2 = Vector2(760.0, 560.0)
const FORMULA_COMPANION_MAX_HEIGHT_RATIO: float = 0.91


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(false)
	_build_ui()
	_build_rename_dialog()
	_build_asset_rename_dialog()
	_build_resource_rename_controller()
	_build_image_import_dialog()
	_build_pdf_import_dialog()
	_build_video_import_dialog()
	_build_audio_import_dialog()
	_build_settings_dialog()
	_build_microphone_permission_dialog()
	_build_possible_formula_paste_dialog()
	_build_formula_ocr_overlay()
	_build_handwritten_formula_overlay()
	_build_board_spatial_move_overlay()
	_build_command_history_overlay()
	_build_clipboard_history_overlay()
	_build_drawing_value_overlay()
	_build_formula_value_overlay()
	_build_rotation_value_overlay()
	_build_interaction_value_overlay()
	_build_error_message()
	resized.connect(_update_bottom_layout)
	resized.connect(_update_formula_companion_layout)
	visibility_changed.connect(_on_ai_screen_visibility)
	call_deferred("_update_bottom_layout")



func _exit_tree() -> void:
	if voice_recording != null and voice_recording.is_recording():
		voice_recording.cancel_recording()
	if telemetry != null:
		telemetry.set_developer_context_provider(Callable())
	var window: Window = get_window()
	if window != null and window.files_dropped.is_connected(_on_files_dropped):
		window.files_dropped.disconnect(_on_files_dropped)


func configure(
	board_session: BoardSession,
	app_settings: AppSettingsStore,
	library_service: AssetLibraryService,
	cache: ImageAssetCache = null,
	pdf_service: PdfMediaService = null,
	media: VideoMediaService = null,
	video_extract_service: VideoExtractService = null,
	audio_service: AudioMediaService = null,
	voice_service: VoiceRecordingService = null,
	telemetry_service: PerformanceTelemetryService = null,
	pdf_optimization_service: PdfOptimizationService = null,
	formula_service: FormulaRenderService = null,
	formula_recognition_service: FormulaRecognitionService = null,
	handwritten_math_service: HandwrittenMathRecognitionService = null,
	power_service: PowerStatusService = null,
	module_registry_service: ModuleRegistry = null,
	note_repository_service: NoteRepository = null,
	app_audio_service: AppAudioService = null,
	board_repository_service: BoardRepository = null
) -> void:
	session = board_session
	if _ai_panel != null:
		_ai_panel.configure(session, _board_view, _ai_preview, formula_service)
	settings = app_settings
	asset_library = library_service
	image_cache = cache
	pdf_media = pdf_service
	pdf_optimizer = pdf_optimization_service
	video_media = media
	video_extract = video_extract_service
	audio_media = audio_service
	voice_recording = voice_service
	formula_render = formula_service
	if is_instance_valid(_transform_preview):
		_transform_preview.set_formula_service(formula_render)
		_transform_preview.configure_resources(image_cache, pdf_media, video_media, audio_media)
	if _formula_compute_panel != null:
		_formula_compute_panel.configure(formula_render)
	formula_recognition = formula_recognition_service
	handwritten_math = handwritten_math_service
	power_status = power_service
	module_registry = module_registry_service
	note_repository = note_repository_service
	if _resource_rename_controller != null:
		_resource_rename_controller.configure(asset_library, note_repository)
	app_audio = app_audio_service
	repository = board_repository_service
	telemetry = telemetry_service
	if telemetry != null:
		telemetry.set_developer_context_provider(Callable(self, "_developer_diagnostics_context"))
	if not session.metadata_changed.is_connected(_on_metadata_changed):
		session.metadata_changed.connect(_on_metadata_changed)
	if not session.board_closed.is_connected(_on_content_board_closed):
		session.board_closed.connect(_on_content_board_closed)
	if not session.board_opened.is_connected(_on_session_board_opened):
		session.board_opened.connect(_on_session_board_opened)
	if not session.save_state_changed.is_connected(_on_save_state_changed):
		session.save_state_changed.connect(_on_save_state_changed)
	if not session.runtime.commands.history_changed.is_connected(_on_history_changed):
		session.runtime.commands.history_changed.connect(_on_history_changed)
	if not session.runtime.tools.active_tool_changed.is_connected(_on_active_tool_changed):
		session.runtime.tools.active_tool_changed.connect(_on_active_tool_changed)
	if not session.runtime.selection.selection_changed.is_connected(_on_selection_context_changed):
		session.runtime.selection.selection_changed.connect(_on_selection_context_changed)
	if not session.runtime.runtime_changed.is_connected(_on_runtime_context_changed):
		session.runtime.runtime_changed.connect(_on_runtime_context_changed)
	if not settings.settings_changed.is_connected(_on_settings_changed):
		settings.settings_changed.connect(_on_settings_changed)
	if not settings.settings_error.is_connected(_show_error):
		settings.settings_error.connect(_show_error)
	if not _board_view.interaction_activity.is_connected(_on_board_interaction_activity):
		_board_view.interaction_activity.connect(_on_board_interaction_activity)
	_settings_dialog.configure(settings, asset_library, video_media, false, module_registry, app_audio, repository)
	settings.apply_render_policy(session.runtime.render_policy)
	if _asset_view != null and asset_library != null:
		_asset_view.configure(asset_library, image_cache, video_media, settings, audio_media, null, pdf_media, pdf_optimizer)
	if _asset_preview != null and asset_library != null:
		_asset_preview.configure(asset_library, image_cache, video_media, audio_media, pdf_media, video_extract, true)
	if _feed != null and asset_library != null:
		_feed.configure(asset_library, video_media, video_extract, true)
	if _spatial_library != null and asset_library != null:
		_spatial_library.configure(asset_library, image_cache, video_media, audio_media, pdf_media, settings, note_repository)
	if _resource_graph != null and asset_library != null:
		_resource_graph.configure(asset_library, settings, image_cache, video_media, audio_media, pdf_media)
	if _notes_workspace != null:
		_notes_workspace.configure(note_repository, true, formula_render, settings, asset_library, image_cache, video_media, audio_media, pdf_media, module_registry, "board")
	if _monitor_strip != null:
		_monitor_strip.configure(settings, telemetry, power_status)
	if _developer_panel != null:
		_developer_panel.configure(settings, telemetry)
	if _drawing_palette != null:
		_drawing_palette.configure(settings)
		var brush: Dictionary = settings.get_drawing_brush_snapshot()
		var brush_color_value: Variant = brush.get("color", Color("#245cff"))
		var brush_color: Color = brush_color_value if brush_color_value is Color else Color("#245cff")
		_board_view.set_drawing_brush(
			int(brush.get("style", StrokeStore.STYLE_PEN)),
			brush_color,
			float(brush.get("width", 4.0)),
			float(brush.get("spray_spread", 1.0)),
			false,
			float(brush.get("eraser_radius", 18.0))
		)
	if asset_library != null:
		if not asset_library.library_changed.is_connected(_refresh_context_toolbars):
			asset_library.library_changed.connect(_refresh_context_toolbars)
		if not asset_library.library_changed.is_connected(_mark_board_search_snapshot_dirty):
			asset_library.library_changed.connect(_mark_board_search_snapshot_dirty)
		if not asset_library.import_job_finished.is_connected(_on_import_job_finished):
			asset_library.import_job_finished.connect(_on_import_job_finished)
		if not asset_library.import_job_failed.is_connected(_on_import_job_failed):
			asset_library.import_job_failed.connect(_on_import_job_failed)
	if image_cache != null:
		if not image_cache.texture_ready.is_connected(_on_image_texture_ready):
			image_cache.texture_ready.connect(_on_image_texture_ready)
		if not image_cache.texture_failed.is_connected(_on_image_texture_failed):
			image_cache.texture_failed.connect(_on_image_texture_failed)
	if pdf_media != null:
		if not pdf_media.document_ready.is_connected(_on_pdf_document_ready):
			pdf_media.document_ready.connect(_on_pdf_document_ready)
		if not pdf_media.preparation_failed.is_connected(_on_pdf_preparation_failed):
			pdf_media.preparation_failed.connect(_on_pdf_preparation_failed)
	if audio_media != null:
		if not audio_media.preparation_failed.is_connected(_on_audio_preparation_failed):
			audio_media.preparation_failed.connect(_on_audio_preparation_failed)
		if not audio_media.playback_ready.is_connected(_on_audio_playback_ready):
			audio_media.playback_ready.connect(_on_audio_playback_ready)
	if formula_recognition != null:
		if not formula_recognition.recognition_started.is_connected(_on_formula_ocr_started):
			formula_recognition.recognition_started.connect(_on_formula_ocr_started)
		if not formula_recognition.recognition_status.is_connected(_on_formula_ocr_status):
			formula_recognition.recognition_status.connect(_on_formula_ocr_status)
		if not formula_recognition.recognition_succeeded.is_connected(_on_formula_ocr_succeeded):
			formula_recognition.recognition_succeeded.connect(_on_formula_ocr_succeeded)
		if not formula_recognition.recognition_failed.is_connected(_on_formula_ocr_failed):
			formula_recognition.recognition_failed.connect(_on_formula_ocr_failed)
		if not formula_recognition.recognition_cancelled.is_connected(_on_formula_ocr_cancelled):
			formula_recognition.recognition_cancelled.connect(_on_formula_ocr_cancelled)
	if voice_recording != null:
		if not voice_recording.recording_started.is_connected(_on_voice_recording_started):
			voice_recording.recording_started.connect(_on_voice_recording_started)
		if not voice_recording.recording_cancelled.is_connected(_on_voice_recording_cancelled):
			voice_recording.recording_cancelled.connect(_on_voice_recording_cancelled)
		if not voice_recording.recording_failed.is_connected(_on_voice_recording_failed):
			voice_recording.recording_failed.connect(_on_voice_recording_failed)
		if not voice_recording.voice_import_finished.is_connected(_on_voice_import_finished):
			voice_recording.voice_import_finished.connect(_on_voice_import_finished)
		if not voice_recording.voice_import_failed.is_connected(_on_voice_import_failed):
			voice_recording.voice_import_failed.connect(_on_voice_import_failed)
	_board_view.configure_telemetry(telemetry)
	_board_view.configure_runtime(session.runtime)
	_mark_board_search_snapshot_dirty()
	if telemetry != null:
		telemetry.reset_developer_session()
	_board_view.configure_image_cache(image_cache)
	_board_view.configure_pdf_media(pdf_media)
	_board_view.configure_formula_render(formula_render)
	_board_view.configure_video_media(video_media)
	_board_view.configure_audio_media(audio_media)
	_board_view.configure_module_registry(module_registry)
	_board_view.configure_note_repository(note_repository)
	if _module_picker != null:
		_module_picker.configure(module_registry, settings)
	if _module_surface_pool != null:
		_module_surface_pool.configure(_board_view, session, module_registry, _active_module_budget())
	if _note_surface_pool != null:
		_note_surface_pool.configure(_board_view, session, note_repository, formula_render, settings, asset_library, image_cache, video_media, audio_media, pdf_media, module_registry, _active_note_workspace_budget())
	if _formula_editor != null:
		_formula_editor.configure(formula_render)
	if _handwritten_formula_overlay != null:
		_handwritten_formula_overlay.configure(handwritten_math, formula_render)
	if _latex_reference_panel != null:
		_latex_reference_panel.configure(formula_render)
	if _possible_formula_paste_dialog != null:
		_possible_formula_paste_dialog.configure(formula_render)
	if _video_player_pool != null:
		_video_player_pool.configure(_board_view, video_media, asset_library, video_extract, _active_video_budget())
	if _audio_player_pool != null:
		_audio_player_pool.configure(_board_view, audio_media, asset_library, _active_audio_budget())
	var window: Window = get_window()
	if window != null and not window.files_dropped.is_connected(_on_files_dropped):
		window.files_dropped.connect(_on_files_dropped)
	_refresh_current_board_state()


func prepare_for_activation() -> void:
	# Session.board_opened already synchronized retained board state before the screen
	# becomes visible. Activation itself must stay cheap and must not steal text focus.
	_release_incidental_text_focus()


func _on_session_board_opened(_metadata: Dictionary, _document: Dictionary) -> void:
	if not _navigation_previous_id.is_empty() and _navigation_previous_id != session.current_board_id and not _navigating_back:
		_navigation_history.append({"board_id": _navigation_previous_id, "view": _navigation_departure_view.duplicate(true)})
		if _navigation_history.size() > 64:
			_navigation_history.remove_at(0)
	var restore_view: Dictionary = _navigation_restore_view.duplicate(true) if _navigating_back else {}
	_navigation_previous_id = session.current_board_id
	_navigating_back = false
	_refresh_navigation_back()
	_close_other_workspace(null)
	if is_instance_valid(_transform_panel):
		_transform_panel.cancel()
	if is_instance_valid(_visual_editor):
		_visual_editor.dismiss()
	if is_instance_valid(_rich_editor):
		_rich_editor.hide()
		_rich_editor.queue_free()
	_refresh_current_board_state()
	if not restore_view.is_empty():
		_board_view.set_view_state(restore_view)
		session.update_view_state(restore_view)


func _refresh_current_board_state() -> void:
	if session == null or settings == null or _board_view == null:
		return
	settings.apply_render_policy(session.runtime.render_policy)
	_applied_render_policy_signature = hash(settings.render_policy_snapshot())
	_board_view.configure_runtime(session.runtime)
	_board_view.apply_settings(settings.get_snapshot())
	_board_view.set_active_tool(session.runtime.tools.active_tool_id)
	# Cursor navigation is an interaction mode, not persisted board data. A board
	# switch always starts from the conventional control baseline.
	_board_view.set_cursor_navigation_enabled(false)
	_refresh_board_spatial_button(false)
	var view_state: Dictionary = session.get_view_state()
	_board_view.set_view_state(view_state)
	var camera_data: Dictionary = view_state.get("camera_position", {}) as Dictionary
	var restored_position: Vector2 = Vector2(
		float(camera_data.get("x", 0.0)),
		float(camera_data.get("y", 0.0))
	)
	var has_content: bool = (
		session.runtime.model.text_blocks.size() > 0
		or session.runtime.model.images.size() > 0
		or session.runtime.model.pdfs.size() > 0
		or session.runtime.model.formulas.size() > 0
		or session.runtime.model.videos.size() > 0
		or session.runtime.model.audios.size() > 0
		or session.runtime.model.modules.size() > 0
		or session.runtime.model.note_portals.size() > 0
		or session.runtime.model.strokes.size() > 0
	)
	if _welcome_panel != null:
		_welcome_panel.visible = session.current_board_id.is_empty() or (
			restored_position.is_zero_approx()
			and is_equal_approx(float(view_state.get("zoom", 1.0)), 1.0)
			and not has_content
		)
	_on_metadata_changed(session.metadata)
	_on_save_state_changed(session.save_state, NotLightL10n.text("library.inspector.saved"))
	_on_history_changed(
		session.runtime.commands.can_undo(),
		session.runtime.commands.can_redo(),
		session.runtime.commands.get_undo_label(),
		session.runtime.commands.get_redo_label()
	)
	_on_active_tool_changed(session.runtime.tools.active_tool_id)
	_on_settings_changed(settings.get_snapshot())
	_mark_board_search_snapshot_dirty()
	_refresh_context_toolbars()
	_refresh_text_toolbar()


func _release_incidental_text_focus() -> void:
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return
	var focused: Control = viewport.gui_get_focus_owner()
	if focused != null and focused.is_inside_tree() and (focused is LineEdit or focused is TextEdit):
		focused.release_focus()


func is_global_interaction_available() -> bool:
	if _space_rename_dialog != null and _space_rename_dialog.visible:
		return false
	if is_instance_valid(_space_editor) or (_navigator != null and _navigator.visible):
		return false
	if is_instance_valid(_visual_editor) and _visual_editor.visible:
		return false
	if is_instance_valid(_rich_editor) and _rich_editor.visible:
		return false
	if is_instance_valid(_transform_panel) and _transform_panel.visible:
		return false
	if _ai_panel != null and _ai_panel.visible and (_ai_panel.owns_focus() or _ai_panel.is_pointer_over()):
		return false
	if _resource_rename_controller != null and _resource_rename_controller.is_open():
		return false
	if _feed != null and _feed.is_open():
		return _feed.can_use_global_pie()
	# A spatial move is already a foreground motor session. While it is active,
	# Space belongs exclusively to its binary decision Pie (↑ commit / ↓ cancel),
	# not to the ordinary Board action catalog.
	if _board_spatial_move_overlay != null and _board_spatial_move_overlay.is_open():
		return false
	if _asset_preview != null and _asset_preview.visible:
		return _asset_preview.can_use_global_pie()
	if _command_history_overlay != null and _command_history_overlay.is_open():
		return false
	if _clipboard_history_overlay != null and _clipboard_history_overlay.is_open():
		return false
	if _drawing_value_overlay != null and _drawing_value_overlay.is_open():
		return false
	if _formula_value_overlay != null and _formula_value_overlay.is_open():
		return false
	if _rotation_value_overlay != null and _rotation_value_overlay.is_open():
		return false
	if _interaction_value_overlay != null and _interaction_value_overlay.is_open():
		return false
	if _formula_compute_panel != null and _formula_compute_panel.visible:
		return true
	if _formula_ocr_overlay != null and _formula_ocr_overlay.is_open():
		return false
	if _handwritten_formula_overlay != null and _handwritten_formula_overlay.is_open():
		return true
	if _history_hold_key_down:
		return false
	if _possible_formula_paste_dialog != null and _possible_formula_paste_dialog.visible:
		return true
	if _latex_reference_panel != null and _latex_reference_panel.is_open():
		return true
	if _notes_workspace != null and _notes_workspace.visible:
		return _notes_workspace.can_use_global_pie()
	if _resource_graph != null and _resource_graph.is_open():
		return _resource_graph.can_use_global_pie()
	if _spatial_library != null and _spatial_library.is_open():
		return _spatial_library.can_use_global_pie()
	# Settings is a first-class Pie context; do not block the global interaction
	# layer merely because that overlay is visible.
	if _formula_editor != null and _formula_editor.visible:
		return _color_popover == null or not _color_popover.visible
	if _color_popover != null and _color_popover.visible:
		return false
	if _board_search_panel != null and _board_search_panel.is_open():
		return false
	return true


func build_interaction_context(screen_position: Vector2) -> InteractionContext:
	var context: InteractionContext = InteractionContext.new()
	context.screen_position = screen_position
	if _feed != null and _feed.is_open():
		_populate_resource_identity(context, _feed.get_current_asset_id(), AssetKinds.VIDEO)
		_feed.apply_interaction_context(context)
		return context
	if _possible_formula_paste_dialog != null and _possible_formula_paste_dialog.visible:
		context.surface = InteractionContext.Surface.FORMULA_PASTE_DECISION
		context.world_position = _possible_formula_paste_world_position
		return context
	if _formula_compute_panel != null and _formula_compute_panel.visible:
		context.surface = InteractionContext.Surface.FORMULA_COMPUTE_RESULT
		context.primary_entity_id = _formula_compute_source_entity_id
		context.formula_compute_has_result = _formula_compute_panel.has_result()
		context.formula_compute_can_place = _formula_compute_panel.can_place_result()
		context.formula_compute_can_replace = _formula_compute_panel.can_replace_result()
		context.formula_compute_busy = _formula_compute_panel.can_cancel_request()
		return context
	# The reference is a foreground companion surface. When it is open beside the
	# handwriting workspace, Space/Pie belongs to the reference until it closes.
	if _latex_reference_panel != null and _latex_reference_panel.is_open():
		context.surface = InteractionContext.Surface.FORMULA_REFERENCE
		context.world_position = _formula_new_world_position
		context.primary_entity_id = _formula_edit_entity_id
		context.formula_reference_entry_id = _latex_reference_panel.get_active_entry_id()
		context.formula_reference_spatial_mode = _latex_reference_panel.is_spatial_mode()
		return context
	if _handwritten_formula_overlay != null and _handwritten_formula_overlay.is_open():
		context.surface = InteractionContext.Surface.HANDWRITING
		context.world_position = _formula_new_world_position
		context.handwriting_has_ink = _handwritten_formula_overlay.has_ink()
		context.handwriting_has_latex = _handwritten_formula_overlay.has_latex()
		context.handwriting_busy = _handwritten_formula_overlay.is_busy()
		context.handwriting_has_source_strokes = _handwritten_formula_overlay.has_source_strokes()
		context.handwriting_replace_source = _handwritten_formula_overlay.replaces_source_strokes()
		return context
	if _asset_preview != null and _asset_preview.visible:
		_populate_resource_identity(context, _asset_preview.get_interaction_asset_id(), _asset_preview.get_interaction_asset_kind())
		_apply_spatial_board_context(context)
		_asset_preview.apply_interaction_context(context)
		return context
	if _notes_workspace != null and _notes_workspace.visible:
		context.notes_graph_active = _notes_workspace.is_graph_active()
		context.graph_local_scope_active = _notes_workspace.is_graph_local_scope_active()
		context.graph_local_hops = _notes_workspace.get_graph_local_hops()
		context.surface = InteractionContext.Surface.NOTES_GRAPH if context.notes_graph_active else (InteractionContext.Surface.NOTES_TABS if _notes_workspace.is_tab_strip_target_active() else (InteractionContext.Surface.NOTES_NOTE_TARGET if _notes_workspace.is_navigation_note_target_active() else InteractionContext.Surface.NOTES))
		context.selected_note_id = _notes_workspace.get_interaction_note_id()
		context.notes_tab_count = _notes_workspace.get_tab_count()
		context.cursor_navigation_enabled = _notes_workspace.is_graph_cursor_navigation_enabled()
		context.context_history_can_undo = _notes_workspace.can_graph_undo()
		context.context_history_can_redo = _notes_workspace.can_graph_redo()
		if not context.selected_note_id.is_empty():
			_populate_resource_identity(context, context.selected_note_id, AssetKinds.NOTE)
		_apply_notes_board_context(context)
		return context
	if _resource_graph != null and _resource_graph.is_open():
		context.surface = InteractionContext.Surface.RESOURCE_GRAPH
		context.graph_local_scope_active = _resource_graph.is_local_scope_active()
		context.graph_local_hops = _resource_graph.get_local_hops()
		context.cursor_navigation_enabled = _resource_graph.is_cursor_navigation_enabled()
		context.context_history_can_undo = _resource_graph.can_undo()
		context.context_history_can_redo = _resource_graph.can_redo()
		_populate_resource_identity(context, _resource_graph.get_interaction_asset_id())
		_apply_resource_graph_board_context(context)
		return context
	if _spatial_library != null and _spatial_library.is_open():
		context.surface = InteractionContext.Surface.SPATIAL_LIBRARY
		context.cursor_navigation_enabled = _spatial_library.is_cursor_navigation_enabled()
		context.spatial_filter_kind = _spatial_library.get_filter_kind()
		context.selected_folder_id = _spatial_library.get_selected_folder_id()
		context.spatial_can_go_up = _spatial_library.can_navigate_folder_up()
		_populate_resource_identity(context, _spatial_library.get_selected_asset_id())
		_apply_spatial_board_context(context)
		return context
	if _formula_editor != null and _formula_editor.visible:
		context.surface = InteractionContext.Surface.FORMULA_EDITOR
		context.world_position = _formula_new_world_position
		context.primary_entity_id = _formula_edit_entity_id
		var editor_math: Dictionary = _formula_editor.current_math_document()
		context.formula_has_semantic_math = MathContractV1.is_valid_document(editor_math)
		if math_computation != null and context.formula_has_semantic_math:
			context.formula_can_solve = math_computation.operation_available(MathComputationOperation.SOLVE, editor_math)
			context.formula_can_evaluate = math_computation.operation_available(MathComputationOperation.EVALUATE, editor_math)
		return context
	if _settings_dialog != null and _settings_dialog.visible:
		context.surface = InteractionContext.Surface.SETTINGS
		context.settings_page = _settings_dialog.get_current_page()
		return context
	if _library_drawer_open and _asset_view != null:
		context.surface = InteractionContext.Surface.BOARD_LIBRARY
		context.board_id = session.current_board_id if session != null else ""
		context.world_position = _board_view.get_pointer_world_position() if _board_view != null else Vector2.ZERO
		_populate_resource_identity(context, _asset_view.get_selected_asset_id())
		context.can_add_selected_resource_to_board = not context.selected_resource_id.is_empty()
		context.cursor_navigation_enabled = _asset_view.is_cursor_navigation_enabled()
		return context
	if _module_picker_open and _module_picker != null:
		context.surface = InteractionContext.Surface.BOARD_MODULES
		context.board_id = session.current_board_id if session != null else ""
		context.world_position = _board_view.get_pointer_world_position() if _board_view != null else Vector2.ZERO
		context.selected_module_id = _module_picker.get_selected_module_id()
		context.cursor_navigation_enabled = _module_picker.is_cursor_navigation_enabled()
		return context
	context.surface = InteractionContext.Surface.BOARD
	if _board_view != null:
		context.world_position = _board_view.screen_to_world(screen_position)
	if session == null:
		return context
	context.board_id = session.current_board_id
	if session.runtime != null:
		context.context_history_can_undo = session.runtime.commands.can_undo()
		context.context_history_can_redo = session.runtime.commands.can_redo()
		context.selected_entity_ids = session.runtime.selection.get_selected_ids()
		context.board_selection_can_spatial_move = _board_view != null and _board_view.can_spatial_move_selection()
		context.board_selection_all_strokes = _selection_contains_only_strokes(context.selected_entity_ids)
		context.board_selection_math_ink = _selection_contains_only_math_ink(context.selected_entity_ids)
		context.primary_entity_id = session.runtime.selection.primary_id
		if context.primary_entity_id > 0 and session.runtime.model.contains(context.primary_entity_id):
			context.primary_entity_type = session.runtime.model.get_entity_type(context.primary_entity_id)
			_populate_resource_identity(context, _asset_id_for_board_entity(context.primary_entity_id))
			context.video_extract_available = video_extract != null and video_extract.is_available()
			if context.primary_entity_type == BoardEntityTypes.FORMULA and session.runtime.model.formulas.contains(context.primary_entity_id):
				var formula_record: Dictionary = session.runtime.model.formulas.get_record(context.primary_entity_id)
				var math_document: Dictionary = FormulaMathSemantics.document_for_record(formula_record)
				context.formula_has_semantic_math = MathContractV1.is_valid_document(math_document)
				if math_computation != null and context.formula_has_semantic_math:
					context.formula_can_solve = math_computation.operation_available(MathComputationOperation.SOLVE, math_document)
					context.formula_can_evaluate = math_computation.operation_available(MathComputationOperation.EVALUATE, math_document)
			_populate_board_motor_context(context)
	context.cursor_navigation_enabled = _board_view != null and _board_view.is_cursor_navigation_enabled()
	return context


func _populate_board_motor_context(context: InteractionContext) -> void:
	if context == null or session == null or context.primary_entity_id <= 0:
		return
	var entity_id: int = context.primary_entity_id
	match context.primary_entity_type:
		BoardEntityTypes.VIDEO:
			if session.runtime.model.videos.contains(entity_id):
				context.board_media_repeat_enabled = (session.runtime.model.videos.get_flags(entity_id) & VideoStore.FLAG_LOOP) != 0
			if _video_player_pool != null:
				context.board_media_player_active = _video_player_pool.is_active(entity_id)
				context.board_media_expanded = _video_player_pool.is_expanded(entity_id)
				if context.board_media_player_active:
					context.board_media_duration = _video_player_pool.playback_duration(entity_id)
					context.board_media_position = _video_player_pool.playback_position(entity_id)
					context.board_media_volume = _video_player_pool.volume_normalized(entity_id)
		BoardEntityTypes.AUDIO:
			if session.runtime.model.audios.contains(entity_id):
				context.board_media_repeat_enabled = (session.runtime.model.audios.get_flags(entity_id) & AudioStore.FLAG_LOOP) != 0
			if _audio_player_pool != null:
				context.board_media_player_active = _audio_player_pool.is_active(entity_id)
				if context.board_media_player_active:
					context.board_media_duration = _audio_player_pool.playback_duration(entity_id)
					context.board_media_position = _audio_player_pool.playback_position(entity_id)
					context.board_media_volume = _audio_player_pool.volume_normalized(entity_id)
		BoardEntityTypes.PDF:
			if session.runtime.model.pdfs.contains(entity_id):
				context.board_pdf_page_index = session.runtime.model.pdfs.get_page_index(entity_id)
				context.board_pdf_page_count = session.runtime.model.pdfs.get_page_count(entity_id)


func _apply_spatial_board_context(context: InteractionContext) -> void:
	if context == null or session == null or _spatial_library == null or not _spatial_library.is_open():
		return
	context.board_id = session.current_board_id
	context.spatial_origin_active = true
	context.world_position = _spatial_board_anchor_world
	context.can_add_selected_resource_to_board = not context.selected_resource_id.is_empty()


func _apply_notes_board_context(context: InteractionContext) -> void:
	if context == null or session == null or _notes_workspace == null or not _notes_workspace.visible:
		return
	context.board_id = session.current_board_id
	context.world_position = _board_view.get_view_center_world_position() if _board_view != null else Vector2.ZERO
	context.can_add_selected_resource_to_board = not context.selected_resource_id.is_empty()


func _apply_resource_graph_board_context(context: InteractionContext) -> void:
	if context == null or session == null or _resource_graph == null or not _resource_graph.is_open():
		return
	context.board_id = session.current_board_id
	context.world_position = _resource_graph_board_anchor_world
	context.can_add_selected_resource_to_board = not context.selected_resource_id.is_empty()


func _populate_resource_identity(context: InteractionContext, asset_id: String, known_kind: int = AssetKinds.OTHER) -> void:
	if context == null or asset_library == null:
		return
	var clean_id: String = asset_id.strip_edges()
	if clean_id.is_empty():
		return
	var asset: Dictionary = asset_library.get_asset(clean_id)
	if asset.is_empty():
		return
	context.selected_resource_id = clean_id
	context.selected_resource_kind = int(asset.get("kind", known_kind))
	context.selected_resource_hash = "" if context.selected_resource_kind == AssetKinds.NOTE else str(asset.get("hash_sha256", "")).strip_edges().to_lower()


func get_active_resource_preview() -> AssetPreviewOverlay:
	if _asset_preview != null and _asset_preview.visible:
		return _asset_preview
	return null


func action_create_text(world_position: Vector2) -> bool:
	return _board_view != null and _board_view.create_text_block_at(world_position, true) > 0


func action_set_tool(tool_id: StringName) -> bool:
	if session == null:
		return false
	_set_active_tool(tool_id)
	return true


func action_select_drawing_style(style_id: int) -> bool:
	if _drawing_palette == null or session == null:
		return false
	_set_active_tool(BoardToolController.TOOL_DRAW)
	return _drawing_palette.action_select_style(style_id)


func action_select_drawing_eraser() -> bool:
	if _drawing_palette == null or session == null:
		return false
	_set_active_tool(BoardToolController.TOOL_DRAW)
	return _drawing_palette.action_select_eraser()


func action_adjust_drawing_width() -> bool:
	if _drawing_palette == null or _drawing_value_overlay == null or session == null:
		return false
	_set_active_tool(BoardToolController.TOOL_DRAW)
	_drawing_width_original = _drawing_palette.get_effective_width()
	_drawing_value_overlay.open_value(
		"drawing.width.gesture_title",
		_drawing_palette.get_width_minimum(),
		_drawing_palette.get_width_maximum(),
		1.0 if _drawing_palette.is_eraser_enabled() else 0.5,
		_drawing_width_original,
		"ui.format.width_px"
	)
	return true


func _on_drawing_width_previewed(value: float) -> void:
	if _drawing_palette != null:
		_drawing_palette.action_set_width(value)


func _on_drawing_width_committed(value: float) -> void:
	if _drawing_palette != null:
		_drawing_palette.action_set_width(value)
	_drawing_width_original = value


func _on_drawing_width_cancelled(original_value: float) -> void:
	if _drawing_palette != null:
		_drawing_palette.action_set_width(original_value)
	_drawing_width_original = original_value


func action_open_library() -> bool:
	_set_library_drawer_open(true)
	return true


func action_open_feed() -> bool:
	if _feed == null:
		return false
	var opened: bool = _feed.open_feed()
	if opened and _board_view != null:
		_board_view.set_process_unhandled_key_input(false)
	return opened


func action_close_feed() -> bool:
	return _feed != null and _feed.action_close()


func action_feed_previous() -> bool:
	return _feed != null and _feed.action_previous()


func action_feed_next() -> bool:
	return _feed != null and _feed.action_next()


func action_feed_toggle_playback() -> bool:
	return _feed != null and _feed.action_toggle_playback()


func action_feed_toggle_like() -> bool:
	return _feed != null and _feed.action_toggle_like()


func action_feed_adjust_seek() -> bool:
	return _feed != null and _feed.action_adjust_seek()


func action_video_extract_frame() -> bool:
	if _feed != null and _feed.is_open():
		return _feed.action_open_extract_frame()
	if _asset_preview != null and _asset_preview.visible:
		return _asset_preview.action_video_extract_frame()
	return _open_selected_board_video_extract(VideoExtractEditor.Mode.FRAME)


func action_video_extract_clip() -> bool:
	if _feed != null and _feed.is_open():
		return _feed.action_open_extract_clip()
	if _asset_preview != null and _asset_preview.visible:
		return _asset_preview.action_video_extract_clip()
	return _open_selected_board_video_extract(VideoExtractEditor.Mode.CLIP)


func _open_selected_board_video_extract(mode: VideoExtractEditor.Mode) -> bool:
	if session == null or _asset_preview == null or video_extract == null or not video_extract.is_available():
		return false
	var selected_ids: PackedInt64Array = session.runtime.selection.get_selected_ids()
	if selected_ids.size() != 1:
		return false
	var entity_id: int = int(selected_ids[0])
	if not session.runtime.model.contains(entity_id) or session.runtime.model.get_entity_type(entity_id) != BoardEntityTypes.VIDEO:
		return false
	var selected_asset_id: String = session.runtime.model.videos.get_asset_id(entity_id)
	if selected_asset_id.is_empty():
		return false
	var position: float = _video_player_pool.playback_position(entity_id) if _video_player_pool != null and _video_player_pool.is_active(entity_id) else 0.0
	_open_asset_preview(selected_asset_id)
	return _asset_preview.visible and _asset_preview.open_video_extract_at(mode, position, true)


func action_extract_adjust_position() -> bool:
	if _feed != null and _feed.is_extract_editor_open():
		return _feed.action_extract_adjust_position()
	return _asset_preview != null and _asset_preview.is_extract_editor_open() and _asset_preview.action_extract_adjust_position()


func action_extract_adjust_start() -> bool:
	if _feed != null and _feed.is_extract_editor_open():
		return _feed.action_extract_adjust_start()
	return _asset_preview != null and _asset_preview.is_extract_editor_open() and _asset_preview.action_extract_adjust_start()


func action_extract_adjust_end() -> bool:
	if _feed != null and _feed.is_extract_editor_open():
		return _feed.action_extract_adjust_end()
	return _asset_preview != null and _asset_preview.is_extract_editor_open() and _asset_preview.action_extract_adjust_end()


func action_extract_toggle_playback() -> bool:
	if _feed != null and _feed.is_extract_editor_open():
		return _feed.action_extract_toggle_playback()
	return _asset_preview != null and _asset_preview.is_extract_editor_open() and _asset_preview.action_extract_toggle_playback()


func action_extract_execute() -> bool:
	if _feed != null and _feed.is_extract_editor_open():
		return _feed.action_extract_execute()
	return _asset_preview != null and _asset_preview.is_extract_editor_open() and _asset_preview.action_extract_execute()


func action_extract_save_result() -> bool:
	if _feed != null and _feed.is_extract_editor_open():
		return _feed.action_extract_save_result()
	return _asset_preview != null and _asset_preview.is_extract_editor_open() and _asset_preview.action_extract_save_result()


func action_extract_place_result() -> bool:
	if _feed != null and _feed.is_extract_editor_open():
		return _feed.action_extract_place_result()
	return _asset_preview != null and _asset_preview.is_extract_editor_open() and _asset_preview.action_extract_place_result()


func action_extract_edit_again() -> bool:
	if _feed != null and _feed.is_extract_editor_open():
		return _feed.action_extract_edit_again()
	return _asset_preview != null and _asset_preview.is_extract_editor_open() and _asset_preview.action_extract_edit_again()


func action_extract_close() -> bool:
	if _feed != null and _feed.is_extract_editor_open():
		return _feed.action_extract_close()
	return _asset_preview != null and _asset_preview.is_extract_editor_open() and _asset_preview.action_extract_close()


func _on_note_video_extract_requested(asset_id: String, mode: int, position_seconds: float) -> void:
	_open_video_extract_from_resource(asset_id, mode, position_seconds)


func _on_video_player_extract_requested(asset_id: String, mode: int, position_seconds: float) -> void:
	_open_video_extract_from_resource(asset_id, mode, position_seconds)


func _open_video_extract_from_resource(asset_id: String, mode: int, position_seconds: float) -> bool:
	if asset_id.is_empty() or _asset_preview == null or video_extract == null or not video_extract.is_available():
		_show_error(NotLightL10n.text("extract.error.unavailable"))
		return false
	_open_asset_preview(asset_id)
	if not _asset_preview.visible:
		return false
	var extract_mode: VideoExtractEditor.Mode = VideoExtractEditor.Mode.CLIP if mode == int(VideoExtractEditor.Mode.CLIP) else VideoExtractEditor.Mode.FRAME
	return _asset_preview.open_video_extract_at(extract_mode, position_seconds, true)


func _on_extracted_resource_place_requested(asset_id: String) -> void:
	if asset_id.is_empty() or _board_view == null:
		return
	action_add_current_resource_to_board(asset_id, _board_view.get_view_center_world_position())


func action_open_spatial_library() -> bool:
	if _spatial_library == null:
		return false
	_set_library_drawer_open(false)
	_set_module_picker_open(false)
	if _board_view != null:
		_spatial_board_anchor_world = _board_view.get_view_center_world_position()
	if not _spatial_library.open_library():
		return false
	if _board_view != null:
		_board_view.set_process_unhandled_key_input(false)
	return true


func action_close_spatial_library() -> bool:
	return _spatial_library != null and _spatial_library.action_close()


func action_set_spatial_filter(kind: int) -> bool:
	return _spatial_library != null and _spatial_library.action_set_filter(kind)


func action_rename_spatial_resource(asset_id: String) -> bool:
	return action_rename_interaction_resource(asset_id)


func action_rename_interaction_resource(asset_id: String) -> bool:
	return _resource_rename_controller != null and _resource_rename_controller.open_resource(asset_id)


func action_adjust_spatial_scroll_speed() -> bool:
	return _spatial_library != null and _spatial_library.action_adjust_scroll_speed()


func action_toggle_spatial_cursor_navigation() -> bool:
	return _spatial_library != null and _spatial_library.action_toggle_cursor_navigation()


func action_open_selected_spatial_folder() -> bool:
	return _spatial_library != null and _spatial_library.action_open_selected_folder()


func action_spatial_back() -> bool:
	return _spatial_library != null and _spatial_library.action_back()


func action_open_resource_graph() -> bool:
	if _resource_graph == null:
		return false
	_set_library_drawer_open(false)
	_set_module_picker_open(false)
	if _spatial_library != null and _spatial_library.is_open():
		_spatial_library.set_navigation_suspended(true)
	if _board_view != null:
		_resource_graph_board_anchor_world = _board_view.get_view_center_world_position()
	var selected_id: String = _asset_view.get_selected_asset_id() if _asset_view != null else ""
	if not _resource_graph.open_graph(selected_id):
		return false
	if _board_view != null:
		_board_view.set_process_unhandled_key_input(false)
	return true


func action_close_resource_graph() -> bool:
	return _resource_graph != null and _resource_graph.action_close()


func action_toggle_resource_graph_cursor_navigation() -> bool:
	return _resource_graph != null and _resource_graph.action_toggle_cursor_navigation()


func action_adjust_resource_graph_zoom() -> bool:
	return _resource_graph != null and _resource_graph.action_adjust_zoom()


func action_toggle_resource_graph_link_mode() -> bool:
	return _resource_graph != null and _resource_graph.action_toggle_link_mode()


func action_toggle_resource_graph_thumbnails() -> bool:
	return _resource_graph != null and _resource_graph.action_toggle_thumbnails()


func action_resource_graph_fit_all() -> bool:
	return _resource_graph != null and _resource_graph.action_fit_all()


func action_resource_graph_focus_selected() -> bool:
	return _resource_graph != null and _resource_graph.action_focus_selected()


func action_resource_graph_reset_layout() -> bool:
	return _resource_graph != null and _resource_graph.action_reset_layout()


func action_resource_graph_undo() -> bool:
	return _resource_graph != null and _resource_graph.action_undo()


func action_resource_graph_redo() -> bool:
	return _resource_graph != null and _resource_graph.action_redo()


func action_resource_graph_scope_global() -> bool:
	return _resource_graph != null and _resource_graph.action_scope_global()


func action_resource_graph_scope_local() -> bool:
	return _resource_graph != null and _resource_graph.action_scope_local()


func action_resource_graph_set_hops(hops: int) -> bool:
	return _resource_graph != null and _resource_graph.action_set_local_hops(hops)


func action_add_current_resource_to_board(asset_id: String, world_position: Vector2) -> bool:
	var clean_id: String = asset_id.strip_edges()
	if clean_id.is_empty() or asset_library == null or asset_library.get_asset(clean_id).is_empty():
		return false
	var target: Vector2 = world_position
	if target == Vector2.ZERO:
		if _spatial_library != null and _spatial_library.is_open():
			target = _spatial_board_anchor_world
		elif _resource_graph != null and _resource_graph.is_open():
			target = _resource_graph_board_anchor_world
		elif _board_view != null:
			target = _board_view.get_pointer_world_position()
	return _place_library_asset_at(clean_id, target, false)


# Compatibility adapter for older interaction contracts. New callers should use
# action_add_current_resource_to_board(): placement belongs to the board, not to
# whichever resource representation happened to invoke it.
func action_add_resource_from_spatial(asset_id: String, world_position: Vector2) -> bool:
	return action_add_current_resource_to_board(asset_id, world_position)


func action_add_current_resource_to_board_and_return(asset_id: String, world_position: Vector2) -> bool:
	if _spatial_library == null or not _spatial_library.is_open():
		return false
	if not action_add_current_resource_to_board(asset_id, world_position):
		return false
	_spatial_library.close_library()
	return true


func action_import_resource() -> bool:
	if _asset_view == null:
		return false
	_asset_view.open_import_dialog()
	return true


func action_preview_resource(asset_id: String) -> bool:
	var clean_id: String = asset_id.strip_edges()
	if clean_id.is_empty() or asset_library == null or asset_library.get_asset(clean_id).is_empty():
		return false
	_open_asset_preview(clean_id)
	return true


func action_notes_create() -> bool:
	return _notes_workspace != null and _notes_workspace.action_create_note()


func action_notes_browser() -> bool:
	return _notes_workspace != null and _notes_workspace.action_show_browser()


func action_notes_open_current(note_id: String) -> bool:
	return _notes_workspace != null and _notes_workspace.action_open_note_current(note_id)


func action_notes_open_new_tab(note_id: String) -> bool:
	return _notes_workspace != null and _notes_workspace.action_open_note_new_tab(note_id)


func action_notes_switch_tab_spatial() -> bool:
	return _notes_workspace != null and _notes_workspace.action_switch_tab_spatial()


func action_notes_close_tab() -> bool:
	return _notes_workspace != null and _notes_workspace.action_close_current_tab()


func action_notes_preview(note_id: String = "") -> bool:
	return _notes_workspace != null and _notes_workspace.action_show_preview(note_id)


func action_notes_source(note_id: String = "") -> bool:
	return _notes_workspace != null and _notes_workspace.action_show_source(note_id)


func action_notes_hybrid(note_id: String = "") -> bool:
	return _notes_workspace != null and _notes_workspace.action_show_hybrid(note_id)


func action_notes_graph() -> bool:
	return _notes_workspace != null and _notes_workspace.action_show_graph()


func action_toggle_notes_graph_cursor_navigation() -> bool:
	return _notes_workspace != null and _notes_workspace.action_toggle_graph_cursor_navigation()


func action_adjust_notes_graph_zoom() -> bool:
	return _notes_workspace != null and _notes_workspace.action_adjust_graph_zoom()


func action_toggle_notes_graph_link_mode() -> bool:
	return _notes_workspace != null and _notes_workspace.action_toggle_graph_link_mode()


func action_notes_graph_fit_all() -> bool:
	return _notes_workspace != null and _notes_workspace.action_graph_fit_all()


func action_notes_graph_focus_selected(note_id: String = "") -> bool:
	return _notes_workspace != null and _notes_workspace.action_graph_focus_selected(note_id)


func action_notes_graph_reset_layout() -> bool:
	return _notes_workspace != null and _notes_workspace.action_graph_reset_layout()


func action_notes_graph_scope_global() -> bool:
	return _notes_workspace != null and _notes_workspace.action_graph_scope_global()


func action_notes_graph_scope_local(note_id: String = "") -> bool:
	return _notes_workspace != null and _notes_workspace.action_graph_scope_local(note_id)


func action_notes_graph_set_hops(hops: int) -> bool:
	return _notes_workspace != null and _notes_workspace.action_graph_set_hops(hops)


func action_notes_graph_undo() -> bool:
	return _notes_workspace != null and _notes_workspace.action_graph_undo()


func action_notes_graph_redo() -> bool:
	return _notes_workspace != null and _notes_workspace.action_graph_redo()


func action_notes_close() -> bool:
	return _notes_workspace != null and _notes_workspace.action_close()


func action_clear_board_selection() -> bool:
	if session == null or session.runtime == null or session.runtime.selection.size() <= 0:
		return false
	session.runtime.selection.clear()
	return true


func action_undo() -> bool:
	if session == null or _board_view == null:
		return false
	_board_view.commit_active_editor()
	return session.undo()


func action_redo() -> bool:
	if session == null or _board_view == null:
		return false
	_board_view.commit_active_editor()
	return session.redo()


func action_clear_library_selection() -> bool:
	return _library_drawer_open and _asset_view != null and _asset_view.clear_interaction_selection()


func action_toggle_library_cursor_navigation() -> bool:
	return _library_drawer_open and _asset_view != null and _asset_view.action_toggle_cursor_navigation()


func action_reset_library_filters() -> bool:
	return _library_drawer_open and _asset_view != null and _asset_view.action_reset_filters()


func action_set_library_kind_filter(kind: int) -> bool:
	return _library_drawer_open and _asset_view != null and _asset_view.action_set_kind_filter(kind)


func action_set_library_usage_filter(usage: int) -> bool:
	return _library_drawer_open and _asset_view != null and _asset_view.action_set_usage_filter(usage)


func action_clear_module_selection() -> bool:
	return _module_picker_open and _module_picker != null and _module_picker.clear_interaction_selection()


func action_toggle_module_cursor_navigation() -> bool:
	return _module_picker_open and _module_picker != null and _module_picker.action_toggle_cursor_navigation()


func action_close_library_drawer() -> bool:
	if not _library_drawer_open:
		return false
	_set_library_drawer_open(false)
	return true


func action_focus_library_search() -> bool:
	if not _library_drawer_open or _asset_view == null:
		return false
	_asset_view.focus_search()
	return true


func action_close_module_picker() -> bool:
	if not _module_picker_open:
		return false
	_set_module_picker_open(false)
	return true


func action_focus_module_search() -> bool:
	if not _module_picker_open or _module_picker == null:
		return false
	_module_picker.focus_search()
	return true


func action_create_selected_module() -> bool:
	return _module_picker_open and _module_picker != null and _module_picker.action_create_selected()


func action_open_modules() -> bool:
	_set_module_picker_open(true)
	return true


func action_open_notes() -> bool:
	_open_notes_browser()
	return _notes_workspace != null and _notes_workspace.visible


func action_open_search() -> bool:
	if _board_search_panel == null:
		return false
	if not _board_search_panel.is_open():
		_toggle_board_search()
	return _board_search_panel.is_open()


func action_open_settings() -> bool:
	if _settings_dialog == null:
		return false
	_settings_dialog.open_dialog(SettingsDialog.PAGE_FEEL)
	return true


func action_show_settings_page(page: int) -> bool:
	return _settings_dialog != null and _settings_dialog.visible and _settings_dialog.action_show_page(page)


func action_close_settings() -> bool:
	return _settings_dialog != null and _settings_dialog.action_close()


func action_create_formula(world_position: Vector2) -> bool:
	_on_formula_create_requested(world_position)
	return _formula_editor != null and _formula_editor.visible


func action_create_handwritten_formula(world_position: Vector2) -> bool:
	if handwritten_math == null or not handwritten_math.is_runtime_available():
		_show_error(NotLightL10n.text("optional.need_seshat"))
		return false
	if _handwritten_formula_overlay == null or handwritten_math == null:
		return false
	_formula_edit_entity_id = 0
	_formula_new_world_position = world_position if world_position != Vector2.ZERO else (_board_view.get_pointer_world_position() if _board_view != null else Vector2.ZERO)
	_handwriting_return_to_editor = false
	var draft: HandwrittenFormulaDraft = HandwrittenFormulaDraft.new()
	draft.target_world_position = _formula_new_world_position
	_handwritten_formula_overlay.open_draft(draft)
	return true


func action_recognize_selected_strokes() -> bool:
	if handwritten_math == null or not handwritten_math.is_runtime_available():
		_show_error(NotLightL10n.text("optional.need_seshat"))
		return false
	if session == null or _handwritten_formula_overlay == null or handwritten_math == null:
		return false
	var selected_ids: PackedInt64Array = session.runtime.selection.get_selected_ids()
	if not _selection_contains_only_math_ink(selected_ids):
		return false
	var draft: HandwrittenFormulaDraft = BoardStrokeInkAdapter.from_selection(session.runtime, selected_ids)
	if draft.expression.is_empty():
		return false
	_formula_edit_entity_id = 0
	_formula_new_world_position = draft.target_world_position
	_handwriting_return_to_editor = false
	_handwritten_formula_overlay.open_draft(draft, true)
	return true


func action_recognize_formula_clipboard(world_position: Vector2) -> bool:
	if formula_recognition == null or not formula_recognition.runtime_installed():
		_show_error(NotLightL10n.text("optional.need_ocr"))
		return false
	if formula_recognition == null or _formula_ocr_overlay == null:
		return false
	if not ClipboardService.has_image():
		_show_error(NotLightL10n.text("formula.ocr.error.clipboard_has_no_image"))
		return false
	var image: Image = ClipboardService.read_image()
	if image == null or image.is_empty():
		_show_error(NotLightL10n.text("formula.ocr.error.clipboard_has_no_image"))
		return false
	_formula_ocr_target_world = world_position if world_position != Vector2.ZERO else (_board_view.get_pointer_world_position() if _board_view != null else Vector2.ZERO)
	_formula_ocr_source_image = Image.create_from_data(image.get_width(), image.get_height(), image.has_mipmaps(), image.get_format(), image.get_data())
	var request_id: String = formula_recognition.request_image(image)
	if request_id.is_empty():
		_formula_ocr_source_image = null
		_show_error(NotLightL10n.text("formula.ocr.error.image_too_large"))
		return false
	_formula_ocr_request_id = request_id
	_formula_ocr_overlay.open_for_image(request_id, _formula_ocr_source_image)
	var current_status: String = formula_recognition.status_key_for_request(request_id)
	if not current_status.is_empty():
		_formula_ocr_overlay.set_status_key(request_id, current_status)
	return true


func action_text_to_formula() -> bool:
	if _board_view == null or _formula_editor == null:
		return false
	var candidate: Dictionary = _board_view.get_primary_text_formula_candidate()
	if candidate.is_empty():
		return false
	var interpretation: FormulaTextInterpretation = FormulaTextInputInterpreter.interpret(str(candidate.get("text", "")))
	if not interpretation.recognized or interpretation.latex.is_empty():
		_show_error(NotLightL10n.text("formula.text_math.not_recognized"))
		return false
	_formula_edit_entity_id = 0
	_formula_new_world_position = candidate.get("world_position", _board_view.get_pointer_world_position()) as Vector2
	_formula_editor.open_editor({
		"source_latex": interpretation.latex,
		"math": interpretation.math,
		"display_mode": FormulaStore.DEFAULT_DISPLAY_MODE,
		"font_scale": FormulaStore.DEFAULT_FONT_SCALE,
		"foreground": FormulaStore.DEFAULT_FOREGROUND,
	}, true)
	return true


func action_adjust_selection_rotation() -> bool:
	if session == null or _rotation_value_overlay == null or _board_view == null:
		return false
	if session.runtime.selection.size() != 1:
		return false
	var entity_id: int = session.runtime.selection.primary_id
	if entity_id <= 0 or not session.runtime.model.contains(entity_id):
		return false
	if session.runtime.model.get_entity_type(entity_id) == BoardEntityTypes.CONNECTOR:
		return false
	_rotation_entity_id = entity_id
	_rotation_before_bounds = session.runtime.model.get_entity_bounds(entity_id)
	_rotation_before_rotation = session.runtime.model.transforms.get_rotation(entity_id)
	_rotation_value_overlay.open_value(
		"board.rotation.title",
		-180.0,
		180.0,
		1.0,
		rad_to_deg(_rotation_before_rotation),
		"ui.format.degrees"
	)
	return true


func action_toggle_board_cursor_navigation() -> bool:
	if _board_view == null:
		return false
	var enabled: bool = _board_view.toggle_cursor_navigation()
	_refresh_board_spatial_button(enabled)
	return true


func action_adjust_board_zoom() -> bool:
	if _board_view == null or _interaction_value_overlay == null:
		return false
	_interaction_value_target = InteractionValueTarget.BOARD_ZOOM
	_interaction_value_original = _board_view.target_zoom()
	_interaction_value_overlay.open_value(
		"spatial_navigation.board_zoom_title",
		NativeBoardView.MIN_ZOOM * 100.0,
		NativeBoardView.MAX_ZOOM * 100.0,
		1.0,
		_interaction_value_original * 100.0,
		"ui.format.percent_zero"
	)
	return true


func action_adjust_selection_scale() -> bool:
	if session == null or _interaction_value_overlay == null or session.runtime.selection.size() != 1:
		return false
	var entity_id: int = session.runtime.selection.primary_id
	if entity_id <= 0 or not session.runtime.model.contains(entity_id) or session.runtime.model.get_entity_type(entity_id) == BoardEntityTypes.CONNECTOR:
		return false
	_interaction_value_target = InteractionValueTarget.BOARD_SCALE
	_interaction_value_entity_id = entity_id
	_interaction_value_original = 100.0
	_interaction_value_before_bounds = session.runtime.model.get_entity_bounds(entity_id)
	_interaction_value_before_rotation = session.runtime.model.transforms.get_rotation(entity_id)
	_interaction_value_overlay.open_value("spatial_navigation.object_scale_title", 25.0, 400.0, 1.0, 100.0, "ui.format.percent_zero")
	return true


func action_move_selection_spatial() -> bool:
	if _board_view == null or _board_spatial_move_overlay == null or not _board_view.can_spatial_move_selection():
		return false
	if not _board_view.begin_spatial_move():
		return false
	_board_spatial_move_overlay.open_overlay()
	return true


func action_board_media_toggle_playback() -> bool:
	if session == null or session.runtime.selection.size() != 1:
		return false
	var entity_id: int = session.runtime.selection.primary_id
	var type_id: StringName = session.runtime.model.get_entity_type(entity_id)
	if type_id == BoardEntityTypes.VIDEO and _video_player_pool != null:
		return _video_player_pool.toggle_playback(entity_id, session.runtime.model.videos.get_asset_id(entity_id))
	if type_id == BoardEntityTypes.AUDIO and _audio_player_pool != null:
		return _audio_player_pool.toggle_playback(entity_id, session.runtime.model.audios.get_asset_id(entity_id))
	return false


func action_board_media_toggle_repeat() -> bool:
	if session == null or session.runtime.selection.size() != 1:
		return false
	var entity_id: int = session.runtime.selection.primary_id
	if entity_id <= 0 or not session.runtime.model.contains(entity_id):
		return false
	var type_id: StringName = session.runtime.model.get_entity_type(entity_id)
	if type_id == BoardEntityTypes.VIDEO and session.runtime.model.videos.contains(entity_id):
		var flags: int = session.runtime.model.videos.get_flags(entity_id)
		var enabled: bool = (flags & VideoStore.FLAG_LOOP) == 0
		if _video_player_pool != null and _video_player_pool.is_active(entity_id):
			return _video_player_pool.set_repeat_enabled(entity_id, enabled)
		flags = (flags | VideoStore.FLAG_LOOP) if enabled else (flags & ~VideoStore.FLAG_LOOP)
		return session.runtime.model.videos.set_flags(entity_id, flags)
	if type_id == BoardEntityTypes.AUDIO and session.runtime.model.audios.contains(entity_id):
		var audio_flags: int = session.runtime.model.audios.get_flags(entity_id)
		var audio_enabled: bool = (audio_flags & AudioStore.FLAG_LOOP) == 0
		if _audio_player_pool != null and _audio_player_pool.is_active(entity_id):
			return _audio_player_pool.set_repeat_enabled(entity_id, audio_enabled)
		audio_flags = (audio_flags | AudioStore.FLAG_LOOP) if audio_enabled else (audio_flags & ~AudioStore.FLAG_LOOP)
		return session.runtime.model.audios.set_flags(entity_id, audio_flags)
	return false


func action_board_media_adjust_seek() -> bool:
	return _open_board_media_value(true)


func action_board_media_adjust_volume() -> bool:
	return _open_board_media_value(false)


func action_board_media_toggle_fullscreen() -> bool:
	if session == null or session.runtime.selection.size() != 1 or _video_player_pool == null:
		return false
	var entity_id: int = session.runtime.selection.primary_id
	if entity_id <= 0 or not session.runtime.model.videos.contains(entity_id):
		return false
	if not _video_player_pool.is_active(entity_id):
		var asset_id: String = session.runtime.model.videos.get_asset_id(entity_id)
		if asset_id.is_empty() or not _video_player_pool.activate(entity_id, asset_id):
			return false
	return _video_player_pool.toggle_expanded(entity_id)


func action_board_media_close_player() -> bool:
	if session == null or session.runtime.selection.size() != 1:
		return false
	var entity_id: int = session.runtime.selection.primary_id
	if entity_id <= 0 or not session.runtime.model.contains(entity_id):
		return false
	var type_id: StringName = session.runtime.model.get_entity_type(entity_id)
	if type_id == BoardEntityTypes.VIDEO and _video_player_pool != null and _video_player_pool.is_active(entity_id):
		_video_player_pool.deactivate(entity_id)
		_refresh_context_toolbars()
		return true
	if type_id == BoardEntityTypes.AUDIO and _audio_player_pool != null and _audio_player_pool.is_active(entity_id):
		_audio_player_pool.deactivate(entity_id)
		_refresh_context_toolbars()
		return true
	return false


func action_board_pdf_previous() -> bool:
	var entity_id: int = _selected_pdf_id()
	if entity_id <= 0 or session == null:
		return false
	_show_pdf_page(session.runtime.model.pdfs.get_page_index(entity_id) - 1)
	return true


func action_board_pdf_next() -> bool:
	var entity_id: int = _selected_pdf_id()
	if entity_id <= 0 or session == null:
		return false
	_show_pdf_page(session.runtime.model.pdfs.get_page_index(entity_id) + 1)
	return true


func action_board_pdf_adjust_page() -> bool:
	var entity_id: int = _selected_pdf_id()
	if entity_id <= 0 or session == null or _interaction_value_overlay == null:
		return false
	var count: int = session.runtime.model.pdfs.get_page_count(entity_id)
	if count <= 1:
		return false
	_interaction_value_target = InteractionValueTarget.PDF_PAGE
	_interaction_value_entity_id = entity_id
	_interaction_value_before_pdf_page = session.runtime.model.pdfs.get_page_index(entity_id)
	_interaction_value_original = float(_interaction_value_before_pdf_page + 1)
	_interaction_value_overlay.open_value("board.media.pdf_page_title", 1.0, float(count), 1.0, _interaction_value_original, "ui.format.integer")
	return true


func _open_board_media_value(seek: bool) -> bool:
	if session == null or session.runtime.selection.size() != 1 or _interaction_value_overlay == null:
		return false
	var entity_id: int = session.runtime.selection.primary_id
	var type_id: StringName = session.runtime.model.get_entity_type(entity_id)
	var duration: float = 0.0
	var current: float = 0.0
	if type_id == BoardEntityTypes.VIDEO and _video_player_pool != null and _video_player_pool.is_active(entity_id):
		duration = _video_player_pool.playback_duration(entity_id)
		current = _video_player_pool.playback_position(entity_id) if seek else _video_player_pool.volume_normalized(entity_id) * 100.0
		_interaction_value_target = InteractionValueTarget.VIDEO_SEEK if seek else InteractionValueTarget.VIDEO_VOLUME
	elif type_id == BoardEntityTypes.AUDIO and _audio_player_pool != null and _audio_player_pool.is_active(entity_id):
		duration = _audio_player_pool.playback_duration(entity_id)
		current = _audio_player_pool.playback_position(entity_id) if seek else _audio_player_pool.volume_normalized(entity_id) * 100.0
		_interaction_value_target = InteractionValueTarget.AUDIO_SEEK if seek else InteractionValueTarget.AUDIO_VOLUME
	else:
		return false
	_interaction_value_entity_id = entity_id
	_interaction_value_original = current
	if seek:
		if duration <= 0.01:
			_reset_interaction_value_target()
			return false
		_interaction_value_overlay.open_media_time("board.media.seek_title", duration, current, 0.25)
	else:
		_interaction_value_overlay.open_value("board.media.volume_title", 0.0, 100.0, 1.0, current, "ui.format.percent_zero")
	return true


func action_formula_open_reference(spatial_mode: bool = true) -> bool:
	if _formula_editor == null or not _formula_editor.visible or _latex_reference_panel == null:
		return false
	_latex_reference_panel.toggle(spatial_mode)
	return true


func action_formula_open_handwriting() -> bool:
	if _formula_editor == null or not _formula_editor.visible:
		return false
	_on_formula_editor_handwriting_requested()
	return _handwritten_formula_overlay != null and _handwritten_formula_overlay.is_open()


func action_handwriting_commit() -> bool:
	return _handwritten_formula_overlay != null and _handwritten_formula_overlay.action_commit()


func action_handwriting_recognize() -> bool:
	return _handwritten_formula_overlay != null and _handwritten_formula_overlay.action_recognize()


func action_handwriting_undo_stroke() -> bool:
	return _handwritten_formula_overlay != null and _handwritten_formula_overlay.action_undo_stroke()


func action_handwriting_clear() -> bool:
	return _handwritten_formula_overlay != null and _handwritten_formula_overlay.action_clear()


func action_handwriting_toggle_reference() -> bool:
	if _handwritten_formula_overlay == null or not _handwritten_formula_overlay.is_open() or _latex_reference_panel == null:
		return false
	if _latex_reference_panel.is_open() and _latex_reference_panel.is_compact_mode():
		_latex_reference_panel.close()
		return true
	_update_formula_companion_layout(true)
	_latex_reference_panel.open_compact()
	_update_formula_companion_layout()
	return true


func action_handwriting_focus_source() -> bool:
	return _handwritten_formula_overlay != null and _handwritten_formula_overlay.action_focus_source()


func action_handwriting_toggle_disposition() -> bool:
	return _handwritten_formula_overlay != null and _handwritten_formula_overlay.action_toggle_disposition()


func action_handwriting_cancel() -> bool:
	return _handwritten_formula_overlay != null and _handwritten_formula_overlay.action_cancel()


func action_formula_reference_insert_current() -> bool:
	return _latex_reference_panel != null and _latex_reference_panel.activate_current_entry()


func action_formula_reference_focus_search() -> bool:
	return _latex_reference_panel != null and _latex_reference_panel.focus_search()


func action_formula_reference_close() -> bool:
	if _latex_reference_panel == null or not _latex_reference_panel.is_open():
		return false
	_latex_reference_panel.close()
	return true


func action_formula_reference_toggle_mode() -> bool:
	return _latex_reference_panel != null and _latex_reference_panel.toggle_mode()


func action_formula_paste_as_text() -> bool:
	return _possible_formula_paste_dialog != null and _possible_formula_paste_dialog.request_paste_as_text()


func action_formula_paste_direct() -> bool:
	return _possible_formula_paste_dialog != null and _possible_formula_paste_dialog.request_paste_as_formula()


func action_formula_paste_edit() -> bool:
	return _possible_formula_paste_dialog != null and _possible_formula_paste_dialog.request_edit_formula()


func action_formula_paste_cancel() -> bool:
	return _possible_formula_paste_dialog != null and _possible_formula_paste_dialog.request_cancel()


func action_formula_apply() -> bool:
	return _formula_editor != null and _formula_editor.action_apply()


func action_formula_cancel() -> bool:
	return _formula_editor != null and _formula_editor.action_cancel()


func action_formula_recognize_clipboard() -> bool:
	return _formula_editor != null and _formula_editor.action_recognize_clipboard()


func action_formula_copy_latex() -> bool:
	if _formula_editor != null and _formula_editor.visible:
		return _formula_editor.action_copy_latex()
	return _copy_selected_formula_latex_action()


func action_formula_focus_source() -> bool:
	if _formula_editor != null and _formula_editor.visible:
		return _formula_editor.action_focus_source()
	var entity_id: int = _selected_formula_id()
	if entity_id <= 0:
		return false
	_on_formula_edit_requested(entity_id)
	return _formula_editor != null and _formula_editor.visible


func action_formula_set_display_mode(mode: int) -> bool:
	if _formula_editor != null and _formula_editor.visible:
		return _formula_editor.action_set_display_mode(mode)
	return _change_selected_formula_mode(mode)


func action_formula_open_color() -> bool:
	if _formula_editor != null and _formula_editor.visible:
		return _formula_editor.action_open_color_picker()
	var entity_id: int = _selected_formula_id()
	if session == null or entity_id <= 0:
		return false
	var anchor: Rect2 = _text_toolbar_anchor
	if not anchor.has_area():
		anchor = Rect2(get_viewport().get_mouse_position(), Vector2.ONE)
	_open_formula_object_color_popover(anchor, session.runtime.model.formulas.get_foreground(entity_id))
	return _color_popover != null and _color_popover.visible


func action_formula_adjust_scale() -> bool:
	if _formula_value_overlay == null:
		return false
	_reset_formula_scale_target()
	if _formula_editor != null and _formula_editor.visible:
		_formula_scale_target = FormulaScaleTarget.EDITOR
		_formula_scale_original = _formula_editor.get_scale_value()
	else:
		var entity_id: int = _selected_formula_id()
		if session == null or entity_id <= 0:
			return false
		_formula_scale_target = FormulaScaleTarget.SELECTED_FORMULA
		_formula_scale_entity_id = entity_id
		_formula_scale_before_record = session.runtime.model.formulas.get_record(entity_id).duplicate(true)
		_formula_scale_original = float(_formula_scale_before_record.get("font_scale", FormulaStore.DEFAULT_FONT_SCALE))
	_formula_value_overlay.open_value(
		"formula.editor.scale",
		FormulaStore.MIN_FONT_SCALE,
		FormulaStore.MAX_FONT_SCALE,
		0.05,
		_formula_scale_original,
		"ui.format.scale_two_decimals"
	)
	return true


func action_import_image(world_position: Vector2) -> bool:
	if _image_import_dialog == null:
		return false
	_image_import_target_world = world_position
	_image_import_dialog.popup_centered_ratio(0.72)
	return true


func action_import_pdf(world_position: Vector2) -> bool:
	if _pdf_import_dialog == null:
		return false
	_pdf_import_target_world = world_position
	_pdf_import_dialog.popup_centered_ratio(0.72)
	return true


func action_import_video(world_position: Vector2) -> bool:
	if _video_import_dialog == null:
		return false
	_video_import_target_world = world_position
	_video_import_dialog.popup_centered_ratio(0.72)
	return true


func action_import_audio(world_position: Vector2) -> bool:
	if _audio_import_dialog == null:
		return false
	_audio_import_target_world = world_position
	_audio_import_dialog.popup_centered_ratio(0.72)
	return true


func action_record_voice(world_position: Vector2) -> bool:
	if voice_recording == null:
		return false
	_voice_record_target_world = world_position
	_voice_record_has_explicit_target = true
	_toggle_voice_recording()
	return true


func action_paste(world_position: Vector2) -> bool:
	_paste_from_system_clipboard_at(world_position)
	return true


func action_open_clipboard_history(world_position: Vector2) -> bool:
	if _clipboard_history_overlay == null or _board_view == null:
		return false
	ClipboardService.capture_current()
	var target: Vector2 = world_position if world_position != Vector2.ZERO else _board_view.get_pointer_world_position()
	return _clipboard_history_overlay.open_history(ClipboardService.history_snapshot(), target)


func action_copy_selection() -> bool:
	return _copy_selection_semantic()


func action_copy_objects() -> bool:
	return _board_view != null and _board_view.copy_selection()


func action_copy_primary_latex() -> bool:
	if session == null:
		return false
	var entity_id: int = session.runtime.selection.primary_id
	if entity_id <= 0 or not session.runtime.model.formulas.contains(entity_id):
		return false
	ClipboardService.copy_text(session.runtime.model.formulas.get_source(entity_id))
	return true


func action_copy_primary_sha256() -> bool:
	if session == null or asset_library == null:
		return false
	var entity_id: int = session.runtime.selection.primary_id
	var asset_id: String = _asset_id_for_board_entity(entity_id)
	if asset_id.is_empty():
		return false
	var asset: Dictionary = asset_library.get_asset(asset_id)
	var hash_sha256: String = str(asset.get("hash_sha256", "")).strip_edges().to_lower()
	if hash_sha256.is_empty():
		return false
	return ClipboardService.copy_text(hash_sha256)


func action_duplicate_selection() -> bool:
	return _board_view != null and _board_view.duplicate_selection()


func action_delete_selection() -> bool:
	if _board_view == null or session == null or session.runtime.selection.size() <= 0:
		return false
	_board_view.delete_selection()
	return true


func action_back_to_hub() -> bool:
	if not finish_embedded_if_active():
		return false
	back_requested.emit()
	return true


func show_action_error(localized_message_key: String, values: Dictionary = {}) -> void:
	if localized_message_key.is_empty():
		return
	_show_error(NotLightL10n.text(localized_message_key, values))


func action_open_ai(docked: bool = false) -> bool:
	if not is_visible_in_tree() or session == null or session.current_board_id.is_empty() or _board_view == null:
		return false
	if _board_view.is_spatial_input_suspended() and (_ai_panel == null or not _ai_panel.visible):
		return false
	_board_view.commit_active_editor()
	if _ai_panel == null:
		_ai_preview = NotLightContentPreview.new()
		add_child(_ai_preview)
		_ai_preview.hide()
		_ai_panel = NotLightAiPanel.new()
		add_child(_ai_panel)
		_ai_panel.configure(session, _board_view, _ai_preview, formula_render)
		_ai_panel.visibility_changed.connect(_sync_spatial_input_ownership)
		_ai_panel.mouse_entered.connect(_sync_spatial_input_ownership)
		_ai_panel.mouse_exited.connect(_sync_spatial_input_ownership)
		_ai_panel.interaction_region_changed.connect(_sync_spatial_input_ownership)
		get_viewport().gui_focus_changed.connect(_on_ai_focus_changed)
	_ai_panel.open_panel(docked, _board_view.get_pointer_screen_position())
	_sync_spatial_input_ownership()
	return true


func _on_ai_focus_changed(_focused: Control) -> void:
	_sync_spatial_input_ownership()


func _on_ai_screen_visibility() -> void:
	if not is_visible_in_tree() and _ai_panel != null:
		_ai_panel.reset_board()


func _toggle_ai_dock() -> void:
	if _ai_panel != null and _ai_panel.visible:
		_ai_panel.close_panel()
	else:
		action_open_ai(true)


func _input(event: InputEvent) -> void:
	if is_instance_valid(_space_editor):
		if event is InputEventKey:
			var inner_key: InputEventKey = event as InputEventKey
			if _space_editor.handle_key(inner_key):
				get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_transform_panel) and _transform_panel.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			_transform_panel.cancel()
			get_viewport().set_input_as_handled()
		return
	if _ai_panel != null and _ai_panel.handle_reading_zoom(event):
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_visual_editor) and _visual_editor.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			_visual_editor.dismiss()
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_rich_editor) and _rich_editor.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			_rich_editor._dismiss()
			get_viewport().set_input_as_handled()
		return
	if _formula_ocr_overlay != null and _formula_ocr_overlay.is_open():
		if event is InputEventKey:
			var overlay_key: InputEventKey = event as InputEventKey
			if overlay_key.pressed and not overlay_key.echo and overlay_key.keycode == KEY_ESCAPE:
				_on_formula_ocr_cancel_requested(_formula_ocr_overlay.active_request_id())
				get_viewport().set_input_as_handled()
		return
	# Modal value overlays own their input completely. Do this before Formula
	# Editor shortcuts and before the global Pie gets a chance to open: otherwise
	# Space intended for value confirmation can be stolen by another interaction
	# layer, and Esc can accidentally close the whole Formula Editor.
	if _formula_value_overlay != null and _formula_value_overlay.is_open():
		return
	if _drawing_value_overlay != null and _drawing_value_overlay.is_open():
		return
	if _rotation_value_overlay != null and _rotation_value_overlay.is_open():
		return
	# The LaTeX reference owns only explicit navigation/Escape. Space deliberately
	# stays unconsumed so AppRoot can open the reference-specific semantic Pie; a
	# hovered entry is merely context until the player chooses Insert.
	if _latex_reference_panel != null and _latex_reference_panel.is_open():
		if _latex_reference_panel.handle_input(event):
			get_viewport().set_input_as_handled()
			return
	if _formula_editor != null and _formula_editor.visible and event is InputEventKey:
		var formula_key: InputEventKey = event as InputEventKey
		if formula_key.pressed and not formula_key.echo:
			var formula_command: bool = formula_key.ctrl_pressed or formula_key.meta_pressed
			if formula_key.keycode == KEY_ESCAPE:
				_formula_editor.action_cancel()
				get_viewport().set_input_as_handled()
				return
			if formula_command and formula_key.keycode == KEY_ENTER:
				_formula_editor.action_apply()
				get_viewport().set_input_as_handled()
				return
			if formula_command and formula_key.alt_pressed and formula_key.keycode == KEY_V:
				_formula_editor.action_recognize_clipboard()
				get_viewport().set_input_as_handled()
				return
	if _clipboard_history_overlay != null and _clipboard_history_overlay.is_open():
		return
	if _command_history_overlay != null and _command_history_overlay.is_open():
		if _command_history_overlay.handle_input(event):
			get_viewport().set_input_as_handled()
		return
	var ai_owns_input: bool = _ai_panel != null and _ai_panel.visible and (_ai_panel.owns_focus() or _ai_panel.is_pointer_over())
	if not ai_owns_input and _handle_history_hold_input(event):
		get_viewport().set_input_as_handled()
		return
	if _asset_preview != null and _asset_preview.visible:
		return
	# Ctrl/Command+F is a board-level shortcut and must win even when an inline
	# text editor or LineEdit currently owns GUI focus. _input runs before the GUI
	# consumes text-editing shortcuts. Other board commands use the ownership guard below.
	if event is not InputEventKey:
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	if is_visible_in_tree() and (key_event.ctrl_pressed or key_event.meta_pressed) and not key_event.alt_pressed:
		var panel_key: Key = _physical_keycode(key_event)
		if panel_key in [KEY_J, KEY_K, KEY_L, KEY_SEMICOLON]:
			_open_workspace_panel([KEY_J, KEY_K, KEY_L, KEY_SEMICOLON].find(panel_key), key_event.shift_pressed)
			get_viewport().set_input_as_handled()
			return
	if _navigator != null and _navigator.visible and key_event.keycode == KEY_ESCAPE:
		_navigator.hide()
		_board_view.grab_focus()
		_sync_spatial_input_ownership()
		get_viewport().set_input_as_handled()
		return
	if key_event.keycode == KEY_ESCAPE and _module_picker_open:
		_set_module_picker_open(false)
		get_viewport().set_input_as_handled()
		return
	if _ai_panel != null and _ai_panel.visible:
		if key_event.keycode == KEY_ESCAPE:
			_ai_panel.handle_escape()
			get_viewport().set_input_as_handled()
			return
		if _ai_panel.owns_focus() or _ai_panel.is_pointer_over():
			return
	if (key_event.ctrl_pressed or key_event.meta_pressed) and _physical_keycode(key_event) == KEY_F:
		_toggle_board_search()
		get_viewport().set_input_as_handled()
		return
	if is_visible_in_tree() and _board_view != null and not _board_view.is_spatial_input_suspended() and not _board_view.is_text_editor_active() and not _active_text_input_has_focus() and (key_event.ctrl_pressed or key_event.meta_pressed) and key_event.shift_pressed and _physical_keycode(key_event) == KEY_V:
		if key_event.alt_pressed:
			action_open_clipboard_history(_board_view.get_pointer_world_position())
		else:
			_open_special_paste(_board_view.get_pointer_world_position())
		get_viewport().set_input_as_handled()
		return
	if _handle_board_keyboard_shortcut(key_event):
		get_viewport().set_input_as_handled()


func _handle_board_keyboard_shortcut(event: InputEventKey) -> bool:
	# Capture only when the board owns input. GUI text editing and modal/pie
	# workspaces retain their own undo and keyboard semantics.
	if not is_visible_in_tree() or session == null or _board_view == null:
		return false
	if _board_view.is_spatial_input_suspended() or _active_text_input_has_focus() or _board_view.is_text_editor_active():
		return false
	if event.alt_pressed:
		return false
	var key: Key = _physical_keycode(event)
	var command: bool = event.ctrl_pressed or event.meta_pressed
	if command:
		# Prefer explicit Latin layout keys (e.g. QWERTZ), otherwise use the
		# physical position so Cyrillic keyboard layouts work as well.
		if event.keycode == KEY_Z or event.keycode == KEY_Y:
			key = event.keycode
		if key == KEY_G:
			_change_selected_group(1 if event.shift_pressed else 0)
			return true
		if key == KEY_Z:
			if event.shift_pressed:
				action_redo()
			else:
				action_undo()
			return true
		if key == KEY_Y:
			action_redo()
			return true
		return false
	if event.shift_pressed:
		return false
	match key:
		KEY_U:
			_toggle_main_ui()
		KEY_V, KEY_1:
			_set_active_tool(BoardToolController.TOOL_SELECT)
		KEY_H, KEY_2:
			_last_text_tap_msec = -100000
			_set_active_tool(BoardToolController.TOOL_HAND)
		KEY_T:
			_handle_text_shortcut()
		KEY_3:
			_last_text_tap_msec = -100000
			_set_active_tool(BoardToolController.TOOL_TEXT)
		KEY_B, KEY_4:
			_set_active_tool(BoardToolController.TOOL_DRAW)
		KEY_M, KEY_5:
			_set_active_tool(BoardToolController.TOOL_FORMULA)
		_:
			return false
	return true


# Presentation chrome is a transient view preference, not a document mutation.
func _toggle_main_ui() -> void:
	_main_ui_hidden = not _main_ui_hidden
	if _drawing_palette != null:
		if _main_ui_hidden:
			_drawing_palette_restore = _drawing_palette.visible
			_drawing_palette.hide()
		else:
			_drawing_palette.set_tool_active(_drawing_palette_restore and session.runtime.tools.active_tool_id == BoardToolController.TOOL_DRAW, size, _tool_rail.get_global_rect())
	for panel: Control in [_top_panel, _tool_rail, _utility_panel, _status_panel]:
		if panel != null:
			panel.visible = not _main_ui_hidden
	_update_bottom_layout()
	if _main_ui_hidden and not _focus_hint_shown:
		_focus_hint_shown = true
		_show_info(NotLightL10n.text("board.focus.restore_hint"))


func _handle_history_hold_input(event: InputEvent) -> bool:
	if event is not InputEventKey:
		return false
	var key_event: InputEventKey = event as InputEventKey
	if key_event.ctrl_pressed or key_event.meta_pressed or key_event.alt_pressed:
		return false
	var physical_key: Key = _physical_keycode(key_event)
	if physical_key != KEY_Z and physical_key != KEY_Y:
		return false
	if _active_text_input_has_focus():
		return false
	if key_event.pressed:
		if key_event.echo:
			return true
		if not _can_open_command_history_overlay():
			return false
		_history_hold_keycode = physical_key
		_history_hold_key_down = true
		if _history_hold_timer != null:
			_history_hold_timer.start(HISTORY_HOLD_SECONDS)
		return true
	if _history_hold_key_down and physical_key == _history_hold_keycode:
		_history_hold_key_down = false
		_history_hold_keycode = KEY_NONE
		if _history_hold_timer != null:
			_history_hold_timer.stop()
		return true
	return false


func _physical_keycode(event: InputEventKey) -> Key:
	return event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode


func _active_text_input_has_focus() -> bool:
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused == null or not focused.is_inside_tree() or not focused.is_visible_in_tree():
		return false
	return focused is LineEdit or focused is TextEdit


func _can_open_command_history_overlay() -> bool:
	if session == null or _board_view == null:
		return false
	if _asset_preview != null and _asset_preview.visible:
		return false
	if _notes_workspace != null and _notes_workspace.visible:
		return false
	# Settings is a first-class Pie context; do not block the global interaction
	# layer merely because that overlay is visible.
	if _formula_editor != null and _formula_editor.visible:
		return false
	if _possible_formula_paste_dialog != null and _possible_formula_paste_dialog.visible:
		return false
	if _library_drawer_open or _module_picker_open:
		return false
	if _board_search_panel != null and _board_search_panel.is_open():
		return false
	return true


func _on_history_hold_timeout() -> void:
	if not _history_hold_key_down or _command_history_overlay == null or session == null:
		return
	var direction: CommandHistoryOverlay.Direction = CommandHistoryOverlay.Direction.UNDO if _history_hold_keycode == KEY_Z else CommandHistoryOverlay.Direction.REDO
	var labels: PackedStringArray = (
		session.runtime.commands.get_recent_undo_labels(HISTORY_VISIBLE_COMMANDS)
		if direction == CommandHistoryOverlay.Direction.UNDO
		else session.runtime.commands.get_recent_redo_labels(HISTORY_VISIBLE_COMMANDS)
	)
	if labels.is_empty():
		return
	_board_view.commit_active_editor()
	_command_history_overlay.open_history(direction, labels)


func _on_history_steps_committed(direction: CommandHistoryOverlay.Direction, steps: int) -> void:
	_history_hold_key_down = false
	_history_hold_keycode = KEY_NONE
	if _history_hold_timer != null:
		_history_hold_timer.stop()
	if session == null or _board_view == null:
		return
	_board_view.commit_active_editor()
	var count: int = clampi(steps, 1, HISTORY_VISIBLE_COMMANDS)
	for _index: int in range(count):
		var succeeded: bool = session.undo() if direction == CommandHistoryOverlay.Direction.UNDO else session.redo()
		if not succeeded:
			break


func _on_history_overlay_cancelled() -> void:
	_history_hold_key_down = false
	_history_hold_keycode = KEY_NONE
	if _history_hold_timer != null:
		_history_hold_timer.stop()


func _unhandled_key_input(event: InputEvent) -> void:
	if is_instance_valid(_space_editor):
		return
	if is_instance_valid(_transform_panel) and _transform_panel.visible:
		return
	if is_instance_valid(_visual_editor) and _visual_editor.visible:
		return
	if is_instance_valid(_rich_editor) and _rich_editor.visible:
		return
	if _asset_preview != null and _asset_preview.visible:
		return
	if _notes_workspace != null and _notes_workspace.visible:
		return
	if _spatial_library != null and _spatial_library.is_open():
		return
	if event is not InputEventKey:
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	var command_modifier: bool = key_event.ctrl_pressed or key_event.meta_pressed
	# Ctrl/Command+F is captured in _input() so focused LineEdit/TextEdit controls
	# cannot swallow it. Escape remains here because the focused search LineEdit
	# does not consume it before unhandled key input.
	if _ai_panel != null and _ai_panel.visible and (_ai_panel.owns_focus() or _ai_panel.is_pointer_over()):
		return
	if key_event.keycode == KEY_ESCAPE and _board_search_panel != null and _board_search_panel.is_open():
		_board_search_panel.close_panel()
		get_viewport().set_input_as_handled()
		return
	if key_event.keycode == KEY_ESCAPE and _module_picker_open:
		_set_module_picker_open(false)
		get_viewport().set_input_as_handled()
		return
	if key_event.keycode == KEY_ESCAPE and _color_popover != null and _color_popover.visible:
		_close_color_popover()
		get_viewport().set_input_as_handled()
		return
	if key_event.keycode == KEY_ESCAPE and _formula_editor != null and _formula_editor.visible:
		_discard_formula_draft()
		get_viewport().set_input_as_handled()
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused is LineEdit or focused is TextEdit:
		return
	if key_event.keycode == KEY_ESCAPE and _board_view.cancel_visual_interaction():
		_reposition_context_toolbars()
		get_viewport().set_input_as_handled()
		return
	if key_event.keycode == KEY_ESCAPE:
		if _formula_editor != null and _formula_editor.visible:
			_discard_formula_draft()
		elif _library_drawer_open:
			_set_library_drawer_open(false)
		elif _settings_dialog != null and _settings_dialog.visible:
			_settings_dialog.close_dialog()
		else:
			_open_settings_dialog()
		get_viewport().set_input_as_handled()
		return
	if command_modifier and key_event.keycode == KEY_C:
		_board_view.copy_selection()
		get_viewport().set_input_as_handled()
		return
	if command_modifier and key_event.alt_pressed and key_event.shift_pressed and key_event.keycode == KEY_V:
		if _board_view.is_spatial_input_suspended():
			return
		action_open_clipboard_history(_board_view.get_pointer_world_position())
		get_viewport().set_input_as_handled()
		return
	if command_modifier and key_event.alt_pressed and key_event.keycode == KEY_V:
		action_recognize_formula_clipboard(_board_view.get_pointer_world_position() if _board_view != null else Vector2.ZERO)
		get_viewport().set_input_as_handled()
		return
	if command_modifier and key_event.keycode == KEY_V:
		if key_event.shift_pressed:
			if _board_view.is_spatial_input_suspended():
				return
			_open_special_paste(_board_view.get_pointer_world_position() if _board_view != null else Vector2.ZERO)
		else:
			_paste_from_system_clipboard()
		get_viewport().set_input_as_handled()
		return
	if command_modifier and key_event.keycode == KEY_D:
		_board_view.duplicate_selection()
		get_viewport().set_input_as_handled()
		return
	if command_modifier and key_event.keycode == KEY_S:
		_save_now()
		get_viewport().set_input_as_handled()
		return
	if not command_modifier:
		match key_event.keycode:
			KEY_L:
				_set_library_drawer_open(not _library_drawer_open)
			KEY_N:
				_open_notes_browser()
			KEY_I:
				_open_image_import_dialog()
			KEY_F:
				if not _board_view.focus_single_selection():
					return
			_:
				return
		get_viewport().set_input_as_handled()


func _handle_text_shortcut() -> void:
	var now_msec: int = Time.get_ticks_msec()
	var is_double_tap: bool = now_msec - _last_text_tap_msec <= TEXT_DOUBLE_TAP_MSEC
	_set_active_tool(BoardToolController.TOOL_TEXT)
	if is_double_tap and _board_view != null:
		_last_text_tap_msec = -100000
		_board_view.create_text_block_at(_board_view.get_pointer_world_position(), true)
	else:
		_last_text_tap_msec = now_msec


func _build_ui() -> void:
	_board_view = NativeBoardView.new()
	_board_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_board_view.view_state_changed.connect(_on_view_state_changed)
	_board_view.zoom_changed.connect(_on_zoom_changed)
	_board_view.first_interaction.connect(_hide_welcome)
	_board_view.text_editor_state_changed.connect(_on_text_editor_state_changed)
	_board_view.text_editor_format_changed.connect(_on_text_editor_format_changed)
	_board_view.context_anchor_changed.connect(_on_context_anchor_changed)
	_board_view.video_open_requested.connect(_open_board_video)
	_board_view.audio_open_requested.connect(_open_board_audio)
	_board_view.formula_create_requested.connect(_on_formula_create_requested)
	_board_view.drawing_started.connect(_on_drawing_started)
	_board_view.visual_interaction_changed.connect(_update_hint_text)
	_board_view.formula_edit_requested.connect(_on_formula_edit_requested)
	_board_view.module_open_requested.connect(_on_module_open_requested)
	_board_view.note_open_requested.connect(_open_board_note)
	add_child(_board_view)
	_build_module_surface_pool()
	_build_note_surface_pool()
	_build_welcome_panel()
	_build_top_bar()
	_build_tool_rail()
	_build_board_utilities()
	_build_asset_library_drawer()
	_build_module_picker()
	_build_workspace_navigator()
	_build_board_search_panel()
	_build_text_context_toolbar()
	_build_connector_context_toolbar()
	_build_image_context_toolbar()
	_build_pdf_context_toolbar()
	_build_video_context_toolbar()
	_build_audio_context_toolbar()
	_build_stroke_context_toolbar()
	_build_formula_context_toolbar()
	_build_rich_context_toolbar()
	_build_group_toolbar()
	# Control hit testing follows tree order, not CanvasItem.z_index.
	# Keep contextual tools after board surfaces but before the fixed chrome.
	for toolbar: Control in [_text_toolbar, _connector_toolbar, _image_toolbar, _pdf_toolbar, _video_toolbar, _audio_toolbar, _stroke_toolbar, _formula_toolbar, _rich_toolbar, _group_toolbar]:
		move_child(toolbar, _board_view.get_index() + 1)
	_build_formula_computation_result_panel()
	_build_drawing_palette()
	_build_color_popover()
	_build_formula_editor_panel()
	_build_latex_reference_panel()
	_build_status_controls()
	_build_hint()
	_build_video_player()
	_build_audio_player()
	_build_voice_recording_panel()
	_feed = VideoFeedOverlay.new()
	_feed.closed.connect(_on_feed_closed)
	_feed.info_requested.connect(_show_info)
	_feed.error_requested.connect(_show_error)
	_feed.place_resource_requested.connect(_on_extracted_resource_place_requested)
	add_child(_feed)
	_spatial_library = SpatialResourceLibraryOverlay.new()
	_spatial_library.closed.connect(_on_spatial_library_closed)
	_spatial_library.asset_preview_requested.connect(_open_asset_preview)
	_spatial_library.error_requested.connect(_show_error)
	add_child(_spatial_library)
	_resource_graph = ResourceGraphOverlay.new()
	_resource_graph.closed.connect(_on_resource_graph_closed)
	_resource_graph.asset_preview_requested.connect(_open_asset_preview)
	_resource_graph.error_requested.connect(_show_error)
	add_child(_resource_graph)
	_asset_preview = AssetPreviewOverlay.new()
	_asset_preview.closed.connect(_on_asset_preview_closed)
	_asset_preview.info_requested.connect(_show_info)
	_asset_preview.error_requested.connect(_show_error)
	_asset_preview.place_resource_requested.connect(_on_extracted_resource_place_requested)
	add_child(_asset_preview)
	_notes_workspace = NoteWorkspaceOverlay.new()
	_notes_workspace.closed.connect(_on_notes_workspace_closed)
	_notes_workspace.note_insert_requested.connect(_place_note_from_workspace)
	_notes_workspace.note_workspace_insert_requested.connect(_place_note_workspace_from_workspace)
	_notes_workspace.error_requested.connect(_show_error)
	_notes_workspace.asset_preview_requested.connect(_open_asset_preview)
	_notes_workspace.video_extract_requested.connect(_on_note_video_extract_requested)
	add_child(_notes_workspace)
	_bind_spatial_input_ownership_control(_library_drawer)
	_bind_spatial_input_ownership_control(_module_picker)
	_bind_spatial_input_ownership_control(_board_search_panel)
	_bind_spatial_input_ownership_control(_color_popover)
	_bind_spatial_input_ownership_control(_formula_editor)
	_bind_spatial_input_ownership_control(_latex_reference_panel)
	_bind_spatial_input_ownership_control(_feed)
	_bind_spatial_input_ownership_control(_spatial_library)
	_bind_spatial_input_ownership_control(_resource_graph)
	_bind_spatial_input_ownership_control(_asset_preview)
	_bind_spatial_input_ownership_control(_notes_workspace)
	call_deferred("_sync_spatial_input_ownership")




func set_global_spatial_input_suspended(suspended: bool) -> void:
	if _global_spatial_input_suspended == suspended:
		return
	_global_spatial_input_suspended = suspended
	_sync_spatial_input_ownership()


func _bind_spatial_input_ownership_control(control: Control) -> void:
	if control == null:
		return
	if not control.visibility_changed.is_connected(_sync_spatial_input_ownership):
		control.visibility_changed.connect(_sync_spatial_input_ownership)


func _bind_spatial_input_ownership_window(window: Window) -> void:
	if window == null:
		return
	if not window.visibility_changed.is_connected(_sync_spatial_input_ownership):
		window.visibility_changed.connect(_sync_spatial_input_ownership)


func _sync_spatial_input_ownership() -> void:
	if _syncing_spatial_ownership:
		if not _spatial_sync_queued:
			_spatial_sync_queued = true
			_flush_spatial_input_ownership.call_deferred()
		return
	_syncing_spatial_ownership = true
	# Cursor-driven spatial movement is an input mode, not background animation.
	# Only the uppermost interactive surface may sample pointer position; otherwise a
	# board/graph/library can drift while the same cursor is being used in an overlay.
	var formula_reference_open: bool = _latex_reference_panel != null and _latex_reference_panel.is_open()
	var formula_paste_open: bool = _possible_formula_paste_dialog != null and _possible_formula_paste_dialog.visible
	var formula_editor_open: bool = _formula_editor != null and _formula_editor.visible
	var feed_open: bool = _feed != null and _feed.is_open()
	var settings_open: bool = _settings_dialog != null and _settings_dialog.visible
	var search_open: bool = _board_search_panel != null and _board_search_panel.is_open()
	var formula_ocr_open: bool = _formula_ocr_overlay != null and _formula_ocr_overlay.is_open()
	var handwriting_open: bool = _handwritten_formula_overlay != null and _handwritten_formula_overlay.is_open()
	var spatial_move_open: bool = _board_spatial_move_overlay != null and _board_spatial_move_overlay.is_open()
	var value_overlay_open: bool = (
		(_drawing_value_overlay != null and _drawing_value_overlay.is_open())
		or (_formula_value_overlay != null and _formula_value_overlay.is_open())
		or (_rotation_value_overlay != null and _rotation_value_overlay.is_open())
		or (_interaction_value_overlay != null and _interaction_value_overlay.is_open())
	)
	var transient_overlay_open: bool = (
		(is_instance_valid(_rich_editor) and _rich_editor.visible)
		or (is_instance_valid(_visual_editor) and _visual_editor.visible)
		or (_command_history_overlay != null and _command_history_overlay.visible)
		or (_clipboard_history_overlay != null and _clipboard_history_overlay.visible)
		or (_color_popover != null and _color_popover.visible)
		or (_formula_compute_panel != null and _formula_compute_panel.visible)
		or (_microphone_permission_dialog != null and _microphone_permission_dialog.visible)
		or (_voice_record_panel != null and _voice_record_panel.visible)
	)
	var global_modal_open: bool = _global_spatial_input_suspended or feed_open or formula_reference_open or formula_paste_open or formula_editor_open or settings_open or search_open or formula_ocr_open or handwriting_open or spatial_move_open or value_overlay_open or transient_overlay_open
	var preview_open: bool = _asset_preview != null and _asset_preview.visible
	var notes_open: bool = _notes_workspace != null and _notes_workspace.visible
	var graph_open: bool = _resource_graph != null and _resource_graph.is_open()
	var spatial_open: bool = _spatial_library != null and _spatial_library.is_open()
	var library_surface_visible: bool = _library_drawer != null and _library_drawer.visible
	var module_surface_visible: bool = _module_picker != null and _module_picker.visible

	var notes_owns_pointer: bool = notes_open and not preview_open and not global_modal_open
	var graph_owns_pointer: bool = graph_open and not notes_open and not preview_open and not global_modal_open
	var spatial_owns_pointer: bool = spatial_open and not graph_open and not notes_open and not preview_open and not global_modal_open
	var library_owns_pointer: bool = _library_drawer_open and library_surface_visible and not spatial_open and not graph_open and not notes_open and not preview_open and not global_modal_open
	var modules_own_pointer: bool = _module_picker_open and module_surface_visible and not spatial_open and not graph_open and not notes_open and not preview_open and not global_modal_open

	if _board_view != null:
		var board_blocked: bool = global_modal_open or preview_open or notes_open or graph_open or spatial_open or library_surface_visible or module_surface_visible or (_navigator != null and _navigator.visible) or is_instance_valid(_space_editor)
		# AI is a non-modal overlay: freeze cursor-driven navigation only over it.
		var ai_pointer: bool = _ai_panel != null and _ai_panel.is_pointer_over()
		var ai_focus: bool = _ai_panel != null and _ai_panel.owns_focus()
		_board_view.set_navigation_only(is_instance_valid(_transform_panel) and _transform_panel.visible)
		_board_view.set_embedded_input_blocked(is_instance_valid(_space_editor))
		_board_view.set_external_keyboard_input_owned(is_instance_valid(_space_editor) or (_navigator != null and _navigator.visible) or ai_pointer or ai_focus or (is_instance_valid(_transform_panel) and _transform_panel.visible) or (is_instance_valid(_rich_editor) and _rich_editor.visible) or (is_instance_valid(_visual_editor) and _visual_editor.visible))
		var exclusive_overlay: bool = board_blocked
		board_blocked = board_blocked or ai_pointer or ai_focus
		_board_view.set_spatial_input_suspended(board_blocked)
		if _ai_panel != null and _ai_panel.visible and (exclusive_overlay and not _global_spatial_input_suspended):
			_ai_panel.close_panel()
	if _spatial_library != null and spatial_open:
		_spatial_library.set_navigation_suspended(not spatial_owns_pointer)
	if _resource_graph != null and graph_open:
		_resource_graph.set_navigation_suspended(not graph_owns_pointer)
	if _notes_workspace != null:
		_notes_workspace.set_spatial_input_suspended(not notes_owns_pointer)
	if _latex_reference_panel != null:
		_latex_reference_panel.set_spatial_input_suspended(_global_spatial_input_suspended)
	if _asset_view != null:
		_asset_view.set_spatial_input_suspended(not library_owns_pointer)
	if _module_picker != null:
		_module_picker.set_spatial_input_suspended(not modules_own_pointer)
	_syncing_spatial_ownership = false


func _flush_spatial_input_ownership() -> void:
	_spatial_sync_queued = false
	_sync_spatial_input_ownership()


func _open_asset_preview(asset_id: String) -> void:
	var sequence: PackedStringArray = _library_preview_sequence(asset_id)
	if _spatial_library != null and _spatial_library.is_open():
		_spatial_library.set_navigation_suspended(true)
	if _resource_graph != null and _resource_graph.is_open():
		_resource_graph.set_navigation_suspended(true)
	if asset_library != null:
		var asset: Dictionary = asset_library.get_asset(asset_id)
		if int(asset.get("kind", AssetKinds.OTHER)) == AssetKinds.NOTE:
			_open_board_note(asset_id, 0)
			return
	if _asset_preview == null:
		return
	if sequence.has(asset_id):
		_asset_preview.open_asset_with_sequence(asset_id, sequence)
	else:
		_asset_preview.open_asset(asset_id)
	if _asset_preview.visible:
		_board_view.set_process_unhandled_key_input(false)


func _library_preview_sequence(asset_id: String) -> PackedStringArray:
	if _spatial_library != null and _spatial_library.is_open():
		return _spatial_library.get_preview_sequence_ids()
	if (_resource_graph != null and _resource_graph.is_open()) or (_notes_workspace != null and _notes_workspace.visible):
		return PackedStringArray()
	if _library_drawer_open and _asset_view != null:
		return _asset_view.get_preview_sequence_ids()
	return PackedStringArray()


func _on_feed_closed() -> void:
	_sync_spatial_input_ownership()
	if _board_view != null and (_asset_preview == null or not _asset_preview.visible) and (_notes_workspace == null or not _notes_workspace.visible) and (_spatial_library == null or not _spatial_library.is_open()) and (_resource_graph == null or not _resource_graph.is_open()):
		_board_view.set_process_unhandled_key_input(true)


func _on_asset_preview_closed() -> void:
	if _spatial_library != null and _spatial_library.is_open():
		var notes_still_open: bool = _notes_workspace != null and _notes_workspace.visible
		_spatial_library.set_navigation_suspended(notes_still_open)
	if _resource_graph != null and _resource_graph.is_open():
		var notes_still_open_graph: bool = _notes_workspace != null and _notes_workspace.visible
		_resource_graph.set_navigation_suspended(notes_still_open_graph)
	if _board_view != null and (_notes_workspace == null or not _notes_workspace.visible) and (_spatial_library == null or not _spatial_library.is_open()) and (_resource_graph == null or not _resource_graph.is_open()):
		_board_view.set_process_unhandled_key_input(true)


func _on_spatial_library_closed() -> void:
	if _board_view != null and (_asset_preview == null or not _asset_preview.visible) and (_notes_workspace == null or not _notes_workspace.visible) and (_resource_graph == null or not _resource_graph.is_open()):
		_board_view.set_process_unhandled_key_input(true)


func _on_resource_graph_closed() -> void:
	if _spatial_library != null and _spatial_library.is_open():
		var upper_modal_open: bool = (_asset_preview != null and _asset_preview.visible) or (_notes_workspace != null and _notes_workspace.visible)
		_spatial_library.set_navigation_suspended(upper_modal_open)
	if _board_view != null and (_asset_preview == null or not _asset_preview.visible) and (_notes_workspace == null or not _notes_workspace.visible) and (_spatial_library == null or not _spatial_library.is_open()):
		_board_view.set_process_unhandled_key_input(true)


func _open_notes_browser() -> void:
	if _notes_workspace == null or note_repository == null:
		_show_error(NotLightL10n.text("notes.error.unavailable"))
		return
	_set_library_drawer_open(false)
	_set_module_picker_open(false)
	_notes_workspace.open_browser()
	_board_view.set_process_unhandled_key_input(false)


func _open_notes_graph() -> void:
	if _notes_workspace == null or note_repository == null:
		_show_error(NotLightL10n.text("notes.error.unavailable"))
		return
	_set_library_drawer_open(false)
	_set_module_picker_open(false)
	_notes_workspace.open_graph()
	_board_view.set_process_unhandled_key_input(false)


func _open_board_note(note_id: String, entity_id: int) -> void:
	if (
		entity_id > 0
		and session != null
		and session.runtime.model.note_portals.contains(entity_id)
		and session.runtime.model.note_portals.get_view_mode(entity_id) == NotePortalStore.VIEW_WORKSPACE
		and _note_surface_pool != null
	):
		if not _note_surface_pool.activate(entity_id):
			_show_error(NotLightL10n.text("notes.workspace.activate_failed"))
		return
	if _notes_workspace == null or note_repository == null:
		_show_error(NotLightL10n.text("notes.error.unavailable"))
		return
	if not note_repository.contains(note_id):
		_show_error(NotLightL10n.text("notes.error.missing"))
		return
	_notes_workspace.open_note(note_id)
	_board_view.set_process_unhandled_key_input(false)


func _on_notes_workspace_closed() -> void:
	if _spatial_library != null and _spatial_library.is_open():
		var preview_still_open: bool = _asset_preview != null and _asset_preview.visible
		_spatial_library.set_navigation_suspended(preview_still_open)
	if _resource_graph != null and _resource_graph.is_open():
		var preview_still_open_graph: bool = _asset_preview != null and _asset_preview.visible
		_resource_graph.set_navigation_suspended(preview_still_open_graph)
	if _board_view != null and (_asset_preview == null or not _asset_preview.visible) and (_spatial_library == null or not _spatial_library.is_open()) and (_resource_graph == null or not _resource_graph.is_open()):
		_board_view.set_process_unhandled_key_input(true)


func _place_note_from_workspace(note_id: String) -> void:
	_place_note_portal(note_id, _board_view.get_view_center_world_position(), NotePortalStore.VIEW_PREVIEW)


func _place_note_workspace_from_workspace(note_id: String) -> void:
	var entity_id: int = _place_note_portal(note_id, _board_view.get_view_center_world_position(), NotePortalStore.VIEW_WORKSPACE)
	if entity_id > 0 and _note_surface_pool != null:
		_note_surface_pool.activate(entity_id)


func _build_video_player() -> void:
	_video_player_pool = VideoPlayerPool.new()
	_video_player_pool.name = "VideoPlayerPool"
	_video_player_pool.message_requested.connect(_show_error)
	_video_player_pool.expanded_state_changed.connect(_on_video_expanded_state_changed)
	_video_player_pool.video_extract_requested.connect(_on_video_player_extract_requested)
	add_child(_video_player_pool)
	if video_media != null:
		_video_player_pool.configure(_board_view, video_media, asset_library, video_extract, _active_video_budget())


func _on_video_expanded_state_changed(_entity_id: int, _expanded: bool) -> void:
	# Expanded video owns the foreground presentation. The floating selection HUD is
	# useful on the board but becomes visual noise over a fullscreen player; refresh
	# immediately both when entering and when returning/destroying the player.
	_refresh_context_toolbars()


func _build_audio_player() -> void:
	_audio_player_pool = AudioPlayerPool.new()
	_audio_player_pool.name = "AudioPlayerPool"
	_audio_player_pool.message_requested.connect(_show_error)
	add_child(_audio_player_pool)
	if audio_media != null:
		_audio_player_pool.configure(_board_view, audio_media, asset_library, _active_audio_budget())


func _build_voice_recording_panel() -> void:
	_voice_record_panel = PanelContainer.new()
	_voice_record_panel.name = "VoiceRecordingPanel"
	_voice_record_panel.theme_type_variation = "FloatingPanel"
	_voice_record_panel.z_index = 620
	_voice_record_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_voice_record_panel.offset_left = -190.0
	_voice_record_panel.offset_top = 88.0
	_voice_record_panel.offset_right = 190.0
	_voice_record_panel.offset_bottom = 144.0
	_voice_record_panel.visible = false
	add_child(_voice_record_panel)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_voice_record_panel.add_child(row)
	var dot: Label = Label.new()
	dot.text = "●"
	NotLightL10n.bind_tooltip(dot, "voice.recording_indicator")
	dot.add_theme_color_override("font_color", NotLightTheme.semantic_color("danger"))
	dot.custom_minimum_size = Vector2(24.0, 36.0)
	dot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(dot)
	_voice_record_label = Label.new()
	_voice_record_label.text = NotLightL10n.text("voice.recording_label", {"time": NotLightL10n.text("ui.format.time_zero")})
	_voice_record_label.theme_type_variation = "CaptionStrongLabel"
	_voice_record_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_voice_record_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_voice_record_label)
	var stop_button: Button = Button.new()
	NotLightL10n.bind_text(stop_button, "voice.stop")
	NotLightL10n.bind_tooltip(stop_button, "voice.stop_help")
	stop_button.theme_type_variation = "AccentButton"
	stop_button.custom_minimum_size = Vector2(72.0, 36.0)
	stop_button.pressed.connect(_stop_voice_recording)
	row.add_child(stop_button)
	var cancel_button: Button = Button.new()
	NotLightL10n.bind_text(cancel_button, "common.cancel")
	NotLightL10n.bind_tooltip(cancel_button, "voice.cancel_help")
	cancel_button.theme_type_variation = "GhostButton"
	cancel_button.custom_minimum_size = Vector2(74.0, 36.0)
	cancel_button.pressed.connect(_cancel_voice_recording)
	row.add_child(cancel_button)
	_voice_record_timer = Timer.new()
	_voice_record_timer.wait_time = 0.2
	_voice_record_timer.one_shot = false
	_voice_record_timer.timeout.connect(_refresh_voice_recording_label)
	add_child(_voice_record_timer)


func _build_top_bar() -> void:
	_top_panel = PanelContainer.new()
	var top_panel: PanelContainer = _top_panel
	top_panel.theme_type_variation = "FloatingPanel"
	top_panel.z_index = 300
	top_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	top_panel.offset_left = 18.0
	top_panel.offset_top = 16.0
	top_panel.offset_right = 366.0
	top_panel.offset_bottom = 70.0
	add_child(top_panel)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	top_panel.add_child(row)
	var back_button: Button = Button.new()
	back_button.icon = preload("res://assets/icons/home.svg")
	NotLightL10n.bind_tooltip(back_button, "spaces.hub")
	back_button.theme_type_variation = "IconButton"
	back_button.custom_minimum_size = Vector2(40.0, 38.0)
	back_button.pressed.connect(_request_back)
	row.add_child(back_button)
	_navigation_back_button = Button.new()
	_navigation_back_button.icon = preload("res://assets/icons/arrow_left.svg")
	_navigation_back_button.theme_type_variation = &"IconButton"
	_navigation_back_button.custom_minimum_size = Vector2(40, 38)
	_navigation_back_button.pressed.connect(_navigate_back)
	NotLightL10n.bind_tooltip(_navigation_back_button, "spaces.back_board")
	row.add_child(_navigation_back_button)
	_navigation_back_button.hide()
	var divider: VSeparator = VSeparator.new()
	divider.custom_minimum_size = Vector2(4.0, 0.0)
	row.add_child(divider)
	_title_button = Button.new()
	NotLightL10n.bind_text(_title_button, "modules.library.board_fallback")
	NotLightL10n.bind_tooltip(_title_button, "hub.board.rename_title")
	_title_button.theme_type_variation = "GhostButton"
	_title_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_title_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title_button.add_theme_font_size_override("font_size", 16)
	_title_button.pressed.connect(_open_rename_dialog)
	row.add_child(_title_button)


func _build_tool_rail() -> void:
	_tool_rail = PanelContainer.new()
	var rail: PanelContainer = _tool_rail
	rail.theme_type_variation = "FloatingPanel"
	rail.z_index = 300
	rail.set_anchors_preset(Control.PRESET_TOP_LEFT)
	rail.offset_left = 18.0
	rail.offset_right = 74.0
	rail.offset_top = 92.0
	rail.offset_bottom = 550.0
	add_child(rail)
	var tools: VBoxContainer = VBoxContainer.new()
	tools.add_theme_constant_override("separation", 4)
	rail.add_child(tools)
	var group: ButtonGroup = ButtonGroup.new()

	_hand_button = Button.new()
	_hand_button.icon = load("res://assets/icons/hand.svg") as Texture2D
	NotLightL10n.bind_tooltip(_hand_button, "runtime.ui.board_screen.267a14d6c5")
	_hand_button.theme_type_variation = "ToolButton"
	_hand_button.toggle_mode = true
	_hand_button.button_group = group
	_hand_button.custom_minimum_size = Vector2(44.0, 44.0)
	_hand_button.pressed.connect(func() -> void: _set_active_tool(BoardToolController.TOOL_HAND))
	tools.add_child(_hand_button)

	_select_button = Button.new()
	_select_button.icon = load("res://assets/icons/cursor.svg") as Texture2D
	NotLightL10n.bind_tooltip(_select_button, "runtime.ui.board_screen.0f60199287")
	_select_button.theme_type_variation = "ToolButton"
	_select_button.toggle_mode = true
	_select_button.button_group = group
	_select_button.custom_minimum_size = Vector2(44.0, 44.0)
	_select_button.pressed.connect(func() -> void: _set_active_tool(BoardToolController.TOOL_SELECT))
	tools.add_child(_select_button)

	_text_button = Button.new()
	_text_button.icon = load("res://assets/icons/text.svg") as Texture2D
	NotLightL10n.bind_tooltip(_text_button, "runtime.ui.board_screen.987b2bbd42")
	_text_button.theme_type_variation = "ToolButton"
	_text_button.toggle_mode = true
	_text_button.button_group = group
	_text_button.custom_minimum_size = Vector2(44.0, 44.0)
	_text_button.pressed.connect(func() -> void: _set_active_tool(BoardToolController.TOOL_TEXT))
	tools.add_child(_text_button)

	_draw_button = Button.new()
	_draw_button.icon = load("res://assets/icons/edit.svg") as Texture2D
	NotLightL10n.bind_tooltip(_draw_button, "board.tool.draw")
	_draw_button.theme_type_variation = "ToolButton"
	_draw_button.toggle_mode = true
	_draw_button.button_group = group
	_draw_button.custom_minimum_size = Vector2(44.0, 44.0)
	_draw_button.pressed.connect(func() -> void: _set_active_tool(BoardToolController.TOOL_DRAW))
	tools.add_child(_draw_button)

	_formula_button = Button.new()
	_formula_button.icon = load("res://assets/icons/formula.svg") as Texture2D
	NotLightL10n.bind_tooltip(_formula_button, "board.tool.formula")
	_formula_button.theme_type_variation = "ToolButton"
	_formula_button.toggle_mode = true
	_formula_button.button_group = group
	_formula_button.custom_minimum_size = Vector2(44.0, 44.0)
	_formula_button.pressed.connect(func() -> void: _set_active_tool(BoardToolController.TOOL_FORMULA))
	tools.add_child(_formula_button)
	_shape_button = Button.new()
	_shape_button.icon = preload("res://assets/icons/shapes.svg")
	_shape_button.theme_type_variation = &"ToolButton"
	_shape_button.custom_minimum_size = Vector2(44, 44)
	NotLightL10n.bind_tooltip(_shape_button, "visual.shapes")
	_shape_button.pressed.connect(_open_shape_menu)
	tools.add_child(_shape_button)
	_shape_menu = PopupMenu.new()
	_shape_menu.theme = theme
	NotLightTheme.style_borderless_window(_shape_menu)
	add_child(_shape_menu)
	_shape_menu.id_pressed.connect(_on_shape_selected)

	_image_import_button = Button.new()
	_image_import_button.icon = load("res://assets/icons/image.svg") as Texture2D
	NotLightL10n.bind_tooltip(_image_import_button, "runtime.ui.board_screen.ed8d4172a4")
	_image_import_button.theme_type_variation = "IconButton"
	_image_import_button.custom_minimum_size = Vector2(44.0, 44.0)
	_image_import_button.pressed.connect(_open_image_import_dialog)
	tools.add_child(_image_import_button)

	_pdf_import_button = Button.new()
	NotLightL10n.bind_text(_pdf_import_button, "library.kind.pdf")
	NotLightL10n.bind_tooltip(_pdf_import_button, "board.tool.pdf_import")
	_pdf_import_button.theme_type_variation = "CompactRailTextButton"
	_pdf_import_button.custom_minimum_size = Vector2(44.0, 44.0)
	_pdf_import_button.pressed.connect(_open_pdf_import_dialog)
	tools.add_child(_pdf_import_button)

	_video_import_button = Button.new()
	_video_import_button.icon = load("res://assets/icons/video.svg") as Texture2D
	NotLightL10n.bind_tooltip(_video_import_button, "runtime.ui.board_screen.64c9f7c9aa")
	_video_import_button.theme_type_variation = "IconButton"
	_video_import_button.custom_minimum_size = Vector2(44.0, 44.0)
	_video_import_button.pressed.connect(_open_video_import_dialog)
	tools.add_child(_video_import_button)

	_audio_import_button = Button.new()
	_audio_import_button.icon = load("res://assets/icons/audio.svg") as Texture2D
	NotLightL10n.bind_tooltip(_audio_import_button, "board.tool.audio_import")
	_audio_import_button.theme_type_variation = "IconButton"
	_audio_import_button.custom_minimum_size = Vector2(44.0, 44.0)
	_audio_import_button.pressed.connect(_open_audio_import_dialog)
	tools.add_child(_audio_import_button)

	_voice_record_button = Button.new()
	_voice_record_button.icon = load("res://assets/icons/microphone.svg") as Texture2D
	NotLightL10n.bind_tooltip(_voice_record_button, "board.tool.voice_record")
	_voice_record_button.theme_type_variation = "IconButton"
	_voice_record_button.toggle_mode = true
	_voice_record_button.custom_minimum_size = Vector2(44.0, 44.0)
	_voice_record_button.pressed.connect(_toggle_voice_recording)
	tools.add_child(_voice_record_button)

	var separator: HSeparator = HSeparator.new()
	separator.custom_minimum_size = Vector2(0.0, 5.0)
	tools.add_child(separator)
	_library_button = Button.new()
	_library_button.icon = load("res://assets/icons/library.svg") as Texture2D
	NotLightL10n.bind_tooltip(_library_button, "spaces.panels")
	_library_button.theme_type_variation = "IconButton"
	_library_button.toggle_mode = false
	_library_button.custom_minimum_size = Vector2(44.0, 44.0)
	_library_button.pressed.connect(_open_workspace_menu)
	tools.add_child(_library_button)

	_notes_button = Button.new()
	_notes_button.text = "✎"
	NotLightL10n.bind_tooltip(_notes_button, "board.notes.tooltip")
	_notes_button.theme_type_variation = "CompactRailTextButton"
	_notes_button.custom_minimum_size = Vector2(44.0, 44.0)
	_notes_button.pressed.connect(_open_notes_browser)
	tools.add_child(_notes_button)



func _build_board_utilities() -> void:
	# Keep utility actions in their own lower-left vertical island. Stage 9.5
	# briefly anchored this panel to BOTTOM_LEFT while the responsive layout code
	# wrote absolute top coordinates, which moved the whole island off-screen.
	_utility_panel = PanelContainer.new()
	var utility_panel: PanelContainer = _utility_panel
	utility_panel.theme_type_variation = "FloatingPanel"
	utility_panel.z_index = 300
	utility_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	utility_panel.offset_left = 18.0
	utility_panel.offset_top = 366.0
	utility_panel.offset_right = 74.0
	utility_panel.offset_bottom = 568.0
	add_child(utility_panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	utility_panel.add_child(box)

	_settings_button = Button.new()
	_settings_button.icon = load("res://assets/icons/settings.svg") as Texture2D
	NotLightL10n.bind_tooltip(_settings_button, "hub.settings_tooltip")
	_settings_button.theme_type_variation = "IconButton"
	_settings_button.custom_minimum_size = Vector2(44.0, 40.0)
	_settings_button.pressed.connect(_open_settings_dialog)
	box.add_child(_settings_button)
	_configure_square_icon_button(_settings_button)

	_save_button = Button.new()
	_save_button.icon = load("res://assets/icons/save.svg") as Texture2D
	NotLightL10n.bind_tooltip(_save_button, "runtime.ui.board_screen.064106b1fa")
	_save_button.theme_type_variation = "IconButton"
	_save_button.custom_minimum_size = Vector2(44.0, 40.0)
	_save_button.pressed.connect(_save_now)
	box.add_child(_save_button)
	_configure_square_icon_button(_save_button)

	_board_spatial_button = Button.new()
	_board_spatial_button.icon = load("res://assets/icons/cursor.svg") as Texture2D
	_board_spatial_button.theme_type_variation = "IconButton"
	_board_spatial_button.toggle_mode = true
	_board_spatial_button.focus_mode = Control.FOCUS_NONE
	_board_spatial_button.custom_minimum_size = Vector2(44.0, 40.0)
	_board_spatial_button.pressed.connect(func() -> void: action_toggle_board_cursor_navigation())
	box.add_child(_board_spatial_button)
	_configure_square_icon_button(_board_spatial_button)
	_refresh_board_spatial_button(false)

	var separator: HSeparator = HSeparator.new()
	separator.custom_minimum_size = Vector2(0.0, 4.0)
	box.add_child(separator)

	_undo_button = Button.new()
	_undo_button.icon = load("res://assets/icons/undo.svg") as Texture2D
	NotLightL10n.bind_tooltip(_undo_button, "runtime.ui.board_screen.d8c1ad00a9")
	_undo_button.theme_type_variation = "IconButton"
	_undo_button.custom_minimum_size = Vector2(44.0, 40.0)
	_undo_button.pressed.connect(_on_undo_pressed)
	box.add_child(_undo_button)
	_configure_square_icon_button(_undo_button)

	_redo_button = Button.new()
	_redo_button.icon = load("res://assets/icons/redo.svg") as Texture2D
	NotLightL10n.bind_tooltip(_redo_button, "runtime.ui.board_screen.abf4340421")
	_redo_button.theme_type_variation = "IconButton"
	_redo_button.custom_minimum_size = Vector2(44.0, 40.0)
	_redo_button.pressed.connect(_on_redo_pressed)
	box.add_child(_redo_button)
	_configure_square_icon_button(_redo_button)


func _library_drawer_width() -> float:
	return clampf(size.x - 44.0, 300.0, 510.0) if size.x > 0.0 else 510.0


func _build_asset_library_drawer() -> void:
	_library_drawer = PanelContainer.new()
	_library_drawer.name = "AssetLibraryDrawer"
	_library_drawer.theme_type_variation = "LibraryDrawerPanel"
	_library_drawer.clip_contents = false
	_library_drawer.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_library_drawer.offset_left = -_library_drawer_width() - 22.0
	_library_drawer.offset_top = 22.0
	_library_drawer.offset_right = -22.0
	_library_drawer.offset_bottom = -94.0
	_library_drawer.visible = false
	_library_drawer.z_index = 500
	add_child(_library_drawer)
	_asset_view = AssetLibraryView.new()
	_asset_view.set_compact_mode(true)
	_asset_view.request_close.connect(func() -> void: _set_library_drawer_open(false))
	_asset_view.error_requested.connect(_show_error)
	_asset_view.asset_insert_requested.connect(_place_library_asset)
	_asset_view.note_workspace_insert_requested.connect(_place_library_note_workspace)
	_asset_view.asset_preview_requested.connect(_open_asset_preview)
	_asset_view.notes_graph_requested.connect(_open_notes_graph)
	_asset_view.resource_graph_requested.connect(action_open_resource_graph)
	_asset_view.spatial_requested.connect(action_open_spatial_library)
	_asset_view.feed_requested.connect(action_open_feed)
	_library_drawer.add_child(_asset_view)
	resized.connect(_fit_library_drawers)
	resized.connect(_place_embedded_editor)
	_board_view.view_transform_changed.connect(_place_embedded_editor)
	_library_drawer.minimum_size_changed.connect(_queue_workspace_fit)


func _fit_library_drawers() -> void:
	for drawer: Control in [_library_drawer, _module_picker, _navigator]:
		if drawer != null and drawer.visible:
			_place_workspace(drawer, not _workspace_floating)


func _set_library_drawer_open(should_open: bool) -> void:
	if _library_drawer == null:
		return
	if should_open and _formula_editor != null and _formula_editor.visible:
		return
	if should_open:
		_set_module_picker_open(false)
		_close_other_workspace(_library_drawer)
	_library_drawer_open = should_open
	if _library_drawer_tween != null:
		_library_drawer_tween.kill()
	if should_open:
		_begin_workspace_show(_library_drawer, _asset_view.focus_context)
		_asset_view.resume_deferred_refresh()
	else:
		_library_drawer.hide()
		_finish_library_drawer_close()
	_sync_spatial_input_ownership.call_deferred()


func _finish_library_drawer_close() -> void:
	if _library_drawer != null and not _library_drawer_open:
		_library_drawer.hide()
		if _board_view != null:
			_board_view.grab_focus()


func _build_module_surface_pool() -> void:
	_module_surface_pool = ModuleSurfacePool.new()
	_module_surface_pool.name = "ModuleSurfacePool"
	_module_surface_pool.z_as_relative = true
	_module_surface_pool.z_index = 180
	_module_surface_pool.surface_error.connect(_show_error)
	# Keep live ModuleObject Controls in NativeBoardView's own local coordinate space.
	# This removes the sibling-overlay transform boundary that could leave a live
	# surface visually attached to the screen until the next pointer event.
	_board_view.add_child(_module_surface_pool)


func _build_note_surface_pool() -> void:
	_note_surface_pool = NoteBoardSurfacePool.new()
	_note_surface_pool.name = "NoteBoardSurfacePool"
	_note_surface_pool.z_as_relative = true
	_note_surface_pool.z_index = 190
	_note_surface_pool.surface_error.connect(_show_error)
	_note_surface_pool.asset_preview_requested.connect(_open_asset_preview)
	_note_surface_pool.video_extract_requested.connect(_on_note_video_extract_requested)
	_board_view.add_child(_note_surface_pool)


func _build_module_picker() -> void:
	_module_picker = ModulePickerPanel.new()
	_module_picker.name = "ModulePickerPanel"
	_module_picker.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_module_picker.offset_left = -_library_drawer_width() - 22.0
	_module_picker.offset_top = 22.0
	_module_picker.offset_right = -22.0
	_module_picker.offset_bottom = -94.0
	_module_picker.z_index = 500
	_module_picker.visible = false
	_module_picker.module_create_requested.connect(_create_module_object)
	_module_picker.close_requested.connect(func() -> void: _set_module_picker_open(false))
	add_child(_module_picker)
	_module_picker.minimum_size_changed.connect(_queue_workspace_fit)


func _set_module_picker_open(should_open: bool) -> void:
	if _module_picker == null:
		return
	if should_open and _formula_editor != null and _formula_editor.visible:
		return
	if should_open:
		_set_library_drawer_open(false)
		_close_other_workspace(_module_picker)
	_module_picker_open = should_open
	if _module_picker_tween != null:
		_module_picker_tween.kill()
	if should_open:
		_begin_workspace_show(_module_picker, _module_picker.focus_context)
	else:
		_module_picker.hide()
		_finish_module_picker_close()
	_sync_spatial_input_ownership.call_deferred()


func _finish_module_picker_close() -> void:
	if _module_picker != null and not _module_picker_open:
		_module_picker.hide()
		if _board_view != null:
			_board_view.grab_focus()


func _open_shape_menu() -> void:
	if session == null or is_instance_valid(_space_editor) or is_instance_valid(_visual_editor): return
	_shape_menu.clear()
	for index: int in range(NotLightVisualObjects.SHAPES.size()):
		var kind: String = NotLightVisualObjects.SHAPES[index]
		_shape_menu.add_icon_item(NotLightVisualObjects.shape_icon(kind), NotLightL10n.text(NotLightVisualObjects.shape_key(kind)), index)
	_shape_menu.position = Vector2i(Vector2(_shape_button.get_global_rect().end.x + 8.0, _shape_button.get_global_rect().position.y))
	_shape_menu.popup()

func _on_shape_selected(index: int) -> void:
	if session == null or index < 0 or index >= NotLightVisualObjects.SHAPES.size(): return
	_close_other_workspace(null)
	_set_active_tool(BoardToolController.TOOL_SELECT)
	_board_view.begin_shape_placement(NotLightVisualObjects.SHAPES[index])
	_update_hint_text()

func _create_visual_object(module_id: String, state: Dictionary, center: Vector2) -> void:
	if session == null: return
	_board_view.commit_active_editor()
	var command: CreateModuleCommand = NotLightVisualObjects.make_create(module_id, state, center, session.runtime)
	if not session.execute_command(command):
		_show_error(NotLightL10n.text("transform.failed"))
		return
	_close_other_workspace(null)
	_set_active_tool(BoardToolController.TOOL_SELECT)
	session.runtime.selection.set_single(command.created_entity_id)
	_board_view.grab_focus()
	_mark_board_search_snapshot_dirty()

func _open_visual_editor(entity_id: int, module_id: String) -> void:
	if module_id == NotLightVisualObjects.SHAPE_ID:
		if is_instance_valid(_visual_tools): _visual_tools.open_shape_label()
		return
	if session == null or is_instance_valid(_visual_editor) or is_instance_valid(_rich_editor): return
	_board_view.commit_active_editor()
	_close_other_workspace(null)
	var original_runtime: BoardRuntime = session.runtime
	var original_board_id: String = session.current_board_id
	var old: Dictionary = original_runtime.model.modules.get_record(entity_id) if entity_id > 0 else {}
	if entity_id > 0 and original_runtime.model.transforms.is_locked(entity_id): return
	var editor: NotLightVisualEditor = NotLightVisualEditor.new()
	_visual_editor = editor
	editor.theme = theme
	add_child(editor)
	editor.setup(module_id, old.get("instance_state", NotLightGeometryModel.empty() if module_id == NotLightVisualObjects.GEOMETRY_ID else (NotLightChartModel.example() if module_id == NotLightVisualObjects.CHART_ID else (NotLightTimelineModel.example() if module_id == NotLightVisualObjects.TIMELINE_ID else NotLightVisualObjects.default_graph()))), formula_render)
	editor.accepted.connect(func(state: Dictionary) -> void:
		if session == null or session.runtime != original_runtime or session.current_board_id != original_board_id: return
		if entity_id <= 0:
			_create_visual_object(module_id, state, _board_view.get_view_center_world_position())
			return
		if not original_runtime.model.modules.contains(entity_id) or original_runtime.model.modules.get_record(entity_id) != old or original_runtime.model.transforms.is_locked(entity_id):
			_show_error(NotLightL10n.text("rich.conflict"))
			return
		var next: Dictionary = old.duplicate(true)
		next["instance_state"] = state
		var bounds: Rect2 = original_runtime.model.get_entity_bounds(entity_id)
		var next_bounds: Rect2 = bounds
		if module_id == NotLightVisualObjects.TIMELINE_ID and NotLightTimelineModel.extent(state) != NotLightTimelineModel.extent(old.get("instance_state",{})):
			next_bounds.size=NotLightTimelineModel.extent(state)
		var command: NotLightRichEditCommand = NotLightRichEditCommand.new(entity_id, old, next, bounds, next_bounds, original_runtime.model.transforms.get_rotation(entity_id))
		if not session.execute_command(command): _show_error(NotLightL10n.text("transform.failed"))
		_mark_board_search_snapshot_dirty())
	editor.tree_exited.connect(_on_visual_editor_closed)
	editor.show_editor()
	_sync_spatial_input_ownership()
	_reposition_context_toolbars()

func _on_visual_editor_closed() -> void:
	_visual_editor = null
	_sync_spatial_input_ownership.call_deferred()
	_reposition_context_toolbars.call_deferred()
	if is_instance_valid(_board_view): _board_view.grab_focus()

func _create_module_object(module_id: String) -> void:
	if module_id in [NotLightVisualObjects.GRAPH_ID, NotLightVisualObjects.GEOMETRY_ID, NotLightVisualObjects.CHART_ID, NotLightVisualObjects.TIMELINE_ID, NotLightVisualObjects.STEREOMETRY_ID, NotLightVisualObjects.CHESS_ID]:
		_set_module_picker_open(false)
		_open_visual_editor(0, module_id)
		return
	if NotLightRichContent.is_builtin(module_id):
		_set_module_picker_open(false)
		var table: bool = module_id == NotLightRichContent.TABLE_ID
		var source: String = "| " + NotLightL10n.text("rich.column") + " 1 | " + NotLightL10n.text("rich.column") + " 2 |\n| --- | --- |\n|  |  |" if table else "# " + NotLightL10n.text("rich.document") + "\n\n" + NotLightL10n.text("rich.start_text")
		_open_rich_editor(0, source, table)
		return
	if session == null or module_registry == null:
		return
	var clean_id: String = module_id.strip_edges().to_lower()
	if not module_registry.is_module_active(clean_id):
		_show_error(NotLightL10n.text("modules.board.not_active", {"id": clean_id}))
		return
	var state: Dictionary = module_registry.default_state(clean_id)
	if state.is_empty():
		_show_error(NotLightL10n.text("modules.board.default_state_failed"))
		return
	var manifest: Dictionary = module_registry.get_active_manifest(clean_id)
	var title: String = str(manifest.get("name", clean_id))
	var center: Vector2 = _board_view.get_view_center_world_position()
	var default_size: Vector2 = Vector2(760.0, 480.0)
	var bounds: Rect2 = Rect2(center - default_size * 0.5, default_size)
	var command: CreateModuleCommand = CreateModuleCommand.new(
		bounds,
		clean_id,
		module_registry.get_state_schema_version(clean_id),
		state,
		title,
		PackedStringArray(),
		session.runtime.model.get_max_z_order() + 1
	)
	if not session.execute_command(command):
		_show_error(NotLightL10n.text("modules.board.create_failed"))
		return
	_set_module_picker_open(false)
	if command.created_entity_id > 0:
		session.runtime.selection.set_single(command.created_entity_id)
		if _module_surface_pool != null:
			_module_surface_pool.activate(command.created_entity_id)
	_mark_board_search_snapshot_dirty()


func _on_module_open_requested(entity_id: int) -> void:
	if session != null and session.runtime.model.modules.contains(entity_id):
		var built_in: String = session.runtime.model.modules.get_module_id(entity_id)
		if built_in == NotLightBoardSpaceContent.REFERENCE_ID:
			_navigate_to_board(str(session.runtime.model.modules.get_state(entity_id).get("board_id", "")))
			return
		if built_in == NotLightBoardSpaceContent.EMBEDDED_ID:
			_open_embedded_board(entity_id)
			return
		if NotLightVisualObjects.is_visual(built_in):
			_open_visual_editor(entity_id, built_in)
			return
		if NotLightRichContent.is_builtin(built_in):
			var source: String = NotLightRichContent.source_from_state(session.runtime.model.modules.get_state(entity_id))
			_open_rich_editor(entity_id, source, built_in == NotLightRichContent.TABLE_ID)
			return
	if _module_surface_pool == null:
		return
	if not _module_surface_pool.activate(entity_id):
		var module_id: String = session.runtime.model.modules.get_module_id(entity_id) if session != null and session.runtime.model.modules.contains(entity_id) else ""
		if module_registry == null or not module_registry.is_module_active(module_id):
			_show_error(NotLightL10n.text("modules.board.missing", {"id": module_id}))


func _create_rich_at(source: String, world_position: Vector2, dimensions: Dictionary = {}) -> bool:
	if session == null or not world_position.is_finite():
		return false
	var doc: NotLightRichContent = NotLightRichContent.from_source(source)
	if doc == null:
		return false
	doc.apply_dimensions(dimensions)
	var layout: NotLightRichLayout = NotLightRichLayout.new()
	layout.build(doc)
	var bounds: Rect2 = Rect2(world_position, layout.extent)
	var command: NotLightRichCommand = NotLightRichCommand.new(source, bounds, session.runtime.model.get_max_z_order() + 1, doc.is_table(), dimensions)
	if not session.execute_command(command):
		return false
	session.runtime.selection.set_single(command.created_entity_id)
	_mark_board_search_snapshot_dirty()
	return true


func _open_rich_editor(entity_id: int, source: String, table: bool) -> void:
	if session == null or _board_view == null:
		return
	if is_instance_valid(_rich_editor):
		return
	_board_view.commit_active_editor()
	var original_runtime: BoardRuntime = session.runtime
	var original_board_id: String = session.current_board_id
	var old_record: Dictionary = original_runtime.model.modules.get_record(entity_id) if entity_id > 0 else {}
	var editor: NotLightRichEditor = NotLightRichEditor.new()
	_rich_editor = editor
	editor.theme = theme
	add_child(editor)
	editor.setup(source, table, formula_render, old_record.get("instance_state", {}), asset_library, image_cache)
	editor.source_accepted.connect(func(value: String, dimensions: Dictionary) -> void:
		if session == null or session.runtime != original_runtime or session.current_board_id != original_board_id:
			return
		if entity_id == 0:
			if not _create_rich_at(value, _board_view.get_view_center_world_position(), dimensions):
				_show_error(NotLightL10n.text("rich.invalid"))
			return
		if not original_runtime.model.modules.contains(entity_id) or original_runtime.model.modules.get_record(entity_id) != old_record:
			_show_error(NotLightL10n.text("rich.conflict"))
			return
		var doc: NotLightRichContent = NotLightRichContent.from_source(value)
		if doc == null:
			return
		doc.apply_dimensions(dimensions)
		var layout: NotLightRichLayout = NotLightRichLayout.new()
		layout.build(doc)
		var next: Dictionary = old_record.duplicate(true)
		next["instance_state"] = dimensions
		next["asset_ids"] = Array(NotLightRichContent.asset_references(value))
		var old_bounds: Rect2 = original_runtime.model.get_entity_bounds(entity_id)
		var previous_doc: NotLightRichContent = NotLightRichContent.from_source(source)
		var previous_layout: NotLightRichLayout = NotLightRichLayout.new()
		if previous_doc != null:
			previous_doc.apply_dimensions(old_record.get("instance_state", {}))
			previous_layout.build(previous_doc)
		var object_scale: float = old_bounds.size.x / maxf(1.0, previous_layout.extent.x)
		var next_bounds: Rect2 = Rect2(old_bounds.position, layout.extent * object_scale)
		var command: NotLightRichEditCommand = NotLightRichEditCommand.new(entity_id, old_record, next, old_bounds, next_bounds, original_runtime.model.transforms.get_rotation(entity_id))
		if not session.execute_command(command):
			_show_error(NotLightL10n.text("rich.invalid"))
		_mark_board_search_snapshot_dirty())
	editor.visibility_changed.connect(func() -> void:
		_sync_spatial_input_ownership.call_deferred()
		_reposition_context_toolbars.call_deferred())
	editor.tree_exited.connect(func() -> void:
		_rich_editor = null
		_sync_spatial_input_ownership.call_deferred())
	editor.show_editor()
	_sync_spatial_input_ownership()


func _build_board_search_panel() -> void:
	_board_search_panel = BoardSearchPanel.new()
	_board_search_panel.name = "BoardSearchPanel"
	_board_search_panel.entity_requested.connect(_focus_board_search_entity)
	_board_search_panel.open_changed.connect(_on_board_search_open_changed)
	add_child(_board_search_panel)


func _toggle_board_search() -> void:
	if _board_search_panel == null:
		return
	# Keep the shortcut symmetric: the same Ctrl/Command+F that opens search closes
	# it again, including while the query field owns keyboard focus.
	if _board_search_panel.is_open():
		_board_search_panel.close_panel()
		return
	_board_view.commit_active_editor()
	_refresh_board_search_snapshot(true)
	_board_search_panel.open_panel()


func _on_board_search_open_changed(is_open: bool) -> void:
	if is_open:
		_refresh_board_search_snapshot(false)


func _focus_board_search_entity(entity_id: int) -> void:
	if _board_view == null or entity_id <= 0:
		return
	if not _board_view.focus_entity(entity_id, true):
		_mark_board_search_snapshot_dirty()
		_refresh_board_search_snapshot(true)


func _mark_board_search_snapshot_dirty() -> void:
	_board_search_snapshot_dirty = true


func _refresh_board_search_snapshot(force: bool = false) -> void:
	if _board_search_panel == null or session == null:
		return
	var signature: String = _current_board_search_signature()
	if not force and not _board_search_snapshot_dirty and signature == _board_search_snapshot_signature:
		return
	_board_search_panel.set_snapshot(BoardSearchSnapshot.build(session.runtime.model, asset_library, note_repository))
	_board_search_snapshot_signature = signature
	_board_search_snapshot_dirty = false


func _current_board_search_signature() -> String:
	if session == null:
		return ""
	var model: BoardModel = session.runtime.model
	return "%d:%d:%d:%d:%d:%d:%d" % [model.text_revision, model.formula_revision, model.image_revision, model.pdf_revision, model.video_revision, model.audio_revision, model.note_portal_revision]


func _build_text_context_toolbar() -> void:
	_text_toolbar = TextContextToolbar.new()
	_text_toolbar.edit_requested.connect(func() -> void: _board_view.edit_primary_text(false))
	_text_toolbar.convert_formula_requested.connect(action_text_to_formula)
	_text_toolbar.delete_requested.connect(_board_view.delete_selection)
	_text_toolbar.font_family_requested.connect(_set_selected_font_family)
	_text_toolbar.font_size_requested.connect(_set_selected_font_size)
	_text_toolbar.font_style_requested.connect(_change_selected_font_style)
	_text_toolbar.alignment_requested.connect(_change_selected_alignment)
	_text_toolbar.list_type_requested.connect(_change_selected_list_type)
	_text_toolbar.list_indent_requested.connect(_change_selected_list_indent)
	_text_toolbar.text_color_requested.connect(_change_selected_text_color)
	_text_toolbar.background_color_requested.connect(_change_selected_background_color)
	_text_toolbar.background_opacity_requested.connect(_change_selected_background_opacity)
	_text_toolbar.text_color_picker_requested.connect(_open_text_color_popover)
	_text_toolbar.background_color_picker_requested.connect(_open_background_color_popover)
	add_child(_text_toolbar)


func _build_connector_context_toolbar() -> void:
	_connector_toolbar = ConnectorContextToolbar.new()
	_connector_toolbar.direction_requested.connect(_change_selected_connector_direction)
	_connector_toolbar.color_picker_requested.connect(_open_connector_color_popover)
	_connector_toolbar.delete_requested.connect(_board_view.delete_selection)
	add_child(_connector_toolbar)


func _build_image_context_toolbar() -> void:
	_image_toolbar = ImageContextToolbar.new()
	_image_toolbar.rename_requested.connect(_open_selected_image_rename_dialog)
	_image_toolbar.duplicate_requested.connect(_board_view.duplicate_selection)
	_image_toolbar.delete_requested.connect(_board_view.delete_selection)
	add_child(_image_toolbar)


func _build_pdf_context_toolbar() -> void:
	_pdf_toolbar = PdfContextToolbar.new()
	_pdf_toolbar.previous_page_requested.connect(_show_previous_pdf_page)
	_pdf_toolbar.next_page_requested.connect(_show_next_pdf_page)
	_pdf_toolbar.page_requested.connect(_show_pdf_page)
	_pdf_toolbar.rename_requested.connect(_open_selected_pdf_rename_dialog)
	_pdf_toolbar.duplicate_requested.connect(_board_view.duplicate_selection)
	_pdf_toolbar.delete_requested.connect(_board_view.delete_selection)
	add_child(_pdf_toolbar)


func _build_video_context_toolbar() -> void:
	_video_toolbar = VideoContextToolbar.new()
	_video_toolbar.rename_requested.connect(_open_selected_video_rename_dialog)
	_video_toolbar.duplicate_requested.connect(_board_view.duplicate_selection)
	_video_toolbar.optimize_requested.connect(_optimize_selected_video)
	_video_toolbar.delete_requested.connect(_board_view.delete_selection)
	add_child(_video_toolbar)


func _build_audio_context_toolbar() -> void:
	_audio_toolbar = AudioContextToolbar.new()
	_audio_toolbar.play_requested.connect(_play_selected_audio)
	_audio_toolbar.rename_requested.connect(_open_selected_audio_rename_dialog)
	_audio_toolbar.duplicate_requested.connect(_board_view.duplicate_selection)
	_audio_toolbar.delete_requested.connect(_board_view.delete_selection)
	add_child(_audio_toolbar)



func _build_stroke_context_toolbar() -> void:
	_stroke_toolbar = StrokeContextToolbar.new()
	_stroke_toolbar.width_requested.connect(_change_selected_stroke_width)
	_stroke_toolbar.spray_spread_requested.connect(_change_selected_stroke_spread)
	_stroke_toolbar.color_picker_requested.connect(_open_stroke_color_popover)
	_stroke_toolbar.duplicate_requested.connect(_board_view.duplicate_selection)
	_stroke_toolbar.delete_requested.connect(_board_view.delete_selection)
	add_child(_stroke_toolbar)


func _build_formula_context_toolbar() -> void:
	_formula_toolbar = FormulaContextToolbar.new()
	_formula_toolbar.edit_requested.connect(func() -> void:
		var entity_id: int = _selected_formula_id()
		if entity_id > 0:
			_on_formula_edit_requested(entity_id)
	)
	_formula_toolbar.copy_latex_requested.connect(_copy_selected_formula_latex)
	_formula_toolbar.display_mode_requested.connect(_change_selected_formula_mode)
	_formula_toolbar.color_picker_requested.connect(_open_formula_object_color_popover)
	_formula_toolbar.duplicate_requested.connect(_board_view.duplicate_selection)
	_formula_toolbar.delete_requested.connect(_board_view.delete_selection)
	_formula_toolbar.compute_requested.connect(action_formula_compute)
	add_child(_formula_toolbar)


func _build_rich_context_toolbar() -> void:
	_rich_toolbar = PanelContainer.new()
	_rich_toolbar.theme_type_variation = &"ContextToolbarPanel"
	_rich_toolbar.z_index = 220
	_rich_toolbar.mouse_filter = Control.MOUSE_FILTER_STOP
	_rich_toolbar.hide()
	add_child(_rich_toolbar)
	var column: VBoxContainer = VBoxContainer.new()
	_rich_toolbar.add_child(column)
	_rich_toolbar_type = Label.new()
	_rich_toolbar_type.theme_type_variation = &"CaptionStrongLabel"
	column.add_child(_rich_toolbar_type)
	var actions: HBoxContainer = HBoxContainer.new()
	column.add_child(actions)
	_rich_edit_button = _rich_toolbar_button(actions, "rich.edit", preload("res://assets/icons/edit.svg"), func() -> void: _on_module_open_requested(_selected_rich_id()))
	_visual_tools = NotLightVisualContextTools.new()
	actions.add_child(_visual_tools)
	_visual_tools.configure(_board_view)
	_rich_copy_button = _rich_toolbar_button(actions, "rich.copy_source", preload("res://assets/icons/copy.svg"), _copy_selected_native_source)
	_rich_extract_button = _rich_toolbar_button(actions, "transform.extract", preload("res://assets/icons/formula.svg"), _extract_selected_content)
	_rich_toolbar_button(actions, "common.duplicate", preload("res://assets/icons/plus.svg"), _board_view.duplicate_selection)
	_rich_toolbar_button(actions, "common.delete", preload("res://assets/icons/trash.svg"), _board_view.delete_selection)

func _rich_toolbar_button(parent: Control, key: String, icon_texture: Texture2D, callback: Callable) -> Button:
	var button: Button = Button.new()
	button.theme_type_variation = &"IconButton"
	button.icon = icon_texture
	if key == "rich.edit":
		button.theme_type_variation = &"Button"
		NotLightL10n.bind_text(button, "rich.edit")
	button.custom_minimum_size = Vector2(36, 36)
	NotLightL10n.bind_tooltip(button, key)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _copy_selected_native_source() -> void:
	var entity_id: int = _selected_rich_id()
	if entity_id <= 0: return
	var module_id: String = session.runtime.model.modules.get_module_id(entity_id)
	var state: Dictionary = session.runtime.model.modules.get_state(entity_id)
	if module_id == NotLightVisualObjects.GRAPH_ID:
		ClipboardService.copy_text(NotLightVisualObjects.graph_token(state))
	elif module_id == NotLightVisualObjects.GEOMETRY_ID:
		ClipboardService.copy_text(NotLightGeometryModel.token(state))
	elif module_id == NotLightVisualObjects.CHESS_ID:
		ClipboardService.copy_text(NotLightChessModel.clipboard(state))
	elif module_id == NotLightVisualObjects.STEREOMETRY_ID:
		var stereo_token: String = NotLightStereometryModel.token(state)
		if not stereo_token.is_empty(): ClipboardService.copy_text(stereo_token)
	elif module_id == NotLightVisualObjects.TIMELINE_ID:
		var token: String = NotLightTimelineModel.token(state)
		if not token.is_empty(): ClipboardService.copy_text(token)
	elif module_id == NotLightVisualObjects.CHART_ID:
		var token: String = NotLightChartModel.token(state)
		if not token.is_empty(): ClipboardService.copy_text(token)
	elif NotLightRichContent.is_builtin(module_id):
		ClipboardService.copy_text(NotLightRichContent.source_from_state(state))

func _selected_rich_id() -> int:
	if session == null or session.runtime.selection.size() != 1:
		return 0
	var entity_id: int = session.runtime.selection.primary_id
	if not session.runtime.model.modules.contains(entity_id):
		return 0
	return entity_id if NotLightVisualObjects.is_native(session.runtime.model.modules.get_module_id(entity_id)) else 0

func _reposition_rich_toolbar(show_anchor: bool) -> void:
	if _rich_toolbar == null:
		return
	var entity_id: int = _selected_rich_id()
	_rich_toolbar.visible = show_anchor and entity_id > 0 and not (is_instance_valid(_rich_editor) and _rich_editor.visible) and not (is_instance_valid(_visual_editor) and _visual_editor.visible)
	if not _rich_toolbar.visible:
		if _visual_tools != null: _visual_tools.set_target(0, "")
		return
	var module_id: String = session.runtime.model.modules.get_module_id(entity_id)
	_visual_tools.set_target(entity_id, module_id)
	_rich_edit_button.visible = module_id != NotLightVisualObjects.SHAPE_ID
	var is_rich: bool = NotLightRichContent.is_builtin(module_id)
	_rich_toolbar_type.text = NotLightL10n.text(("rich.table" if module_id == NotLightRichContent.TABLE_ID else "rich.document") if is_rich else NotLightVisualObjects.title_key(module_id))
	_rich_extract_button.visible = is_rich
	_rich_copy_button.visible = is_rich or module_id in [NotLightVisualObjects.GRAPH_ID, NotLightVisualObjects.GEOMETRY_ID, NotLightVisualObjects.CHART_ID, NotLightVisualObjects.TIMELINE_ID, NotLightVisualObjects.STEREOMETRY_ID, NotLightVisualObjects.CHESS_ID]
	var desired: Vector2 = _rich_toolbar.get_combined_minimum_size()
	var x: float = clampf(_text_toolbar_anchor.get_center().x - desired.x * 0.5, 14.0, maxf(14.0, size.x - desired.x - 14.0))
	var y: float = _text_toolbar_anchor.end.y + 10.0
	if y + desired.y > size.y - 14.0:
		y = _text_toolbar_anchor.position.y - desired.y - 10.0
	_rich_toolbar.position = Vector2(x, clampf(y, 14.0, maxf(14.0, size.y - desired.y - 14.0)))
	_rich_toolbar.size = desired

func _build_formula_computation_result_panel() -> void:
	_formula_compute_panel = FormulaComputationResultPanel.new()
	_formula_compute_panel.configure(formula_render)
	_formula_compute_panel.place_requested.connect(_on_formula_compute_place_requested)
	_formula_compute_panel.replace_requested.connect(_on_formula_compute_replace_requested)
	_formula_compute_panel.cancel_requested.connect(_on_formula_compute_cancel_requested)
	_formula_compute_panel.close_requested.connect(_on_formula_compute_close_requested)
	add_child(_formula_compute_panel)
	_bind_spatial_input_ownership_control(_formula_compute_panel)


func _build_drawing_palette() -> void:
	_drawing_palette = DrawingToolPalette.new()
	_drawing_palette.brush_changed.connect(_on_drawing_brush_changed)
	_drawing_palette.color_picker_requested.connect(_open_drawing_color_popover)
	add_child(_drawing_palette)

func _build_color_popover() -> void:
	_color_popover = BoardColorPopover.new()
	_color_popover.color_committed.connect(_on_color_popover_committed)
	_color_popover.canceled.connect(_on_color_popover_canceled)
	add_child(_color_popover)


func _build_status_controls() -> void:
	# Zoom controls own the bottom-right corner. Performance metrics live in a
	# separate panel that expands to the left, so enabling RAM/CPU/VRAM can never
	# push the zoom widget beyond the viewport.
	_status_panel = PanelContainer.new()
	_status_panel.theme_type_variation = "FloatingPanel"
	_status_panel.z_index = 300
	add_child(_status_panel)
	var zoom_row: HBoxContainer = HBoxContainer.new()
	zoom_row.add_theme_constant_override("separation", 3)
	_status_panel.add_child(zoom_row)
	_alignment_toggle = Button.new()
	_alignment_toggle.icon = preload("res://assets/icons/spatial_alignment.svg")
	_alignment_toggle.theme_type_variation = &"IconButton"
	_alignment_toggle.custom_minimum_size = Vector2(38.0, 38.0)
	_alignment_toggle.toggle_mode = true
	_alignment_toggle.focus_mode = Control.FOCUS_NONE
	_alignment_toggle.set_pressed_no_signal(true)
	NotLightL10n.bind_tooltip(_alignment_toggle, "alignment.toggle")
	_alignment_toggle.toggled.connect(_toggle_spatial_alignment)
	zoom_row.add_child(_alignment_toggle)

	var minus_button: Button = Button.new()
	minus_button.text = "−"
	NotLightL10n.bind_tooltip(minus_button, "runtime.ui.board_screen.bf9ec49032")
	minus_button.theme_type_variation = "GhostButton"
	minus_button.custom_minimum_size = Vector2(38.0, 38.0)
	minus_button.pressed.connect(_board_view.zoom_out)
	zoom_row.add_child(minus_button)

	_zoom_label = Label.new()
	_zoom_label.text = NotLightL10n.text("ui.format.percent_int") % 100
	_zoom_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zoom_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_zoom_label.custom_minimum_size = Vector2(58.0, 38.0)
	_zoom_label.theme_type_variation = "CaptionStrongLabel"
	zoom_row.add_child(_zoom_label)

	var plus_button: Button = Button.new()
	plus_button.text = "+"
	NotLightL10n.bind_tooltip(plus_button, "runtime.ui.board_screen.b618f471ee")
	plus_button.theme_type_variation = "GhostButton"
	plus_button.custom_minimum_size = Vector2(38.0, 38.0)
	plus_button.pressed.connect(_board_view.zoom_in)
	zoom_row.add_child(plus_button)

	_zoom_reset_button = Button.new()
	NotLightL10n.bind_text(_zoom_reset_button, "runtime.ui.board_screen.9322bf379d")
	NotLightL10n.bind_tooltip(_zoom_reset_button, "runtime.ui.board_screen.e4f42a165b")
	_zoom_reset_button.theme_type_variation = "GhostButton"
	_zoom_reset_button.custom_minimum_size = Vector2(66.0, 38.0)
	_zoom_reset_button.pressed.connect(_board_view.reset_view)
	zoom_row.add_child(_zoom_reset_button)

	_monitor_panel = PanelContainer.new()
	_monitor_panel.theme_type_variation = "FloatingPanel"
	_monitor_panel.z_index = 300
	add_child(_monitor_panel)
	_monitor_strip = PerformanceMonitorStrip.new()
	_monitor_strip.visibility_layout_changed.connect(_update_bottom_layout)
	_monitor_panel.add_child(_monitor_strip)

	_developer_panel_container = PanelContainer.new()
	_developer_panel_container.theme_type_variation = "FloatingPanel"
	_developer_panel_container.z_index = 300
	_developer_panel_container.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_developer_panel_container)
	_developer_panel = DeveloperDiagnosticsPanel.new()
	_developer_panel.visibility_layout_changed.connect(_update_bottom_layout)
	_developer_panel_container.add_child(_developer_panel)

func _build_hint() -> void:
	_hint_panel = PanelContainer.new()
	var hint: PanelContainer = _hint_panel
	hint.theme_type_variation = "SoftPanel"
	hint.z_index = 300
	hint.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The label owns its own two-line clipping. Avoid clipping the whole panel's
	# child layout while Godot recalculates autowrap height on resize.
	hint.clip_contents = false
	add_child(hint)
	_hint_label = Label.new()
	NotLightL10n.bind_text(_hint_label, "board.hint.select")
	_hint_label.theme_type_variation = "CaptionLabel"
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.max_lines_visible = 2
	_hint_label.clip_text = true
	_hint_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hint_label.add_theme_color_override("font_color", NotLightTheme.semantic_color("text"))
	hint.add_child(_hint_label)


func _build_welcome_panel() -> void:
	_welcome_panel = PanelContainer.new()
	_welcome_panel.theme_type_variation = "CardPanel"
	_welcome_panel.z_index = 250
	_welcome_panel.set_anchors_preset(Control.PRESET_CENTER)
	_welcome_panel.position = Vector2(-260.0, -126.0)
	_welcome_panel.size = Vector2(520.0, 252.0)
	_welcome_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_welcome_panel)

	var center: CenterContainer = CenterContainer.new()
	_welcome_panel.add_child(center)
	var content: VBoxContainer = VBoxContainer.new()
	content.custom_minimum_size = Vector2(440.0, 0.0)
	content.add_theme_constant_override("separation", 12)
	center.add_child(content)
	var icon: Label = Label.new()
	icon.text = "∞"
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.add_theme_font_size_override("font_size", 48)
	icon.add_theme_color_override("font_color", NotLightTheme.semantic_color("accent"))
	content.add_child(icon)
	var title: Label = Label.new()
	NotLightL10n.bind_text(title, "runtime.ui.board_screen.f9d8280230")
	title.theme_type_variation = "TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)
	var description: Label = Label.new()
	NotLightL10n.bind_text(description, "runtime.ui.board_screen.d4bfd629b1")
	description.theme_type_variation = "BodyMutedLabel"
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(description)
	var hint: Label = Label.new()
	NotLightL10n.bind_text(hint, "runtime.ui.board_screen.9ceb6ce3f2")
	hint.theme_type_variation = "CaptionLabel"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(hint)


func _build_rename_dialog() -> void:
	_rename_dialog = NameDialog.new()
	_rename_dialog.submitted.connect(_rename_current_board)
	add_child(_rename_dialog)


func _build_resource_rename_controller() -> void:
	_resource_rename_controller = ResourceRenameController.new()
	_resource_rename_controller.error_requested.connect(_show_error)
	add_child(_resource_rename_controller)
	_resource_rename_controller.configure(asset_library, note_repository)


func _build_asset_rename_dialog() -> void:
	_asset_rename_dialog = NameDialog.new()
	_asset_rename_dialog.submitted.connect(_rename_selected_asset)
	add_child(_asset_rename_dialog)


func _build_image_import_dialog() -> void:
	_image_import_dialog = FileDialog.new()
	_image_import_dialog.mode_overrides_title = false
	_image_import_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	_image_import_dialog.title = NotLightL10n.text("board.import.image_title")
	_image_import_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_image_import_dialog.use_native_dialog = true
	_image_import_dialog.filters = AssetImportCapabilities.file_dialog_filters(AssetKinds.IMAGE)
	_image_import_dialog.files_selected.connect(_on_image_files_selected)
	add_child(_image_import_dialog)


func _build_pdf_import_dialog() -> void:
	_pdf_import_dialog = FileDialog.new()
	_pdf_import_dialog.mode_overrides_title = false
	_pdf_import_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	_pdf_import_dialog.title = NotLightL10n.text("board.import.pdf_title")
	_pdf_import_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_pdf_import_dialog.use_native_dialog = true
	_pdf_import_dialog.filters = AssetImportCapabilities.file_dialog_filters(AssetKinds.PDF)
	_pdf_import_dialog.files_selected.connect(_on_pdf_files_selected)
	add_child(_pdf_import_dialog)


func _build_video_import_dialog() -> void:
	_video_import_dialog = FileDialog.new()
	_video_import_dialog.mode_overrides_title = false
	_video_import_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	_video_import_dialog.title = NotLightL10n.text("board.import.video_title")
	_video_import_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_video_import_dialog.use_native_dialog = true
	_video_import_dialog.filters = AssetImportCapabilities.file_dialog_filters(AssetKinds.VIDEO)
	_video_import_dialog.files_selected.connect(_on_video_files_selected)
	add_child(_video_import_dialog)


func _build_audio_import_dialog() -> void:
	_audio_import_dialog = FileDialog.new()
	_audio_import_dialog.mode_overrides_title = false
	_audio_import_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	_audio_import_dialog.title = NotLightL10n.text("board.import.audio_title")
	_audio_import_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_audio_import_dialog.use_native_dialog = true
	_audio_import_dialog.filters = AssetImportCapabilities.file_dialog_filters(AssetKinds.AUDIO)
	_audio_import_dialog.files_selected.connect(_on_audio_files_selected)
	add_child(_audio_import_dialog)


func _build_settings_dialog() -> void:
	_settings_dialog = SettingsDialog.new()
	_settings_dialog.allow_hub_exit = true
	_settings_dialog.hub_requested.connect(_request_back)
	_settings_dialog.visible = false
	add_child(_settings_dialog)
	_bind_spatial_input_ownership_control(_settings_dialog)


func _build_microphone_permission_dialog() -> void:
	_microphone_permission_dialog = MicrophonePermissionDialog.new()
	_microphone_permission_dialog.allow_requested.connect(_on_microphone_permission_allowed)
	_microphone_permission_dialog.decline_requested.connect(_on_microphone_permission_declined)
	_microphone_permission_dialog.system_settings_requested.connect(_open_system_microphone_settings)
	add_child(_microphone_permission_dialog)
	_bind_spatial_input_ownership_window(_microphone_permission_dialog)


func _build_command_history_overlay() -> void:
	_command_history_overlay = CommandHistoryOverlay.new()
	_command_history_overlay.steps_committed.connect(_on_history_steps_committed)
	_command_history_overlay.cancelled.connect(_on_history_overlay_cancelled)
	add_child(_command_history_overlay)
	_bind_spatial_input_ownership_control(_command_history_overlay)
	_history_hold_timer = Timer.new()
	_history_hold_timer.one_shot = true
	_history_hold_timer.wait_time = HISTORY_HOLD_SECONDS
	_history_hold_timer.timeout.connect(_on_history_hold_timeout)
	add_child(_history_hold_timer)


func _build_clipboard_history_overlay() -> void:
	_clipboard_history_overlay = ClipboardHistoryOverlay.new()
	_clipboard_history_overlay.entry_committed.connect(_on_clipboard_history_entry_committed)
	add_child(_clipboard_history_overlay)
	_bind_spatial_input_ownership_control(_clipboard_history_overlay)


func _build_drawing_value_overlay() -> void:
	_drawing_value_overlay = GestureValueOverlay.new()
	_drawing_value_overlay.value_previewed.connect(_on_drawing_width_previewed)
	_drawing_value_overlay.value_committed.connect(_on_drawing_width_committed)
	_drawing_value_overlay.value_cancelled.connect(_on_drawing_width_cancelled)
	add_child(_drawing_value_overlay)
	_bind_spatial_input_ownership_control(_drawing_value_overlay)


func _build_formula_value_overlay() -> void:
	_formula_value_overlay = GestureValueOverlay.new()
	_formula_value_overlay.name = "FormulaScaleGestureValueOverlay"
	_formula_value_overlay.value_previewed.connect(_on_formula_scale_previewed)
	_formula_value_overlay.value_committed.connect(_on_formula_scale_committed)
	_formula_value_overlay.value_cancelled.connect(_on_formula_scale_cancelled)
	add_child(_formula_value_overlay)
	_bind_spatial_input_ownership_control(_formula_value_overlay)


func _build_rotation_value_overlay() -> void:
	_rotation_value_overlay = GestureValueOverlay.new()
	_rotation_value_overlay.name = "BoardRotationGestureValueOverlay"
	_rotation_value_overlay.value_previewed.connect(_on_rotation_previewed)
	_rotation_value_overlay.value_committed.connect(_on_rotation_committed)
	_rotation_value_overlay.value_cancelled.connect(_on_rotation_cancelled)
	add_child(_rotation_value_overlay)
	_bind_spatial_input_ownership_control(_rotation_value_overlay)


func _build_interaction_value_overlay() -> void:
	_interaction_value_overlay = GestureValueOverlay.new()
	_interaction_value_overlay.name = "BoardMotorGestureValueOverlay"
	_interaction_value_overlay.value_previewed.connect(_on_interaction_value_previewed)
	_interaction_value_overlay.value_committed.connect(_on_interaction_value_committed)
	_interaction_value_overlay.value_cancelled.connect(_on_interaction_value_cancelled)
	add_child(_interaction_value_overlay)
	_bind_spatial_input_ownership_control(_interaction_value_overlay)


func _on_interaction_value_previewed(value: float) -> void:
	_apply_interaction_value(value)


func _on_interaction_value_committed(value: float) -> void:
	_apply_interaction_value(value)
	if _interaction_value_target == InteractionValueTarget.BOARD_SCALE and session != null and _interaction_value_entity_id > 0 and session.runtime.model.contains(_interaction_value_entity_id):
		var after_bounds: Rect2 = session.runtime.model.get_entity_bounds(_interaction_value_entity_id)
		if after_bounds != _interaction_value_before_bounds:
			var ids: PackedInt64Array = PackedInt64Array([_interaction_value_entity_id])
			var before_bounds: Array[Rect2] = [_interaction_value_before_bounds]
			var after_bounds_array: Array[Rect2] = [after_bounds]
			var before_rotations: PackedFloat32Array = PackedFloat32Array([_interaction_value_before_rotation])
			var after_rotations: PackedFloat32Array = PackedFloat32Array([_interaction_value_before_rotation])
			var command: TransformEntitiesCommand = TransformEntitiesCommand.new(ids, before_bounds, after_bounds_array, before_rotations, after_rotations)
			command.label = NotLightL10n.text("board.scale.command")
			command.merge_key = StringName()
			session.runtime.commands.record_applied(command)
	elif _interaction_value_target == InteractionValueTarget.PDF_PAGE and session != null and _interaction_value_entity_id > 0 and session.runtime.model.pdfs.contains(_interaction_value_entity_id):
		var after_page: int = session.runtime.model.pdfs.get_page_index(_interaction_value_entity_id)
		if after_page != _interaction_value_before_pdf_page:
			var page_command: UpdatePdfPageCommand = UpdatePdfPageCommand.new(_interaction_value_entity_id, _interaction_value_before_pdf_page, after_page)
			session.runtime.commands.record_applied(page_command)
	_reset_interaction_value_target()


func _on_interaction_value_cancelled(_original_value: float) -> void:
	match _interaction_value_target:
		InteractionValueTarget.BOARD_ZOOM:
			if _board_view != null:
				_board_view.set_zoom(_interaction_value_original, _board_view.get_pointer_screen_position())
		InteractionValueTarget.BOARD_SCALE:
			if session != null and _interaction_value_entity_id > 0 and session.runtime.model.contains(_interaction_value_entity_id):
				session.runtime.set_entity_transform(_interaction_value_entity_id, _interaction_value_before_bounds, _interaction_value_before_rotation)
				_board_view.notify_transform_preview()
		InteractionValueTarget.VIDEO_SEEK:
			if _video_player_pool != null:
				_video_player_pool.seek_to(_interaction_value_entity_id, _interaction_value_original)
		InteractionValueTarget.VIDEO_VOLUME:
			if _video_player_pool != null:
				_video_player_pool.set_volume_normalized(_interaction_value_entity_id, _interaction_value_original / 100.0)
		InteractionValueTarget.AUDIO_SEEK:
			if _audio_player_pool != null:
				_audio_player_pool.seek_to(_interaction_value_entity_id, _interaction_value_original)
		InteractionValueTarget.AUDIO_VOLUME:
			if _audio_player_pool != null:
				_audio_player_pool.set_volume_normalized(_interaction_value_entity_id, _interaction_value_original / 100.0)
		InteractionValueTarget.PDF_PAGE:
			if _board_view != null:
				_board_view.preview_pdf_page(_interaction_value_entity_id, _interaction_value_before_pdf_page)
	_reset_interaction_value_target()


func _apply_interaction_value(value: float) -> void:
	match _interaction_value_target:
		InteractionValueTarget.BOARD_ZOOM:
			if _board_view != null:
				_board_view.set_zoom(value / 100.0, _board_view.get_pointer_screen_position())
		InteractionValueTarget.BOARD_SCALE:
			if session != null and _interaction_value_entity_id > 0 and session.runtime.model.contains(_interaction_value_entity_id):
				var factor: float = maxf(0.01, value / 100.0)
				var center: Vector2 = _interaction_value_before_bounds.get_center()
				var next_size: Vector2 = Vector2(maxf(18.0, _interaction_value_before_bounds.size.x * factor), maxf(18.0, _interaction_value_before_bounds.size.y * factor))
				var next_bounds: Rect2 = Rect2(center - next_size * 0.5, next_size)
				session.runtime.set_entity_transform(_interaction_value_entity_id, next_bounds, _interaction_value_before_rotation)
				_board_view.notify_transform_preview()
		InteractionValueTarget.VIDEO_SEEK:
			if _video_player_pool != null:
				_video_player_pool.seek_to(_interaction_value_entity_id, value)
		InteractionValueTarget.VIDEO_VOLUME:
			if _video_player_pool != null:
				_video_player_pool.set_volume_normalized(_interaction_value_entity_id, value / 100.0)
		InteractionValueTarget.AUDIO_SEEK:
			if _audio_player_pool != null:
				_audio_player_pool.seek_to(_interaction_value_entity_id, value)
		InteractionValueTarget.AUDIO_VOLUME:
			if _audio_player_pool != null:
				_audio_player_pool.set_volume_normalized(_interaction_value_entity_id, value / 100.0)
		InteractionValueTarget.PDF_PAGE:
			if _board_view != null:
				_board_view.preview_pdf_page(_interaction_value_entity_id, int(round(value)) - 1)


func _reset_interaction_value_target() -> void:
	_interaction_value_target = InteractionValueTarget.NONE
	_interaction_value_entity_id = 0
	_interaction_value_original = 0.0
	_interaction_value_before_bounds = Rect2()
	_interaction_value_before_rotation = 0.0
	_interaction_value_before_pdf_page = 0


func _refresh_board_spatial_button(enabled: bool = false) -> void:
	if _board_spatial_button == null:
		return
	var active: bool = _board_view.is_cursor_navigation_enabled() if _board_view != null else enabled
	_board_spatial_button.set_pressed_no_signal(active)
	_board_spatial_button.tooltip_text = NotLightL10n.text("spatial_navigation.board_disable_help" if active else "spatial_navigation.board_enable_help")


func _on_rotation_previewed(value: float) -> void:
	_apply_rotation_preview(value)


func _on_rotation_committed(value: float) -> void:
	if session == null or _rotation_entity_id <= 0 or not session.runtime.model.contains(_rotation_entity_id):
		_reset_rotation_target()
		return
	_apply_rotation_preview(value)
	var after_rotation: float = session.runtime.model.transforms.get_rotation(_rotation_entity_id)
	if not is_equal_approx(after_rotation, _rotation_before_rotation):
		var ids: PackedInt64Array = PackedInt64Array([_rotation_entity_id])
		var before_bounds: Array[Rect2] = [_rotation_before_bounds]
		var after_bounds: Array[Rect2] = [session.runtime.model.get_entity_bounds(_rotation_entity_id)]
		var before_rotations: PackedFloat32Array = PackedFloat32Array([_rotation_before_rotation])
		var after_rotations: PackedFloat32Array = PackedFloat32Array([after_rotation])
		var command: TransformEntitiesCommand = TransformEntitiesCommand.new(
			ids, before_bounds, after_bounds, before_rotations, after_rotations
		)
		command.label = NotLightL10n.text("board.rotation.command")
		command.merge_key = StringName()
		session.runtime.commands.record_applied(command)
	_reset_rotation_target()


func _on_rotation_cancelled(_original_value: float) -> void:
	if session != null and _rotation_entity_id > 0 and session.runtime.model.contains(_rotation_entity_id):
		session.runtime.set_entity_transform(_rotation_entity_id, _rotation_before_bounds, _rotation_before_rotation)
		if _board_view != null:
			_board_view.notify_transform_preview()
	_reset_rotation_target()


func _apply_rotation_preview(value: float) -> void:
	if session == null or _rotation_entity_id <= 0 or not session.runtime.model.contains(_rotation_entity_id):
		return
	var rotation: float = BoardTransformGeometry.normalize_rotation(deg_to_rad(value))
	session.runtime.set_entity_transform(_rotation_entity_id, _rotation_before_bounds, rotation)
	if _board_view != null:
		_board_view.notify_transform_preview()


func _reset_rotation_target() -> void:
	_rotation_entity_id = 0
	_rotation_before_bounds = Rect2()
	_rotation_before_rotation = 0.0


func _on_formula_scale_previewed(value: float) -> void:
	if _formula_scale_target == FormulaScaleTarget.EDITOR and _formula_editor != null:
		_formula_editor.action_set_scale(value)


func _on_formula_scale_committed(value: float) -> void:
	if _formula_scale_target == FormulaScaleTarget.EDITOR and _formula_editor != null:
		_formula_editor.action_set_scale(value)
	elif _formula_scale_target == FormulaScaleTarget.SELECTED_FORMULA:
		_commit_selected_formula_scale(value)
	_formula_scale_original = value
	_reset_formula_scale_target()


func _on_formula_scale_cancelled(original_value: float) -> void:
	if _formula_scale_target == FormulaScaleTarget.EDITOR and _formula_editor != null:
		_formula_editor.action_set_scale(original_value)
	_reset_formula_scale_target()


func _commit_selected_formula_scale(value: float) -> bool:
	if session == null or _formula_scale_entity_id <= 0 or _formula_scale_before_record.is_empty():
		return false
	if not session.runtime.model.formulas.contains(_formula_scale_entity_id):
		return false
	var after: Dictionary = _formula_scale_before_record.duplicate(true)
	after["font_scale"] = clampf(value, FormulaStore.MIN_FONT_SCALE, FormulaStore.MAX_FONT_SCALE)
	if FormulaRenderService.normalize_record(_formula_scale_before_record) == FormulaRenderService.normalize_record(after):
		return true
	return session.execute_command(UpdateFormulaCommand.new(_formula_scale_entity_id, _formula_scale_before_record, after))


func _reset_formula_scale_target() -> void:
	_formula_scale_target = FormulaScaleTarget.NONE
	_formula_scale_entity_id = 0
	_formula_scale_before_record = {}


func _build_possible_formula_paste_dialog() -> void:
	_possible_formula_paste_dialog = PossibleFormulaPasteDialog.new()
	_possible_formula_paste_dialog.paste_as_text_requested.connect(_on_possible_formula_paste_as_text)
	_possible_formula_paste_dialog.paste_as_formula_requested.connect(_on_possible_formula_paste_as_formula)
	_possible_formula_paste_dialog.edit_formula_requested.connect(_on_possible_formula_edit_requested)
	add_child(_possible_formula_paste_dialog)
	_bind_spatial_input_ownership_control(_possible_formula_paste_dialog)
	if formula_render != null:
		_possible_formula_paste_dialog.configure(formula_render)


func _build_error_message() -> void:
	_error_panel = PanelContainer.new()
	_error_panel.theme_type_variation = "FloatingPanel"
	_error_panel.z_index = 900
	_error_panel.visible = false
	_error_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_error_panel.offset_left = -260.0
	_error_panel.offset_top = 160.0
	_error_panel.offset_right = 260.0
	_error_panel.offset_bottom = 216.0
	add_child(_error_panel)
	_error_label = Label.new()
	_error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_error_label.add_theme_color_override("font_color", NotLightTheme.semantic_color("danger"))
	_error_panel.add_child(_error_label)
	_error_timer = Timer.new()
	_error_timer.one_shot = true
	_error_timer.wait_time = 4.0
	_error_timer.timeout.connect(func() -> void: _error_panel.visible = false)
	add_child(_error_timer)




func flush_view_state() -> void:
	if _board_view == null or session == null:
		return
	_board_view.commit_active_editor()
	_board_view.flush_view_state()
	session.update_view_state(_board_view.get_view_state())


func _request_back() -> void:
	if not finish_embedded_if_active():
		return
	if is_instance_valid(_transform_panel):
		_transform_panel.cancel()
	_discard_formula_draft()
	flush_view_state()
	back_requested.emit()


func _save_now() -> void:
	if not finish_embedded_if_active():
		return
	_discard_formula_draft()
	if session == null:
		return
	flush_view_state()
	session.request_save()


func _set_active_tool(tool_id: StringName) -> void:
	if session == null:
		return
	_board_view.cancel_visual_interaction()
	if tool_id == BoardToolController.TOOL_DRAW and session.runtime.tools.active_tool_id == tool_id:
		if _drawing_palette != null and _tool_rail != null:
			if _main_ui_hidden:
				_drawing_palette_restore = true
			else:
				_drawing_palette.set_tool_active(true, size, _tool_rail.get_global_rect())
	else:
		session.runtime.tools.set_active_tool(tool_id)


func _on_drawing_started() -> void:
	if _drawing_palette != null:
		_drawing_palette_restore = false
		_drawing_palette.hide()



func _on_view_state_changed(view_state: Dictionary) -> void:
	if session != null:
		session.update_view_state(view_state)


func _on_zoom_changed(value: float) -> void:
	if _zoom_label != null:
		_zoom_label.text = NotLightL10n.text("ui.format.percent_int") % int(round(value * 100.0))


func _on_metadata_changed(new_metadata: Dictionary) -> void:
	_board_display_name = str(new_metadata.get("name", NotLightL10n.text("notes.untitled")))
	_update_title_save_marker()


func _on_save_state_changed(state: BoardSession.SaveState, message: String) -> void:
	_save_state = state
	_update_title_save_marker()
	if _save_button != null:
		_save_button.tooltip_text = NotLightL10n.text("ui.format.save_shortcut") % message
	if state == BoardSession.SaveState.ERROR:
		_show_error(message)


func _update_title_save_marker() -> void:
	if _title_button == null:
		return
	var has_unsaved_changes: bool = _save_state != BoardSession.SaveState.SAVED
	_title_button.text = NotLightL10n.text("ui.format.unsaved_title") % _board_display_name if has_unsaved_changes else _board_display_name
	_title_button.tooltip_text = NotLightL10n.text("ui.format.two_parts") % [
		NotLightL10n.text("hub.board.rename_title"),
		NotLightL10n.text("runtime.ui.board_screen.e794f7ddab") if has_unsaved_changes else NotLightL10n.text("runtime.ui.board_screen.34ec4378c7"),
	]


func _on_history_changed(can_undo: bool, can_redo: bool, undo_label: String, redo_label: String) -> void:
	if _undo_button != null:
		_undo_button.disabled = not can_undo
		_undo_button.tooltip_text = NotLightL10n.text("runtime.ui.board_screen.1fa1d2b45b") % undo_label if can_undo else NotLightL10n.text("runtime.ui.board_screen.2d3cb29c27")
	if _redo_button != null:
		_redo_button.disabled = not can_redo
		_redo_button.tooltip_text = NotLightL10n.text("runtime.ui.board_screen.1c636be91e") % redo_label if can_redo else NotLightL10n.text("runtime.ui.board_screen.b3e166622f")


func _on_active_tool_changed(tool_id: StringName) -> void:
	if _hand_button != null:
		_hand_button.button_pressed = tool_id == BoardToolController.TOOL_HAND
	if _select_button != null:
		_select_button.button_pressed = tool_id == BoardToolController.TOOL_SELECT
	if _text_button != null:
		_text_button.button_pressed = tool_id == BoardToolController.TOOL_TEXT
	if _draw_button != null:
		_draw_button.button_pressed = tool_id == BoardToolController.TOOL_DRAW
	if _formula_button != null:
		_formula_button.button_pressed = tool_id == BoardToolController.TOOL_FORMULA
	_board_view.set_active_tool(tool_id)
	if _drawing_palette != null and _tool_rail != null:
		if _main_ui_hidden:
			_drawing_palette_restore = tool_id == BoardToolController.TOOL_DRAW
		_drawing_palette.set_tool_active(not _main_ui_hidden and tool_id == BoardToolController.TOOL_DRAW, size, _tool_rail.get_global_rect())
	_refresh_context_toolbars()
	_update_hint_text()


func _active_video_budget() -> int:
	if settings == null:
		return 10
	return clampi(int(settings.get_performance_budget().get("active_video_players", 10)), 1, AppSettingsStore.MAX_VIDEO_PLAYERS)


func _active_audio_budget() -> int:
	# Audio players are much lighter than video players, but bounded materialization
	# keeps a dense board predictable even when many cards were started manually.
	if settings == null:
		return AudioPlayerPool.DEFAULT_MAX_ACTIVE_PLAYERS
	var video_budget: int = int(settings.get_performance_budget().get("active_video_players", 10))
	return clampi(maxi(6, video_budget * 2), 6, 24)


func _active_module_budget() -> int:
	if settings == null:
		return ModuleSurfacePool.DEFAULT_MAX_ACTIVE_SURFACES
	return clampi(
		int(settings.get_performance_budget().get("active_module_surfaces", ModuleSurfacePool.DEFAULT_MAX_ACTIVE_SURFACES)),
		AppSettingsStore.MIN_MODULE_SURFACES,
		AppSettingsStore.MAX_MODULE_SURFACES
	)


func _active_note_workspace_budget() -> int:
	if settings == null:
		return NoteBoardSurfacePool.DEFAULT_MAX_ACTIVE_SURFACES
	return clampi(
		int(
			settings.get_performance_budget().get(
				"active_note_workspace_surfaces",
				NoteBoardSurfacePool.DEFAULT_MAX_ACTIVE_SURFACES
			)
		),
		AppSettingsStore.MIN_NOTE_WORKSPACE_SURFACES,
		AppSettingsStore.MAX_NOTE_WORKSPACE_SURFACES
	)


func _on_board_interaction_activity() -> void:
	# Keep this connection bound to BoardScreen rather than a particular session
	# instance. configure() can be called again during application lifetime, and a
	# stale callable would otherwise keep resetting the previous session's clock.
	if session != null:
		session.notify_user_activity()


func _on_settings_changed(snapshot: Dictionary) -> void:
	if settings != null and session != null:
		var signature: int = hash(settings.render_policy_snapshot())
		if signature != _applied_render_policy_signature:
			_applied_render_policy_signature = signature
			settings.apply_render_policy(session.runtime.render_policy)
			_board_view.refresh_render_policy()
	_board_view.apply_settings(snapshot)
	if _alignment_toggle != null:
		_alignment_toggle.set_pressed_no_signal(bool(snapshot.get("spatial_alignment_enabled", true)))
	if is_instance_valid(_space_editor):
		_space_editor.board_view.set_spatial_alignment_enabled(bool(snapshot.get("spatial_alignment_enabled", true)))
	# Slider changes are intentionally cheap. Rebuilding palette-dependent retained
	# drawing and propagating theme changes through pooled surfaces on every pointer
	# sample made otherwise-native HSliders feel as if they lagged behind the mouse.
	# Only palette mutations need those operations; numeric/render budgets are applied
	# independently and remain live.
	var palette_signature: String = _settings_palette_signature(snapshot)
	if palette_signature != _applied_palette_signature:
		_applied_palette_signature = palette_signature
		_board_view.refresh_palette()
		if _module_surface_pool != null:
			_module_surface_pool.push_theme_changed()
		if _note_surface_pool != null:
			_note_surface_pool.push_theme_changed()
	if _video_player_pool != null:
		_video_player_pool.set_active_player_budget(_active_video_budget())
	if _module_surface_pool != null:
		_module_surface_pool.set_active_surface_budget(_active_module_budget())
	if _note_surface_pool != null:
		_note_surface_pool.set_active_surface_budget(_active_note_workspace_budget())
	_update_bottom_layout()
	# Live video/module/rich-Notes budgets are safe to adjust while a board is open.
	# Lowering a pool deterministically releases presentation instances only; canonical
	# board/module/note state remains host-owned. Raising a pool allocates nothing until
	# the user activates another player/surface.
	_update_hint_text()


func _settings_palette_signature(snapshot: Dictionary) -> String:
	return JSON.stringify([
		snapshot.get("palette_id", ""),
		snapshot.get("custom_palette", {}),
	])


func _update_bottom_layout() -> void:
	if _hint_panel == null:
		return
	_layout_left_controls()
	_layout_status_controls()
	if _drawing_palette != null and _tool_rail != null and _drawing_palette.visible:
		_drawing_palette.update_layout(size, _tool_rail.get_global_rect())
	# Re-evaluate the selected entity kind on resize. Passing the generic
	# context flag to every toolbar can briefly reveal a stale image/video
	# toolbar when another entity type is selected.
	_refresh_context_toolbars()
	if _color_popover != null:
		_color_popover.update_viewport(size)
	_layout_tool_hint()


func _layout_tool_hint() -> void:
	if _hint_panel == null or _hint_label == null:
		return
	var enabled: bool = true
	if settings != null:
		enabled = bool(settings.get_snapshot().get("show_tool_hints", true))
	var editor_open: bool = _formula_editor != null and _formula_editor.visible
	if _main_ui_hidden or not enabled or editor_open or _utility_panel == null or _status_panel == null:
		_hint_panel.visible = false
		return

	const MARGIN: float = 18.0
	const GAP: float = 10.0
	const MIN_WIDTH: float = 260.0
	const MAX_WIDTH: float = 720.0
	const HEIGHT: float = 64.0
	var left: float = _utility_panel.position.x + _utility_panel.size.x + GAP
	var right_limit: float = _status_panel.position.x - GAP
	if _monitor_panel != null and _monitor_panel.visible:
		right_limit = minf(right_limit, _monitor_panel.position.x - GAP)
	var available: float = right_limit - left
	var top: float = maxf(MARGIN, size.y - MARGIN - HEIGHT)

	# Prefer the empty strip immediately to the right of Settings/Save/Undo/Redo.
	# On compact windows, move above that island rather than covering zoom/metrics.
	if available < MIN_WIDTH:
		left = MARGIN
		right_limit = maxf(left + MIN_WIDTH, _status_panel.position.x - GAP)
		if _monitor_panel != null and _monitor_panel.visible:
			right_limit = minf(right_limit, _monitor_panel.position.x - GAP)
		available = right_limit - left
		top = maxf(90.0, _utility_panel.position.y - GAP - HEIGHT)
	if available < 180.0:
		_hint_panel.visible = false
		return

	var width: float = minf(MAX_WIDTH, available)
	_hint_panel.visible = true
	_hint_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_hint_panel.position = Vector2(left, top)
	_hint_panel.size = Vector2(width, HEIGHT)


func _configure_square_icon_button(button: Button) -> void:
	button.custom_minimum_size = Vector2(44.0, 44.0)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 20)


func _layout_left_controls() -> void:
	if _tool_rail == null or _utility_panel == null:
		return
	const TOP_SAFE: float = 86.0
	const BOTTOM_MARGIN: float = 18.0
	const SAFE_GAP: float = 14.0
	var rail_height: float = maxf(220.0, _tool_rail.get_combined_minimum_size().y)
	var utility_height: float = maxf(184.0, _utility_panel.get_combined_minimum_size().y)
	var available: float = maxf(1.0, size.y - TOP_SAFE - BOTTOM_MARGIN - SAFE_GAP)
	var factor: float = minf(1.0, available / (rail_height + utility_height))
	_tool_rail.scale = Vector2.ONE * factor
	_utility_panel.scale = Vector2.ONE * factor
	var visible_rail: float = rail_height * factor
	var visible_utility: float = utility_height * factor
	var utility_top: float = maxf(TOP_SAFE + visible_rail + SAFE_GAP, size.y - BOTTOM_MARGIN - visible_utility)
	var workspace_bottom: float = utility_top - SAFE_GAP
	var centered_top: float = TOP_SAFE + maxf(0.0, (workspace_bottom - TOP_SAFE - visible_rail) * 0.5)
	var rail_top: float = clampf(centered_top, TOP_SAFE, maxf(TOP_SAFE, workspace_bottom - visible_rail))
	_tool_rail.offset_top = rail_top
	_tool_rail.offset_bottom = rail_top + rail_height
	_utility_panel.offset_top = utility_top
	_utility_panel.offset_bottom = utility_top + utility_height


func _on_undo_pressed() -> void:
	_discard_formula_draft()
	action_undo()


func _on_redo_pressed() -> void:
	_discard_formula_draft()
	action_redo()


func _hide_welcome() -> void:
	if _welcome_panel == null or not _welcome_panel.visible:
		return
	var tween: Tween = create_tween()
	tween.tween_property(_welcome_panel, "modulate:a", 0.0, 0.18)
	tween.tween_callback(func() -> void: _welcome_panel.visible = false)


func _on_context_anchor_changed(screen_rect: Rect2, should_show: bool) -> void:
	var was_requested: bool = _text_toolbar_should_show
	_text_toolbar_anchor = screen_rect
	_text_toolbar_should_show = should_show
	# A camera interaction intentionally hides the contextual HUD. On the single
	# false -> true restore edge, rebuild the lightweight toolbar context once so
	# a stale internal visibility flag can never leave the selection HUD hidden.
	# Ordinary camera anchor movement remains reposition-only and does no asset IO.
	if should_show and not was_requested:
		_refresh_context_toolbars()
	else:
		_reposition_context_toolbars()


func _on_selection_context_changed(_selected_ids: PackedInt64Array, _primary_id: int) -> void:
	_close_color_popover()
	_refresh_context_toolbars()
	_update_hint_text()


func _on_runtime_context_changed() -> void:
	_refresh_context_toolbars()
	_mark_board_search_snapshot_dirty()


func _on_text_editor_state_changed(entity_id: int) -> void:
	_editing_text_entity_id = entity_id
	_refresh_context_toolbars()


func _on_text_editor_format_changed() -> void:
	_refresh_context_toolbars()


func _refresh_text_toolbar() -> void:
	_refresh_context_toolbars()


func _refresh_context_toolbars() -> void:
	if session == null:
		return
	if telemetry != null:
		telemetry.record_developer_counter(&"context_refreshes")
	var selected_ids: PackedInt64Array = session.runtime.selection.get_selected_ids()
	var context_ids: PackedInt64Array = selected_ids if not _selection_has_mixed_entity_types() else PackedInt64Array()
	if _text_toolbar != null:
		var editor_context: Dictionary = _board_view.get_editor_format_context() if _editing_text_entity_id > 0 else {}
		_text_toolbar.update_context(
			session.runtime,
			context_ids,
			_editing_text_entity_id,
			editor_context
		)
	if _connector_toolbar != null:
		_connector_toolbar.update_context(session.runtime, context_ids)
	if _image_toolbar != null:
		var image_id: int = _selected_image_id()
		if image_id > 0 and asset_library != null:
			var asset_id: String = session.runtime.model.images.get_asset_id(image_id)
			var asset: Dictionary = asset_library.get_asset(asset_id)
			var source_path: String = asset_library.resolve_asset_path(asset_id)
			var image_source_available: bool = (
				not asset.is_empty()
				and not source_path.is_empty()
				and FileAccess.file_exists(source_path)
			)
			var image_instance_title: String = session.runtime.model.images.get_instance_title(image_id)
			var image_display_name: String = image_instance_title if not image_instance_title.is_empty() else str(asset.get("display_name", NotLightL10n.text("board.asset.image")))
			_image_toolbar.configure(image_display_name, image_source_available)
	if _pdf_toolbar != null:
		var pdf_id: int = _selected_pdf_id()
		if pdf_id > 0 and asset_library != null:
			var pdf_asset_id: String = session.runtime.model.pdfs.get_asset_id(pdf_id)
			var pdf_asset: Dictionary = asset_library.get_asset(pdf_asset_id)
			var pdf_source_path: String = asset_library.resolve_asset_path(pdf_asset_id)
			var pdf_source_available: bool = not pdf_asset.is_empty() and not pdf_source_path.is_empty() and FileAccess.file_exists(pdf_source_path)
			var pdf_instance_title: String = session.runtime.model.pdfs.get_instance_title(pdf_id)
			var pdf_display_name: String = pdf_instance_title if not pdf_instance_title.is_empty() else str(pdf_asset.get("display_name", NotLightL10n.text("library.kind.pdf")))
			_pdf_toolbar.configure(pdf_display_name, pdf_source_available, session.runtime.model.pdfs.get_page_index(pdf_id), session.runtime.model.pdfs.get_page_count(pdf_id))
	if _video_toolbar != null:
		var video_id: int = _selected_video_id()
		if video_id > 0 and asset_library != null:
			var video_asset_id: String = session.runtime.model.videos.get_asset_id(video_id)
			var video_asset: Dictionary = asset_library.get_asset(video_asset_id)
			var playback_path: String = video_media.resolve_playback_path(video_asset_id) if video_media != null else asset_library.resolve_asset_path(video_asset_id)
			var video_source_available: bool = not video_asset.is_empty() and not playback_path.is_empty() and FileAccess.file_exists(playback_path)
			var video_instance_title: String = session.runtime.model.videos.get_instance_title(video_id)
			var video_display_name: String = video_instance_title if not video_instance_title.is_empty() else str(video_asset.get("display_name", NotLightL10n.text("board.asset.video")))
			_video_toolbar.configure(
				video_display_name,
				video_source_available,
				video_media != null and video_media.tools_available()
			)
	if _audio_toolbar != null:
		var audio_id: int = _selected_audio_id()
		if audio_id > 0 and asset_library != null:
			var audio_asset_id: String = session.runtime.model.audios.get_asset_id(audio_id)
			var audio_asset: Dictionary = asset_library.get_asset(audio_asset_id)
			var audio_source_path: String = asset_library.resolve_asset_path(audio_asset_id)
			# A valid source is enough to enable Play. Unsupported/native-large formats
			# are prepared only after the user actually opens the player.
			var audio_source_available: bool = not audio_asset.is_empty() and not audio_source_path.is_empty() and FileAccess.file_exists(audio_source_path)
			var audio_instance_title: String = session.runtime.model.audios.get_instance_title(audio_id)
			var audio_display_name: String = audio_instance_title if not audio_instance_title.is_empty() else str(audio_asset.get("display_name", NotLightL10n.text("board.asset.audio")))
			_audio_toolbar.configure(audio_display_name, audio_source_available)
	if _stroke_toolbar != null:
		_stroke_toolbar.update_context(session.runtime, context_ids)
	if _formula_toolbar != null:
		_formula_toolbar.update_context(session.runtime, context_ids)
	_reposition_context_toolbars()


func _reposition_context_toolbars() -> void:
	if session == null:
		return
	if telemetry != null:
		telemetry.record_developer_counter(&"context_repositions")
	var editor_blocks_context: bool = _formula_editor != null and _formula_editor.visible
	var fullscreen_media_blocks_context: bool = _video_player_pool != null and _video_player_pool.has_expanded_player()
	var entity_context_allowed: bool = (
		session.runtime.tools.active_tool_id != BoardToolController.TOOL_DRAW
		and not editor_blocks_context
		and not fullscreen_media_blocks_context
	)
	var group_selected: bool = session.runtime.groups.selected_group(session.runtime.selection.get_selected_ids()) > 0
	var show_anchor: bool = _text_toolbar_should_show and entity_context_allowed and not _selection_has_mixed_entity_types() and not group_selected
	if _text_toolbar != null:
		_text_toolbar.set_toolbar_anchor(_text_toolbar_anchor, size, show_anchor)
	if _connector_toolbar != null:
		_connector_toolbar.set_toolbar_anchor(_text_toolbar_anchor, size, show_anchor)
	if _image_toolbar != null:
		_image_toolbar.set_toolbar_anchor(_text_toolbar_anchor, size, _selected_image_id() > 0 and show_anchor)
	if _pdf_toolbar != null:
		_pdf_toolbar.set_toolbar_anchor(_text_toolbar_anchor, size, _selected_pdf_id() > 0 and show_anchor)
	if _video_toolbar != null:
		_video_toolbar.set_toolbar_anchor(_text_toolbar_anchor, size, _selected_video_id() > 0 and show_anchor)
	if _audio_toolbar != null:
		_audio_toolbar.set_toolbar_anchor(_text_toolbar_anchor, size, _selected_audio_id() > 0 and show_anchor)
	if _stroke_toolbar != null:
		_stroke_toolbar.set_toolbar_anchor(_text_toolbar_anchor, size, _selected_stroke_id() > 0 and show_anchor)
	if _formula_toolbar != null:
		_formula_toolbar.set_toolbar_anchor(_text_toolbar_anchor, size, _selected_formula_id() > 0 and show_anchor)
	_reposition_rich_toolbar(show_anchor)
	_reposition_group_toolbar(_text_toolbar_should_show and entity_context_allowed)


func _developer_diagnostics_context() -> Dictionary:
	if session == null:
		return {}
	var model: BoardModel = session.runtime.model
	var primary_id: int = session.runtime.selection.primary_id
	var primary_type: String = ""
	if primary_id > 0 and model.contains(primary_id):
		primary_type = String(model.get_entity_type(primary_id))
	var visible_toolbars: int = 0
	visible_toolbars += 1 if _text_toolbar != null and _text_toolbar.visible else 0
	visible_toolbars += 1 if _connector_toolbar != null and _connector_toolbar.visible else 0
	visible_toolbars += 1 if _image_toolbar != null and _image_toolbar.visible else 0
	visible_toolbars += 1 if _pdf_toolbar != null and _pdf_toolbar.visible else 0
	visible_toolbars += 1 if _video_toolbar != null and _video_toolbar.visible else 0
	visible_toolbars += 1 if _audio_toolbar != null and _audio_toolbar.visible else 0
	visible_toolbars += 1 if _stroke_toolbar != null and _stroke_toolbar.visible else 0
	visible_toolbars += 1 if _formula_toolbar != null and _formula_toolbar.visible else 0
	var result: Dictionary = {
		"objects_total": model.entities.size(),
		"objects_text": model.text_blocks.size(),
		"objects_images": model.images.size(),
		"objects_pdfs": model.pdfs.size(),
		"objects_videos": model.videos.size(),
		"objects_audios": model.audios.size(),
		"objects_modules": model.modules.size(),
		"objects_strokes": model.strokes.size(),
		"objects_connectors": model.connectors.size(),
		"spatial_index_size": session.runtime.spatial_index.size(),
		"selection_count": session.runtime.selection.size(),
		"selection_primary_type": primary_type,
		"model_revision": model.revision,
		"stroke_revision": model.stroke_revision,
		"performance_profile": _performance_profile_name(),
		"context_anchor_requested": _text_toolbar_should_show,
		"context_visible_toolbars": visible_toolbars,
		"context_text_toolbar_visible": _text_toolbar != null and _text_toolbar.visible,
		"context_connector_toolbar_visible": _connector_toolbar != null and _connector_toolbar.visible,
		"context_image_toolbar_visible": _image_toolbar != null and _image_toolbar.visible,
		"context_video_toolbar_visible": _video_toolbar != null and _video_toolbar.visible,
		"context_audio_toolbar_visible": _audio_toolbar != null and _audio_toolbar.visible,
		"context_stroke_toolbar_visible": _stroke_toolbar != null and _stroke_toolbar.visible,
		"audio_players_active": _audio_player_pool.active_count() if _audio_player_pool != null else 0,
		"video_players_active": _video_player_pool.active_count() if _video_player_pool != null else 0,
		"module_surfaces_active": _module_surface_pool.active_count() if _module_surface_pool != null else 0,
		"module_surfaces_budget": _active_module_budget(),
		"voice_recording_active": voice_recording != null and voice_recording.is_recording(),
		"voice_pending_jobs": _pending_voice_jobs.size(),
		"voice_input_enabled": voice_recording != null and voice_recording.audio_input_enabled(),
		"voice_consent_state": settings.microphone_consent_state if settings != null else AppSettingsStore.MICROPHONE_CONSENT_UNKNOWN,
	}
	if _board_view != null:
		result.merge(_board_view.get_developer_diagnostics_snapshot(), true)
	if _note_surface_pool != null:
		result.merge(_note_surface_pool.get_developer_diagnostics_snapshot(), true)
	if _module_surface_pool != null:
		result.merge(_module_surface_pool.get_developer_diagnostics_snapshot(), true)
	if _video_player_pool != null:
		result.merge(_video_player_pool.get_developer_diagnostics_snapshot(), true)
	if _audio_player_pool != null:
		result.merge(_audio_player_pool.get_developer_diagnostics_snapshot(), true)
	if audio_media != null:
		result.merge(audio_media.get_developer_diagnostics_snapshot(), true)
	return result


func _performance_profile_name() -> String:
	if settings == null:
		return NotLightL10n.text("performance.unavailable")
	match settings.performance_profile:
		AppSettingsStore.PerformanceProfile.ECO:
			return NotLightL10n.text("settings.performance.profile_eco")
		AppSettingsStore.PerformanceProfile.BALANCED:
			return NotLightL10n.text("settings.performance.profile_balanced")
		AppSettingsStore.PerformanceProfile.PERFORMANCE:
			return NotLightL10n.text("settings.performance.profile_fast")
		AppSettingsStore.PerformanceProfile.CUSTOM:
			return NotLightL10n.text("settings.performance.profile_custom")
		_:
			return NotLightL10n.text("settings.performance.profile_auto")


func _open_text_color_popover(anchor_rect: Rect2, current_color: Color) -> void:
	if _color_popover == null:
		return
	_color_popover_mode = COLOR_POPOVER_TEXT
	_color_popover.show_for(anchor_rect, size, current_color, false, NotLightL10n.text("runtime.ui.board_screen.80c359a2a3"), TextContextToolbar.text_palette())


func _open_background_color_popover(anchor_rect: Rect2, current_color: Color) -> void:
	if _color_popover == null:
		return
	_color_popover_mode = COLOR_POPOVER_BACKGROUND
	_color_popover.show_for(anchor_rect, size, current_color, true, NotLightL10n.text("runtime.ui.board_screen.2b657afe6b"), TextContextToolbar.background_palette())


func _open_connector_color_popover(anchor_rect: Rect2, current_color: Color) -> void:
	if _color_popover == null:
		return
	_color_popover_mode = COLOR_POPOVER_CONNECTOR
	_color_popover.show_for(anchor_rect, size, current_color, false, NotLightL10n.text("runtime.ui.board_screen.8a534f90e4"), ConnectorContextToolbar.palette())



func _open_drawing_color_popover(anchor_rect: Rect2, current_color: Color) -> void:
	if _color_popover == null:
		return
	_color_popover_mode = COLOR_POPOVER_DRAWING
	_color_popover.show_for(anchor_rect, size, current_color, false, NotLightL10n.text("drawing.color_picker"), DrawingToolPalette.quick_color_presets())


func _open_stroke_color_popover(anchor_rect: Rect2, current_color: Color) -> void:
	if _color_popover == null:
		return
	_color_popover_mode = COLOR_POPOVER_STROKE
	_color_popover.show_for(anchor_rect, size, current_color, false, NotLightL10n.text("stroke.color_picker"), DrawingToolPalette.quick_color_presets())


func _open_formula_editor_color_popover(anchor_rect: Rect2, current_color: Color) -> void:
	if _color_popover == null or _formula_editor == null or not _formula_editor.visible:
		return
	_color_popover_mode = COLOR_POPOVER_FORMULA_EDITOR
	_color_popover.show_for(anchor_rect, size, current_color, false, NotLightL10n.text("formula.editor.color"), FormulaContextToolbar.palette())


func _open_formula_object_color_popover(anchor_rect: Rect2, current_color: Color) -> void:
	if _color_popover == null or _selected_formula_id() <= 0:
		return
	_color_popover_mode = COLOR_POPOVER_FORMULA_OBJECT
	_color_popover.show_for(anchor_rect, size, current_color, false, NotLightL10n.text("formula.editor.color"), FormulaContextToolbar.palette())

func _on_color_popover_committed(color: Color) -> void:
	match _color_popover_mode:
		COLOR_POPOVER_TEXT:
			if _text_toolbar != null:
				_text_toolbar.apply_text_color_from_popover(color)
		COLOR_POPOVER_BACKGROUND:
			if _text_toolbar != null:
				_text_toolbar.apply_background_color_from_popover(color)
		COLOR_POPOVER_CONNECTOR:
			_change_selected_connector_color(color)
			if _connector_toolbar != null:
				_connector_toolbar.apply_color_from_popover(color)
		COLOR_POPOVER_DRAWING:
			if _drawing_palette != null:
				_drawing_palette.apply_external_color(color)
		COLOR_POPOVER_STROKE:
			_change_selected_stroke_color(color)
			if _stroke_toolbar != null:
				_stroke_toolbar.apply_color(color)
		COLOR_POPOVER_FORMULA_EDITOR:
			if _formula_editor != null and _formula_editor.visible:
				_formula_editor.apply_color_from_popover(color)
		COLOR_POPOVER_FORMULA_OBJECT:
			_change_selected_formula_color(color)
			if _formula_toolbar != null:
				_formula_toolbar.apply_color_from_popover(color)
	_color_popover_mode = COLOR_POPOVER_NONE


func _on_color_popover_canceled() -> void:
	_color_popover_mode = COLOR_POPOVER_NONE


func _close_color_popover() -> void:
	if _color_popover != null and _color_popover.visible:
		_color_popover.hide_without_commit()
	_color_popover_mode = COLOR_POPOVER_NONE



func _selection_has_mixed_entity_types() -> bool:
	if session == null or session.runtime.selection.size() <= 1:
		return false
	var selected_ids: PackedInt64Array = session.runtime.selection.get_selected_ids()
	var expected_type: StringName = StringName()
	for entity_id: int in selected_ids:
		if not session.runtime.model.contains(entity_id):
			continue
		var entity_type: StringName = session.runtime.model.get_entity_type(entity_id)
		if expected_type == StringName():
			expected_type = entity_type
		elif entity_type != expected_type:
			return true
	return false


func _selected_formula_id() -> int:
	if session == null or session.runtime.selection.size() != 1:
		return 0
	var entity_id: int = session.runtime.selection.primary_id
	return entity_id if entity_id > 0 and session.runtime.model.formulas.contains(entity_id) else 0


func _selected_stroke_id() -> int:
	if session == null or session.runtime.selection.size() != 1:
		return 0
	var entity_id: int = session.runtime.selection.primary_id
	return entity_id if entity_id > 0 and session.runtime.model.strokes.contains(entity_id) else 0

func _selected_image_id() -> int:
	if session == null or session.runtime.selection.size() != 1:
		return 0
	var entity_id: int = session.runtime.selection.primary_id
	if entity_id <= 0 or not session.runtime.model.images.contains(entity_id):
		return 0
	return entity_id


func _selected_pdf_id() -> int:
	if session == null or session.runtime.selection.size() != 1:
		return 0
	var entity_id: int = session.runtime.selection.primary_id
	if entity_id <= 0 or not session.runtime.model.pdfs.contains(entity_id):
		return 0
	return entity_id


func _selected_video_id() -> int:
	if session == null or session.runtime.selection.size() != 1:
		return 0
	var entity_id: int = session.runtime.selection.primary_id
	if entity_id <= 0 or not session.runtime.model.videos.contains(entity_id):
		return 0
	return entity_id


func _selected_audio_id() -> int:
	if session == null or session.runtime.selection.size() != 1:
		return 0
	var entity_id: int = session.runtime.selection.primary_id
	if entity_id <= 0 or not session.runtime.model.audios.contains(entity_id):
		return 0
	return entity_id


func _open_selected_image_rename_dialog() -> void:
	var image_id: int = _selected_image_id()
	if image_id <= 0:
		return
	_open_instance_rename_dialog(image_id, BoardEntityTypes.IMAGE)


func _open_selected_pdf_rename_dialog() -> void:
	var pdf_id: int = _selected_pdf_id()
	if pdf_id <= 0:
		return
	_open_instance_rename_dialog(pdf_id, BoardEntityTypes.PDF)


func _open_selected_video_rename_dialog() -> void:
	var video_id: int = _selected_video_id()
	if video_id <= 0:
		return
	_open_instance_rename_dialog(video_id, BoardEntityTypes.VIDEO)


func _open_selected_audio_rename_dialog() -> void:
	var audio_id: int = _selected_audio_id()
	if audio_id <= 0:
		return
	_open_instance_rename_dialog(audio_id, BoardEntityTypes.AUDIO)


func _open_instance_rename_dialog(entity_id: int, type_id: StringName) -> void:
	if asset_library == null or _asset_rename_dialog == null or session == null:
		return
	var asset_id: String = ""
	var instance_title: String = ""
	var fallback_name: String = NotLightL10n.text("board.asset.image")
	var dialog_title: String = NotLightL10n.text("board.asset.rename_image")
	if type_id == BoardEntityTypes.PDF:
		asset_id = session.runtime.model.pdfs.get_asset_id(entity_id)
		instance_title = session.runtime.model.pdfs.get_instance_title(entity_id)
		fallback_name = NotLightL10n.text("library.kind.pdf")
		dialog_title = NotLightL10n.text("board.asset.rename_pdf")
	elif type_id == BoardEntityTypes.VIDEO:
		asset_id = session.runtime.model.videos.get_asset_id(entity_id)
		instance_title = session.runtime.model.videos.get_instance_title(entity_id)
		fallback_name = NotLightL10n.text("board.asset.video")
		dialog_title = NotLightL10n.text("board.asset.rename_video")
	elif type_id == BoardEntityTypes.AUDIO:
		asset_id = session.runtime.model.audios.get_asset_id(entity_id)
		instance_title = session.runtime.model.audios.get_instance_title(entity_id)
		fallback_name = NotLightL10n.text("board.asset.audio")
		dialog_title = NotLightL10n.text("board.asset.rename_audio")
	elif type_id == BoardEntityTypes.IMAGE:
		asset_id = session.runtime.model.images.get_asset_id(entity_id)
		instance_title = session.runtime.model.images.get_instance_title(entity_id)
	else:
		return
	var asset: Dictionary = asset_library.get_asset(asset_id)
	var global_name: String = str(asset.get("display_name", fallback_name))
	_pending_rename_entity_id = entity_id
	_asset_rename_dialog.open_dialog(
		dialog_title,
		NotLightL10n.text("board.asset.rename_instance_help", {"name": global_name}),
		instance_title,
		NotLightL10n.text("common.save"),
		true
	)


func _rename_selected_asset(new_name: String) -> void:
	if session == null or _pending_rename_entity_id <= 0:
		return
	var entity_id: int = _pending_rename_entity_id
	_pending_rename_entity_id = 0
	if not session.runtime.model.contains(entity_id):
		return
	var type_id: StringName = session.runtime.model.get_entity_type(entity_id)
	var before: String = ""
	if type_id == BoardEntityTypes.IMAGE:
		before = session.runtime.model.images.get_instance_title(entity_id)
	elif type_id == BoardEntityTypes.PDF:
		before = session.runtime.model.pdfs.get_instance_title(entity_id)
	elif type_id == BoardEntityTypes.VIDEO:
		before = session.runtime.model.videos.get_instance_title(entity_id)
	elif type_id == BoardEntityTypes.AUDIO:
		before = session.runtime.model.audios.get_instance_title(entity_id)
	else:
		return
	var after: String = new_name.strip_edges().left(160)
	if after == before:
		return
	var command: UpdateAssetInstanceTitleCommand = UpdateAssetInstanceTitleCommand.new(entity_id, before, after)
	if not session.execute_command(command):
		_show_error(NotLightL10n.text("board.asset.rename_failed"))
		return
	_refresh_context_toolbars()
	if _video_player_pool != null:
		_video_player_pool.refresh_player_names()
	if _audio_player_pool != null:
		_audio_player_pool.refresh_player_names()


func _show_previous_pdf_page() -> void:
	var pdf_id: int = _selected_pdf_id()
	if pdf_id > 0:
		_show_pdf_page(session.runtime.model.pdfs.get_page_index(pdf_id) - 1)


func _show_next_pdf_page() -> void:
	var pdf_id: int = _selected_pdf_id()
	if pdf_id > 0:
		_show_pdf_page(session.runtime.model.pdfs.get_page_index(pdf_id) + 1)


func _show_pdf_page(page_index: int) -> void:
	var pdf_id: int = _selected_pdf_id()
	if pdf_id <= 0:
		return
	if not _board_view.set_pdf_page(pdf_id, page_index):
		return
	_refresh_context_toolbars()


func _optimize_selected_video() -> void:
	var video_id: int = _selected_video_id()
	if video_id <= 0 or video_media == null:
		return
	var selected_asset_id: String = session.runtime.model.videos.get_asset_id(video_id)
	if not video_media.enqueue_optimization(selected_asset_id, "auto"):
		_show_error(NotLightL10n.text("runtime.ui.board_screen.3132b67ab2"))


func _open_image_import_dialog() -> void:
	if _image_import_dialog != null:
		_image_import_target_world = _board_view.get_view_center_world_position()
		_image_import_dialog.popup_centered_ratio(0.72)


func _on_image_files_selected(paths: PackedStringArray) -> void:
	_queue_image_files(paths, _image_import_target_world)


func _open_pdf_import_dialog() -> void:
	if _pdf_import_dialog != null:
		_pdf_import_target_world = _board_view.get_view_center_world_position()
		_pdf_import_dialog.popup_centered_ratio(0.72)


func _on_pdf_files_selected(paths: PackedStringArray) -> void:
	_queue_pdf_files(paths, _pdf_import_target_world)


func _open_video_import_dialog() -> void:
	if _video_import_dialog != null:
		_video_import_target_world = _board_view.get_view_center_world_position()
		_video_import_dialog.popup_centered_ratio(0.72)


func _on_video_files_selected(paths: PackedStringArray) -> void:
	_queue_video_files(paths, _video_import_target_world)


func _open_audio_import_dialog() -> void:
	if _audio_import_dialog != null:
		_audio_import_target_world = _board_view.get_view_center_world_position()
		_audio_import_dialog.popup_centered_ratio(0.72)


func _on_audio_files_selected(paths: PackedStringArray) -> void:
	_queue_audio_files(paths, _audio_import_target_world)


func _queue_image_files(paths: PackedStringArray, world_position: Vector2) -> void:
	if asset_library == null:
		return
	var image_paths: PackedStringArray = PackedStringArray()
	for path: String in paths:
		if AssetImportCapabilities.kind_for_path(path) == AssetKinds.IMAGE:
			image_paths.append(path)
	if image_paths.is_empty():
		_show_error(NotLightL10n.text("board.error.image_unrecognized"))
		return
	var job_ids: PackedStringArray = asset_library.import_files(image_paths)
	for index: int in range(job_ids.size()):
		_pending_image_jobs[job_ids[index]] = world_position + Vector2(24.0, 24.0) * float(index)


func _paste_from_system_clipboard() -> void:
	if _board_view == null:
		return
	_paste_from_system_clipboard_at(_board_view.get_pointer_world_position())


func _paste_from_system_clipboard_at(world_position: Vector2) -> void:
	# Internal board copies take priority. Some desktop clipboard providers can
	# retain both text and image flavors, so checking the marker first prevents
	# a stale image flavor from hijacking an object paste.
	ClipboardService.capture_current()
	var clipboard_text: String = ClipboardService.read_text()
	if clipboard_text == NativeBoardView.INTERNAL_CLIPBOARD_MARKER:
		_board_view.paste_clipboard_at(world_position)
		return
	if ClipboardService.has_image():
		var image: Image = ClipboardService.read_image()
		if _paste_image_payload_at(image, world_position):
			return
	_paste_text_payload_at(clipboard_text, world_position)


func _paste_text_payload_at(text: String, world_position: Vector2) -> bool:
	if text.is_empty() or _board_view == null or session == null:
		return false
	if NotLightVisualObjects.looks_like_object_batch(text):
		var objects: Array[Dictionary]=NotLightVisualObjects.clipboard_objects(text)
		if objects.is_empty():
			_show_error(NotLightL10n.text("clipboard.objects_invalid")); return true
		_board_view.commit_active_editor()
		var batch: NotLightPasteJsonObjectsCommand=NotLightPasteJsonObjectsCommand.new(objects,world_position,session.runtime)
		if not session.execute_command(batch):
			_show_error(NotLightL10n.text("transform.failed")); return true
		_close_other_workspace(null); _set_active_tool(BoardToolController.TOOL_SELECT)
		session.runtime.selection.set_many(batch.created_ids); _board_view.grab_focus(); _mark_board_search_snapshot_dirty()
		return true
	var visual_object: Dictionary = NotLightVisualObjects.clipboard_object(text)
	if not visual_object.is_empty():
		_create_visual_object(str(visual_object["module_id"]), visual_object["state"], world_position)
		return true
	var rich_source: String = NotLightRichClipboard.detect(text)
	if not rich_source.is_empty() and _create_rich_at(rich_source, world_position):
		return true
	var interpretation: FormulaTextInterpretation = FormulaTextInputInterpreter.interpret(text)
	if interpretation.recognized and _possible_formula_paste_dialog != null:
		_possible_formula_paste_world_position = world_position
		_possible_formula_paste_dialog.open_for_text(text)
		return true
	_board_view.paste_external_text(text, world_position)
	return true


func _paste_image_payload_at(image: Image, world_position: Vector2) -> bool:
	if image == null or image.is_empty() or asset_library == null:
		return false
	var job_id: String = asset_library.import_image(image)
	if job_id.is_empty():
		return false
	_pending_image_jobs[job_id] = world_position
	return true


func _on_clipboard_history_entry_committed(entry: ClipboardHistoryEntry, world_position: Vector2) -> void:
	if entry == null or not entry.is_valid():
		return
	if entry.kind == ClipboardHistoryEntry.Kind.IMAGE:
		_paste_image_payload_at(entry.image, world_position)
	else:
		_paste_text_payload_at(entry.text, world_position)


func _on_possible_formula_paste_as_text(text: String) -> void:
	if _board_view != null and not text.is_empty():
		_board_view.paste_external_text(text, _possible_formula_paste_world_position)


func _on_possible_formula_paste_as_formula(text: String) -> void:
	var record: Dictionary = _formula_record_from_plain_text(text)
	if record.is_empty():
		return
	_create_formula_record_at(record, _possible_formula_paste_world_position)


func _on_possible_formula_edit_requested(text: String) -> void:
	if _formula_editor == null:
		return
	var record: Dictionary = _formula_record_from_plain_text(text)
	if record.is_empty():
		return
	_formula_edit_entity_id = 0
	_formula_new_world_position = _possible_formula_paste_world_position
	_formula_editor.open_editor(record, true)


func _formula_record_from_plain_text(text: String) -> Dictionary:
	var interpretation: FormulaTextInterpretation = FormulaTextInputInterpreter.interpret(text)
	if not interpretation.recognized or interpretation.latex.is_empty():
		return {}
	return FormulaRenderService.normalize_record({
		"source_latex": interpretation.latex,
		"math": interpretation.math,
		"display_mode": FormulaStore.DEFAULT_DISPLAY_MODE,
		"font_scale": FormulaStore.DEFAULT_FONT_SCALE,
		"foreground": FormulaStore.DEFAULT_FOREGROUND,
	})


func _copy_selection_semantic() -> bool:
	if session == null or _board_view == null or session.runtime.selection.size() <= 0:
		return false
	_board_view.commit_active_editor()
	var selected: PackedInt64Array = session.runtime.selection.get_selected_ids()
	if selected.size() != 1:
		return _board_view.copy_selection()
	var entity_id: int = int(selected[0])
	var type_id: StringName = session.runtime.model.get_entity_type(entity_id)
	match type_id:
		BoardEntityTypes.TEXT:
			ClipboardService.copy_text(session.runtime.model.text_blocks.get_text(entity_id))
			return true
		BoardEntityTypes.FORMULA:
			ClipboardService.copy_text(session.runtime.model.formulas.get_source(entity_id))
			return true
		BoardEntityTypes.IMAGE, BoardEntityTypes.VIDEO, BoardEntityTypes.AUDIO, BoardEntityTypes.PDF:
			var asset_id: String = _asset_id_for_board_entity(entity_id)
			if asset_id.is_empty() or asset_library == null:
				return _board_view.copy_selection()
			var path: String = asset_library.resolve_asset_path(asset_id)
			# Godot 4.4 can read image clipboard contents but its DisplayServer has no
			# cross-platform image setter. Copy the owned local resource path as the
			# most useful OS-level representation; exact object copying stays available
			# as the adjacent Pie action.
			ClipboardService.copy_text(path if not path.is_empty() else asset_id)
			return true
		BoardEntityTypes.NOTE_PORTAL:
			ClipboardService.copy_text(session.runtime.model.note_portals.get_note_id(entity_id))
			return true
	return _board_view.copy_selection()


func _asset_id_for_board_entity(entity_id: int) -> String:
	if session == null or entity_id <= 0:
		return ""
	var model: BoardModel = session.runtime.model
	var type_id: StringName = model.get_entity_type(entity_id)
	match type_id:
		BoardEntityTypes.IMAGE:
			return model.images.get_asset_id(entity_id)
		BoardEntityTypes.VIDEO:
			return model.videos.get_asset_id(entity_id)
		BoardEntityTypes.AUDIO:
			return model.audios.get_asset_id(entity_id)
		BoardEntityTypes.PDF:
			return model.pdfs.get_asset_id(entity_id)
	return ""


func _place_library_asset(asset_id: String) -> void:
	if _board_view == null:
		return
	_place_library_asset_at(asset_id, _board_view.get_view_center_world_position(), true)


func _place_library_asset_at(asset_id: String, world_position: Vector2, close_library_drawer: bool) -> bool:
	if asset_library == null:
		return false
	var asset: Dictionary = asset_library.get_asset(asset_id)
	if asset.is_empty():
		_show_error(NotLightL10n.text("runtime.ui.board_screen.3b9f1609f0"))
		return false
	var kind: int = int(asset.get("kind", AssetKinds.OTHER))
	if kind == AssetKinds.PDF:
		_queue_pdf_placement(asset_id, world_position)
	elif kind == AssetKinds.IMAGE:
		if image_cache == null:
			_show_error(NotLightL10n.text("runtime.ui.board_screen.c44befd4d3"))
			return false
		_queue_asset_placement(asset_id, world_position)
	elif kind == AssetKinds.VIDEO:
		_queue_video_placement(asset_id, world_position)
	elif kind == AssetKinds.AUDIO:
		_queue_audio_placement(asset_id, world_position)
	elif kind == AssetKinds.NOTE:
		_place_note_portal(asset_id, world_position)
	else:
		_show_error(NotLightL10n.text("runtime.ui.board_screen.d4cbf110cc"))
		return false
	if close_library_drawer:
		_set_library_drawer_open(false)
	return true


func _place_library_note_workspace(asset_id: String) -> void:
	if asset_library == null or note_repository == null:
		_show_error(NotLightL10n.text("notes.error.unavailable"))
		return
	var asset: Dictionary = asset_library.get_asset(asset_id)
	if int(asset.get("kind", AssetKinds.OTHER)) != AssetKinds.NOTE or not note_repository.contains(asset_id):
		_show_error(NotLightL10n.text("notes.error.missing"))
		return
	var entity_id: int = _place_note_portal(asset_id, _board_view.get_view_center_world_position(), NotePortalStore.VIEW_WORKSPACE)
	if entity_id > 0 and _note_surface_pool != null:
		_note_surface_pool.activate(entity_id)
	_set_library_drawer_open(false)


func _on_files_dropped(paths: PackedStringArray) -> void:
	# Window.files_dropped is global to the application window. BoardScreen can
	# stay alive while the Hub is visible, so never consume Hub/Library drops from
	# an invisible board screen.
	if not is_visible_in_tree() or _board_view == null or paths.is_empty():
		return
	if is_instance_valid(_space_editor):
		_space_editor.import_media_files(paths)
		return
	var image_paths: PackedStringArray = PackedStringArray()
	var pdf_paths: PackedStringArray = PackedStringArray()
	var video_paths: PackedStringArray = PackedStringArray()
	var audio_paths: PackedStringArray = PackedStringArray()
	var note_paths: PackedStringArray = PackedStringArray()
	for path: String in paths:
		var kind: int = AssetImportCapabilities.kind_for_path(path)
		if kind == AssetKinds.IMAGE:
			image_paths.append(path)
		elif kind == AssetKinds.PDF:
			pdf_paths.append(path)
		elif kind == AssetKinds.VIDEO:
			video_paths.append(path)
		elif kind == AssetKinds.AUDIO:
			audio_paths.append(path)
		elif kind == AssetKinds.NOTE:
			note_paths.append(path)
	var world_position: Vector2 = _board_view.get_pointer_world_position()
	if not image_paths.is_empty():
		_queue_image_files(image_paths, world_position)
	if not pdf_paths.is_empty():
		_queue_pdf_files(pdf_paths, world_position + Vector2(28.0, 28.0))
	if not video_paths.is_empty():
		_queue_video_files(video_paths, world_position + Vector2(28.0, 28.0))
	if not audio_paths.is_empty():
		_queue_audio_files(audio_paths, world_position + Vector2(56.0, 56.0))
	if not note_paths.is_empty():
		_queue_note_files(note_paths, world_position + Vector2(84.0, 84.0))
	if image_paths.is_empty() and pdf_paths.is_empty() and video_paths.is_empty() and audio_paths.is_empty() and note_paths.is_empty():
		_show_error(NotLightL10n.text("board.drop.unsupported"))


func _queue_pdf_files(paths: PackedStringArray, world_position: Vector2) -> void:
	if asset_library == null:
		return
	var pdf_paths: PackedStringArray = PackedStringArray()
	for path: String in paths:
		if AssetImportCapabilities.kind_for_path(path) == AssetKinds.PDF:
			pdf_paths.append(path)
	if pdf_paths.is_empty():
		_show_error(NotLightL10n.text("pdf.error.unrecognized"))
		return
	var job_ids: PackedStringArray = asset_library.import_files(pdf_paths)
	for index: int in range(job_ids.size()):
		_pending_pdf_jobs[job_ids[index]] = world_position + Vector2(28.0, 28.0) * float(index)


func _queue_video_files(paths: PackedStringArray, world_position: Vector2) -> void:
	if asset_library == null:
		return
	var video_paths: PackedStringArray = PackedStringArray()
	for path: String in paths:
		if AssetImportCapabilities.kind_for_path(path) == AssetKinds.VIDEO:
			video_paths.append(path)
	if video_paths.is_empty():
		return
	var job_ids: PackedStringArray = asset_library.import_files(video_paths)
	for index: int in range(job_ids.size()):
		_pending_video_jobs[job_ids[index]] = world_position + Vector2(28.0, 28.0) * float(index)


func _queue_audio_files(paths: PackedStringArray, world_position: Vector2) -> void:
	if asset_library == null:
		return
	var audio_paths: PackedStringArray = PackedStringArray()
	for path: String in paths:
		if AssetImportCapabilities.kind_for_path(path) == AssetKinds.AUDIO:
			audio_paths.append(path)
	if audio_paths.is_empty():
		_show_error(NotLightL10n.text("board.error.audio_unrecognized"))
		return
	var job_ids: PackedStringArray = asset_library.import_files(audio_paths)
	for index: int in range(job_ids.size()):
		_pending_audio_jobs[job_ids[index]] = world_position + Vector2(24.0, 24.0) * float(index)


func _queue_note_files(paths: PackedStringArray, world_position: Vector2) -> void:
	if asset_library == null:
		return
	var note_paths: PackedStringArray = PackedStringArray()
	for path: String in paths:
		if AssetImportCapabilities.kind_for_path(path) == AssetKinds.NOTE:
			note_paths.append(path)
	if note_paths.is_empty():
		return
	var job_ids: PackedStringArray = asset_library.import_files(note_paths)
	for index: int in range(job_ids.size()):
		_pending_note_jobs[job_ids[index]] = world_position + Vector2(24.0, 24.0) * float(index)


func _place_note_portal(
	note_id: String,
	world_position: Vector2,
	view_mode: int = NotePortalStore.VIEW_PREVIEW
) -> int:
	if note_repository == null or not note_repository.contains(note_id):
		_show_error(NotLightL10n.text("notes.error.missing"))
		return 0
	var created_id: int = _board_view.create_note_portal(note_id, world_position, view_mode)
	if created_id <= 0:
		_show_error(NotLightL10n.text("board.error.note_create"))
		return 0
	_set_library_drawer_open(false)
	return created_id


func _queue_pdf_placement(asset_id: String, world_position: Vector2) -> void:
	if pdf_media == null:
		_show_error(NotLightL10n.text("pdf.error.service"))
		return
	var info: Dictionary = pdf_media.ensure_document(asset_id)
	if not bool(info.get("ok", false)):
		_show_error(str(info.get("error", NotLightL10n.text("pdf.error.metadata"))))
		return
	if bool(info.get("encrypted", false)):
		_show_error(NotLightL10n.text("pdf.error.encrypted_unsupported"))
		return
	var page_count: int = maxi(0, int(info.get("page_count", 0)))
	if page_count <= 0:
		var pending_value: Variant = _pending_pdf_placements.get(asset_id, [])
		var pending: Array[Vector2] = []
		if pending_value is Array:
			for raw_position: Variant in pending_value as Array:
				if raw_position is Vector2:
					pending.append(raw_position as Vector2)
		pending.append(world_position)
		_pending_pdf_placements[asset_id] = pending
		return
	_create_pdf_object(asset_id, world_position, info)


func _create_pdf_object(asset_id: String, world_position: Vector2, info: Dictionary) -> void:
	var page_size_value: Variant = info.get("page_size", PdfStore.DEFAULT_PAGE_SIZE)
	var page_size: Vector2i = page_size_value as Vector2i if page_size_value is Vector2i else PdfStore.DEFAULT_PAGE_SIZE
	var created_id: int = _board_view.create_pdf_from_asset(asset_id, maxi(1, int(info.get("page_count", 1))), page_size, world_position)
	if created_id <= 0:
		_show_error(NotLightL10n.text("pdf.error.create"))
		return
	_set_library_drawer_open(false)


func _on_pdf_document_ready(asset_id: String, info: Dictionary) -> void:
	var encrypted: bool = bool(info.get("encrypted", false))
	if session != null:
		var page_size_value: Variant = info.get("page_size", PdfStore.DEFAULT_PAGE_SIZE)
		var page_size: Vector2i = page_size_value as Vector2i if page_size_value is Vector2i else PdfStore.DEFAULT_PAGE_SIZE
		var page_count: int = maxi(1, int(info.get("page_count", 1)))
		for entity_id: int in session.runtime.model.pdfs.entity_ids:
			if session.runtime.model.pdfs.get_asset_id(entity_id) == asset_id:
				session.runtime.model.pdfs.update_document_info(entity_id, page_count, page_size)
	if _pending_pdf_placements.has(asset_id):
		var pending_value: Variant = _pending_pdf_placements.get(asset_id)
		_pending_pdf_placements.erase(asset_id)
		if encrypted:
			_show_error(NotLightL10n.text("pdf.error.encrypted_unsupported"))
		elif pending_value is Array:
			for raw_position: Variant in pending_value as Array:
				if raw_position is Vector2:
					_create_pdf_object(asset_id, raw_position as Vector2, info)
	_refresh_context_toolbars()


func _on_pdf_preparation_failed(asset_id: String, message: String) -> void:
	if _pending_pdf_placements.has(asset_id):
		_pending_pdf_placements.erase(asset_id)
		_show_error(message)


func _queue_video_placement(asset_id: String, world_position: Vector2) -> void:
	if video_media == null:
		_show_error(NotLightL10n.text("runtime.ui.board_screen.f6033a3bea"))
		return
	var metadata: Dictionary = video_media.ensure_asset(asset_id)
	if not bool(metadata.get("ok", false)):
		_show_error(str(metadata.get("error", NotLightL10n.text("runtime.ui.board_screen.3c855ca773"))))
		return
	var pixel_size: Vector2i = Vector2i(
		maxi(1, int(metadata.get("width", VideoStore.DEFAULT_PIXEL_SIZE.x))),
		maxi(1, int(metadata.get("height", VideoStore.DEFAULT_PIXEL_SIZE.y)))
	)
	var duration_seconds: float = maxf(0.0, float(metadata.get("duration", 0.0)))
	var created_id: int = _board_view.create_video_from_asset(
		asset_id,
		pixel_size,
		duration_seconds,
		world_position
	)
	if created_id <= 0:
		_show_error(NotLightL10n.text("runtime.ui.board_screen.a8f9c7b065"))
		return
	_set_library_drawer_open(false)


func _queue_audio_placement(asset_id: String, world_position: Vector2, known_duration: float = -1.0) -> void:
	if audio_media == null:
		_show_error(NotLightL10n.text("board.error.audio_service"))
		return
	var metadata: Dictionary = audio_media.ensure_asset(asset_id)
	if metadata.is_empty() or not bool(metadata.get("ok", false)):
		_show_error(str(metadata.get("error", NotLightL10n.text("board.error.audio_metadata"))))
		return
	var duration_seconds: float = known_duration if known_duration >= 0.0 else maxf(0.0, float(metadata.get("duration", 0.0)))
	var created_id: int = _board_view.create_audio_from_asset(asset_id, duration_seconds, world_position)
	if created_id <= 0:
		_show_error(NotLightL10n.text("board.error.audio_create"))
		return
	_set_library_drawer_open(false)


func _open_board_video(asset_id: String, entity_id: int) -> void:
	if _video_player_pool == null or video_media == null:
		_show_error(NotLightL10n.text("runtime.ui.board_screen.2c9cb2b275"))
		return
	_video_player_pool.activate(entity_id, asset_id)


func _open_board_audio(asset_id: String, entity_id: int) -> void:
	if _audio_player_pool == null or audio_media == null:
		_show_error(NotLightL10n.text("board.error.audio_player"))
		return
	if not _audio_player_pool.activate(entity_id, asset_id):
		return


func _play_selected_audio() -> void:
	var audio_id: int = _selected_audio_id()
	if audio_id <= 0 or session == null:
		return
	_open_board_audio(session.runtime.model.audios.get_asset_id(audio_id), audio_id)


func _on_import_job_failed(job_id: String, _source_path: String, message: String) -> void:
	var was_pending: bool = false
	if _pending_image_jobs.has(job_id):
		_pending_image_jobs.erase(job_id)
		was_pending = true
	if _pending_pdf_jobs.has(job_id):
		_pending_pdf_jobs.erase(job_id)
		was_pending = true
	if _pending_video_jobs.has(job_id):
		_pending_video_jobs.erase(job_id)
		was_pending = true
	if _pending_audio_jobs.has(job_id):
		_pending_audio_jobs.erase(job_id)
		was_pending = true
	if _pending_note_jobs.has(job_id):
		_pending_note_jobs.erase(job_id)
		was_pending = true
	if was_pending:
		_show_error(message)


func _on_import_job_finished(job_id: String, asset_id: String, _duplicate: bool) -> void:
	if _pending_image_jobs.has(job_id):
		var image_position: Variant = _pending_image_jobs.get(job_id)
		_pending_image_jobs.erase(job_id)
		if image_position is Vector2:
			_queue_asset_placement(asset_id, image_position as Vector2)
		return
	if _pending_pdf_jobs.has(job_id):
		var pdf_position: Variant = _pending_pdf_jobs.get(job_id)
		_pending_pdf_jobs.erase(job_id)
		if pdf_position is Vector2:
			_queue_pdf_placement(asset_id, pdf_position as Vector2)
		return
	if _pending_video_jobs.has(job_id):
		var video_position: Variant = _pending_video_jobs.get(job_id)
		_pending_video_jobs.erase(job_id)
		if video_position is Vector2:
			_queue_video_placement(asset_id, video_position as Vector2)
		return
	if _pending_audio_jobs.has(job_id):
		var audio_position: Variant = _pending_audio_jobs.get(job_id)
		_pending_audio_jobs.erase(job_id)
		if audio_position is Vector2:
			_queue_audio_placement(asset_id, audio_position as Vector2)
		return
	if _pending_note_jobs.has(job_id):
		var note_position: Variant = _pending_note_jobs.get(job_id)
		_pending_note_jobs.erase(job_id)
		if note_position is Vector2:
			_place_note_portal(asset_id, note_position as Vector2)


func _toggle_voice_recording() -> void:
	if voice_recording == null:
		_set_voice_recording_ui(false)
		_show_error(NotLightL10n.text("board.error.voice_service"))
		return
	if voice_recording.is_recording():
		_stop_voice_recording()
		return
	if settings == null or settings.microphone_consent_state != AppSettingsStore.MICROPHONE_CONSENT_ALLOWED:
		_set_voice_recording_ui(false)
		_open_microphone_permission_dialog()
		return
	_start_voice_recording_after_consent()


func _open_microphone_permission_dialog() -> void:
	if _microphone_permission_dialog == null or voice_recording == null:
		return
	_microphone_permission_dialog.open_dialog(
		voice_recording.can_open_system_microphone_settings(),
		voice_recording.audio_input_enabled()
	)


func _on_microphone_permission_allowed() -> void:
	if settings != null:
		settings.set_microphone_consent_state(AppSettingsStore.MICROPHONE_CONSENT_ALLOWED)
	_start_voice_recording_after_consent()


func _on_microphone_permission_declined() -> void:
	if settings != null:
		settings.set_microphone_consent_state(AppSettingsStore.MICROPHONE_CONSENT_DECLINED)
	_set_voice_recording_ui(false)


func _open_system_microphone_settings() -> void:
	if voice_recording == null or not voice_recording.open_system_microphone_settings():
		_show_error(NotLightL10n.text("voice.permission.system_settings_failed"))


func _start_voice_recording_after_consent() -> void:
	if voice_recording == null:
		return
	if not voice_recording.audio_input_enabled():
		_set_voice_recording_ui(false)
		_show_error(NotLightL10n.text("voice.error.input_disabled"))
		_open_microphone_permission_dialog()
		return
	if not _voice_record_has_explicit_target:
		_voice_record_target_world = _board_view.get_view_center_world_position()
	_voice_record_has_explicit_target = false
	if not voice_recording.start_recording():
		_set_voice_recording_ui(false)


func _stop_voice_recording() -> void:
	if voice_recording == null or not voice_recording.is_recording():
		return
	var target: Vector2 = _voice_record_target_world
	var job_id: String = voice_recording.stop_recording()
	if job_id.is_empty():
		return
	_pending_voice_jobs[job_id] = target
	_set_voice_recording_ui(false)


func _cancel_voice_recording() -> void:
	if voice_recording != null and voice_recording.is_recording():
		voice_recording.cancel_recording()
	_set_voice_recording_ui(false)


func _on_voice_recording_started() -> void:
	_set_voice_recording_ui(true)
	_refresh_voice_recording_label()


func _on_voice_recording_cancelled() -> void:
	_set_voice_recording_ui(false)


func _on_voice_recording_failed(message: String) -> void:
	_set_voice_recording_ui(false)
	_show_error(message)
	# When capture produced only silence (or the input driver could not be set up),
	# put the recovery actions one click away instead of letting the user retry the
	# same failing recording loop with no route to the OS privacy settings.
	if voice_recording != null and voice_recording.needs_microphone_attention():
		call_deferred("_open_microphone_permission_dialog")


func _on_voice_import_finished(job_id: String, asset_id: String, duration_seconds: float, duplicate: bool) -> void:
	var target: Vector2 = _board_view.get_view_center_world_position()
	var stored: Variant = _pending_voice_jobs.get(job_id)
	if stored is Vector2:
		target = stored as Vector2
	_pending_voice_jobs.erase(job_id)
	# Voice captures should look like first-class library assets rather than
	# temporary WAV filenames. Never rename a deduplicated pre-existing asset.
	if not duplicate and asset_library != null:
		var voice_name: String = NotLightL10n.text("board.voice.note_name")
		if not voice_name.is_empty():
			asset_library.rename_asset(asset_id, voice_name)
	_queue_audio_placement(asset_id, target, duration_seconds)


func _on_voice_import_failed(job_id: String, message: String) -> void:
	_pending_voice_jobs.erase(job_id)
	_show_error(message)


func _set_voice_recording_ui(active: bool) -> void:
	if _voice_record_panel != null:
		_voice_record_panel.visible = active
	if _voice_record_button != null:
		_voice_record_button.button_pressed = active if _voice_record_button.toggle_mode else false
	if _voice_record_timer != null:
		if active:
			_voice_record_timer.start()
		else:
			_voice_record_timer.stop()


func _refresh_voice_recording_label() -> void:
	if _voice_record_label == null or voice_recording == null:
		return
	_voice_record_label.text = NotLightL10n.text("voice.recording_label", {"time": _format_duration(voice_recording.elapsed_seconds())})


func _format_duration(seconds: float) -> String:
	var total: int = maxi(0, int(floor(seconds)))
	var minutes: int = total / 60
	var secs: int = total % 60
	return NotLightL10n.text("ui.format.time_ms") % [minutes, secs]


func _on_audio_preparation_failed(_asset_id: String, _message: String) -> void:
	# Player/context UI surfaces format errors on demand. Waveform generation is a
	# best-effort enhancement and must not spam passive board interaction.
	_refresh_context_toolbars()


func _on_audio_playback_ready(_asset_id: String, _playback_path: String) -> void:
	_refresh_context_toolbars()


func _queue_asset_placement(asset_id: String, world_position: Vector2) -> void:
	if image_cache == null:
		return
	var intrinsic: Vector2i = image_cache.get_intrinsic_size(asset_id)
	if intrinsic.x > 0 and intrinsic.y > 0:
		_board_view.create_image_from_asset(asset_id, intrinsic, world_position)
		_set_library_drawer_open(false)
		return
	var positions: Array[Vector2] = []
	var existing: Variant = _pending_asset_placements.get(asset_id)
	if existing is Array:
		for raw_position: Variant in (existing as Array):
			if raw_position is Vector2:
				positions.append(raw_position as Vector2)
	positions.append(world_position)
	_pending_asset_placements[asset_id] = positions
	image_cache.request_metadata(asset_id)


func _on_image_texture_ready(asset_id: String) -> void:
	if not _pending_asset_placements.has(asset_id) or image_cache == null:
		return
	var intrinsic: Vector2i = image_cache.get_intrinsic_size(asset_id)
	if intrinsic.x <= 0 or intrinsic.y <= 0:
		return
	var raw_positions: Variant = _pending_asset_placements.get(asset_id)
	_pending_asset_placements.erase(asset_id)
	if raw_positions is Array:
		for raw_position: Variant in (raw_positions as Array):
			if raw_position is Vector2:
				_board_view.create_image_from_asset(asset_id, intrinsic, raw_position as Vector2)
	_set_library_drawer_open(false)


func _on_image_texture_failed(asset_id: String, message: String) -> void:
	if _pending_asset_placements.has(asset_id):
		_pending_asset_placements.erase(asset_id)
		_show_error(message)



func _on_drawing_brush_changed(style_id: int, color: Color, width: float, spray_spread: float, eraser_enabled: bool, eraser_radius: float) -> void:
	_board_view.set_drawing_brush(style_id, color, width, spray_spread, eraser_enabled, eraser_radius)


func _change_selected_stroke_width(width: float) -> void:
	var entity_id: int = _selected_stroke_id()
	if entity_id <= 0:
		return
	var command: UpdateStrokeStyleCommand = UpdateStrokeStyleCommand.new(
		session.runtime, entity_id,
		session.runtime.model.strokes.get_style_id(entity_id),
		session.runtime.model.strokes.get_color(entity_id), width,
		session.runtime.model.strokes.get_spray_spread(entity_id)
	)
	session.execute_command(command)


func _change_selected_stroke_spread(spread: float) -> void:
	var entity_id: int = _selected_stroke_id()
	if entity_id <= 0:
		return
	var current_bounds: Rect2 = session.runtime.model.get_entity_bounds(entity_id)
	var command: UpdateStrokeStyleCommand = UpdateStrokeStyleCommand.new(
		session.runtime, entity_id,
		session.runtime.model.strokes.get_style_id(entity_id),
		session.runtime.model.strokes.get_color(entity_id),
		session.runtime.model.strokes.get_effective_width(entity_id, current_bounds),
		spread
	)
	session.execute_command(command)


func _change_selected_stroke_color(color: Color) -> void:
	var entity_id: int = _selected_stroke_id()
	if entity_id <= 0:
		return
	var current_bounds: Rect2 = session.runtime.model.get_entity_bounds(entity_id)
	var command: UpdateStrokeStyleCommand = UpdateStrokeStyleCommand.new(
		session.runtime, entity_id,
		session.runtime.model.strokes.get_style_id(entity_id),
		color, session.runtime.model.strokes.get_effective_width(entity_id, current_bounds),
		session.runtime.model.strokes.get_spray_spread(entity_id)
	)
	session.execute_command(command)


func _layout_status_controls() -> void:
	if _status_panel == null or _monitor_panel == null or _developer_panel_container == null:
		return
	if _main_ui_hidden:
		_status_panel.hide()
		_monitor_panel.hide()
		_developer_panel_container.hide()
		return
	_status_panel.show()
	const MARGIN: float = 18.0
	const GAP: float = 10.0
	# Zoom owns the bottom-right corner. On very narrow windows its nonessential
	# Reset text is the first thing to collapse; performance metrics can only use
	# the remaining space to the LEFT and never displace the zoom control.
	if _zoom_reset_button != null:
		_zoom_reset_button.visible = size.x >= 430.0
	var zoom_size: Vector2 = _status_panel.get_combined_minimum_size()
	zoom_size.x = minf(maxf(144.0, zoom_size.x), maxf(144.0, size.x - MARGIN * 2.0))
	zoom_size.y = maxf(48.0, zoom_size.y)
	_status_panel.position = Vector2(maxf(MARGIN, size.x - MARGIN - zoom_size.x), maxf(MARGIN, size.y - MARGIN - zoom_size.y))
	_status_panel.size = zoom_size
	var available_width: float = maxf(0.0, _status_panel.position.x - GAP - MARGIN)
	if _monitor_strip != null:
		_monitor_strip.set_maximum_width(available_width)
	var monitor_size: Vector2 = _monitor_panel.get_combined_minimum_size()
	_monitor_panel.visible = _monitor_strip != null and _monitor_strip.visible and available_width >= 70.0
	if _monitor_panel.visible:
		monitor_size.x = minf(monitor_size.x, available_width)
		monitor_size.y = maxf(48.0, monitor_size.y)
		_monitor_panel.position = Vector2(maxf(MARGIN, _status_panel.position.x - GAP - monitor_size.x), _status_panel.position.y)
		_monitor_panel.size = monitor_size

	# Developer telemetry is opt-in and deliberately occupies a separate row.
	# It never changes the normal bottom controls and is hidden on windows that
	# cannot fit a useful diagnostics line without covering the workspace.
	var diagnostics_available_width: float = maxf(0.0, size.x - MARGIN * 2.0)
	var diagnostics_requested: bool = _developer_panel != null and _developer_panel.visible
	_developer_panel_container.visible = diagnostics_requested and diagnostics_available_width >= 440.0
	if _developer_panel_container.visible:
		var diagnostics_size: Vector2 = _developer_panel_container.get_combined_minimum_size()
		diagnostics_size.x = minf(maxf(420.0, diagnostics_size.x), diagnostics_available_width)
		var bottom_controls_top: float = _status_panel.position.y
		if _monitor_panel.visible:
			bottom_controls_top = minf(bottom_controls_top, _monitor_panel.position.y)
		diagnostics_size.y = maxf(74.0, diagnostics_size.y)
		_developer_panel_container.position = Vector2(
			maxf(MARGIN, size.x - MARGIN - diagnostics_size.x),
			maxf(MARGIN, bottom_controls_top - GAP - diagnostics_size.y)
		)
		_developer_panel_container.size = diagnostics_size


func _selected_connector_id() -> int:
	if session == null or session.runtime.selection.size() != 1:
		return 0
	var entity_id: int = session.runtime.selection.primary_id
	return entity_id if session.runtime.model.connectors.contains(entity_id) else 0


func _change_selected_connector_color(color: Color) -> void:
	var connector_id: int = _selected_connector_id()
	if session == null or connector_id <= 0:
		return
	var before: Dictionary = session.runtime.model.connectors.get_record(connector_id)
	var after: Dictionary = before.duplicate(true)
	after["color"] = color.to_html(true)
	if after == before:
		return
	var command: UpdateConnectorCommand = UpdateConnectorCommand.new(connector_id, before, after, NotLightL10n.text("runtime.ui.board_screen.8a534f90e4"))
	session.runtime.commands.execute(command, session.runtime)


func _change_selected_connector_direction(direction: int) -> void:
	var connector_id: int = _selected_connector_id()
	if session == null or connector_id <= 0:
		return
	var safe_direction: int = clampi(direction, ConnectorStore.DIRECTION_NONE, ConnectorStore.DIRECTION_BOTH)
	var before: Dictionary = session.runtime.model.connectors.get_record(connector_id)
	if int(before.get("direction", ConnectorStore.DEFAULT_DIRECTION)) == safe_direction:
		return
	var after: Dictionary = before.duplicate(true)
	after["direction"] = safe_direction
	var command: UpdateConnectorCommand = UpdateConnectorCommand.new(connector_id, before, after, NotLightL10n.text("runtime.ui.board_screen.aa891d7fe0"))
	if session.execute_command(command):
		# Direction is a small, direct manipulation; make the semantic renderer
		# catch up in the same frame instead of waiting for the retained refresh
		# budget. This also keeps the toolbar radio state and arrowheads atomic.
		_board_view.refresh_connector_visuals_now()
		_refresh_context_toolbars()


func _selected_text_ids() -> PackedInt64Array:
	var result: PackedInt64Array = PackedInt64Array()
	if session == null:
		return result
	for entity_id: int in session.runtime.selection.get_selected_ids():
		if (
			session.runtime.model.get_entity_type(entity_id) == BoardEntityTypes.TEXT
			and session.runtime.model.text_blocks.contains(entity_id)
		):
			result.append(entity_id)
	return result


func _set_selected_font_family(font_family: String) -> void:
	if _editing_text_entity_id > 0:
		_board_view.apply_editor_font_family(font_family)
		return
	var ids: PackedInt64Array = _selected_text_ids()
	if session == null or ids.is_empty():
		return
	var before: Array[Dictionary] = []
	var after: Array[Dictionary] = []
	var changed_ids: PackedInt64Array = PackedInt64Array()
	for entity_id: int in ids:
		var previous: Dictionary = session.runtime.model.text_blocks.get_record(entity_id)
		if str(previous.get("font_family", TextBlockStore.DEFAULT_FONT_FAMILY)) == font_family:
			continue
		var next: Dictionary = previous.duplicate(true)
		next["font_family"] = font_family
		changed_ids.append(entity_id)
		before.append(previous)
		after.append(next)
	_execute_text_property_command(changed_ids, before, after, NotLightL10n.text("asset.kind.font"), true)


func _set_selected_font_size(font_size: float) -> void:
	var safe_size: float = clampf(font_size, TextBlockStore.MIN_FONT_SIZE, TextBlockStore.MAX_FONT_SIZE)
	if _editing_text_entity_id > 0:
		_board_view.apply_editor_font_size(safe_size)
		return
	var ids: PackedInt64Array = _selected_text_ids()
	if session == null or ids.is_empty():
		return
	var changed_ids: PackedInt64Array = PackedInt64Array()
	var before: Array[Dictionary] = []
	var after: Array[Dictionary] = []
	for entity_id: int in ids:
		var previous: Dictionary = session.runtime.model.text_blocks.get_record(entity_id)
		if is_equal_approx(float(previous.get("font_size", TextBlockStore.DEFAULT_FONT_SIZE)), safe_size):
			continue
		var next: Dictionary = previous.duplicate(true)
		next["font_size"] = safe_size
		changed_ids.append(entity_id)
		before.append(previous)
		after.append(next)
	_execute_text_property_command(changed_ids, before, after, NotLightL10n.text("runtime.ui.board_screen.b1e23e1ff0"), true)


func _change_selected_font_style(style_flag: int, enabled: bool) -> void:
	if _editing_text_entity_id > 0:
		_board_view.apply_editor_style_flag(style_flag, enabled)
		return
	var ids: PackedInt64Array = _selected_text_ids()
	if session == null or ids.is_empty():
		return
	var changed_ids: PackedInt64Array = PackedInt64Array()
	var before: Array[Dictionary] = []
	var after: Array[Dictionary] = []
	for entity_id: int in ids:
		var previous: Dictionary = session.runtime.model.text_blocks.get_record(entity_id)
		var next: Dictionary = previous.duplicate(true)
		var flags: int = int(next.get("base_style_flags", 0))
		if enabled:
			flags |= style_flag
		else:
			flags &= ~style_flag
		next["base_style_flags"] = flags & TextBlockStore.FONT_STYLE_ALL
		var runs: Array = next.get("style_runs", []) as Array
		for raw_run: Variant in runs:
			if raw_run is not Dictionary:
				continue
			var run: Dictionary = raw_run as Dictionary
			var run_flags: int = int(run.get("flags", 0))
			if enabled:
				run_flags |= style_flag
			else:
				run_flags &= ~style_flag
			run["flags"] = run_flags & TextBlockStore.FONT_STYLE_ALL
		next["style_runs"] = runs
		if next == previous:
			continue
		changed_ids.append(entity_id)
		before.append(previous)
		after.append(next)
	_execute_text_property_command(changed_ids, before, after, NotLightL10n.text("runtime.ui.board_screen.63a10b583e"), true)


func _change_selected_alignment(alignment: HorizontalAlignment) -> void:
	if _editing_text_entity_id > 0:
		_board_view.apply_editor_alignment(alignment)
		return
	var ids: PackedInt64Array = _selected_text_ids()
	if session == null or ids.is_empty():
		return
	var changed_ids: PackedInt64Array = PackedInt64Array()
	var before: Array[Dictionary] = []
	var after: Array[Dictionary] = []
	for entity_id: int in ids:
		var previous: Dictionary = session.runtime.model.text_blocks.get_record(entity_id)
		if int(previous.get("alignment", HORIZONTAL_ALIGNMENT_LEFT)) == int(alignment):
			continue
		var next: Dictionary = previous.duplicate(true)
		next["alignment"] = int(alignment)
		changed_ids.append(entity_id)
		before.append(previous)
		after.append(next)
	_execute_text_property_command(changed_ids, before, after, NotLightL10n.text("runtime.ui.board_screen.b74b8d15dc"), false)


func _change_selected_list_type(list_type: int) -> void:
	var safe_type: int = clampi(list_type, TextBlockStore.LIST_NONE, TextBlockStore.LIST_NUMBERED)
	if _editing_text_entity_id > 0:
		_board_view.apply_editor_list_type(safe_type)
		return
	var ids: PackedInt64Array = _selected_text_ids()
	if session == null or ids.is_empty():
		return
	var changed_ids: PackedInt64Array = PackedInt64Array()
	var before: Array[Dictionary] = []
	var after: Array[Dictionary] = []
	for entity_id: int in ids:
		var previous: Dictionary = session.runtime.model.text_blocks.get_record(entity_id)
		var next: Dictionary = previous.duplicate(true)
		var paragraphs: Array = _normalized_record_paragraphs(next)
		for raw_paragraph: Variant in paragraphs:
			if raw_paragraph is Dictionary:
				var paragraph: Dictionary = raw_paragraph as Dictionary
				paragraph["list_type"] = safe_type
				if safe_type == TextBlockStore.LIST_NONE:
					paragraph["indent"] = 0
		next["paragraphs"] = paragraphs
		if next == previous:
			continue
		changed_ids.append(entity_id)
		before.append(previous)
		after.append(next)
	_execute_text_property_command(changed_ids, before, after, NotLightL10n.text("runtime.ui.board_screen.a21729ad14"), true)


func _change_selected_list_indent(delta: int) -> void:
	if delta == 0:
		return
	if _editing_text_entity_id > 0:
		_board_view.adjust_editor_list_indent(delta)
		return
	var ids: PackedInt64Array = _selected_text_ids()
	if session == null or ids.is_empty():
		return
	var changed_ids: PackedInt64Array = PackedInt64Array()
	var before: Array[Dictionary] = []
	var after: Array[Dictionary] = []
	for entity_id: int in ids:
		var previous: Dictionary = session.runtime.model.text_blocks.get_record(entity_id)
		var next: Dictionary = previous.duplicate(true)
		var paragraphs: Array = _normalized_record_paragraphs(next)
		for raw_paragraph: Variant in paragraphs:
			if raw_paragraph is not Dictionary:
				continue
			var paragraph: Dictionary = raw_paragraph as Dictionary
			if int(paragraph.get("list_type", TextBlockStore.LIST_NONE)) == TextBlockStore.LIST_NONE:
				continue
			paragraph["indent"] = clampi(int(paragraph.get("indent", 0)) + delta, 0, TextBlockStore.MAX_LIST_INDENT)
		next["paragraphs"] = paragraphs
		if next == previous:
			continue
		changed_ids.append(entity_id)
		before.append(previous)
		after.append(next)
	_execute_text_property_command(changed_ids, before, after, NotLightL10n.text("runtime.ui.board_screen.40c4894efa"), true)


func _change_selected_text_color(color: Color) -> void:
	if _editing_text_entity_id > 0:
		_board_view.apply_editor_text_color(color)
		return
	var ids: PackedInt64Array = _selected_text_ids()
	if session == null or ids.is_empty():
		return
	var changed_ids: PackedInt64Array = PackedInt64Array()
	var before: Array[Dictionary] = []
	var after: Array[Dictionary] = []
	for entity_id: int in ids:
		var previous: Dictionary = session.runtime.model.text_blocks.get_record(entity_id)
		var next: Dictionary = previous.duplicate(true)
		next["text_color"] = color.to_html(true)
		var runs: Array = next.get("style_runs", []) as Array
		for raw_run: Variant in runs:
			if raw_run is Dictionary:
				(raw_run as Dictionary)["color"] = color.to_html(true)
		next["style_runs"] = runs
		if next == previous:
			continue
		changed_ids.append(entity_id)
		before.append(previous)
		after.append(next)
	_execute_text_property_command(changed_ids, before, after, NotLightL10n.text("runtime.ui.board_screen.80c359a2a3"), false)


func _change_selected_background_color(color: Color) -> void:
	if _editing_text_entity_id > 0:
		_board_view.apply_editor_background_color(color)
		return
	var ids: PackedInt64Array = _selected_text_ids()
	if session == null or ids.is_empty():
		return
	var changed_ids: PackedInt64Array = PackedInt64Array()
	var before: Array[Dictionary] = []
	var after: Array[Dictionary] = []
	for entity_id: int in ids:
		var previous: Dictionary = session.runtime.model.text_blocks.get_record(entity_id)
		var next: Dictionary = previous.duplicate(true)
		next["background_color"] = color.to_html(true)
		if next == previous:
			continue
		changed_ids.append(entity_id)
		before.append(previous)
		after.append(next)
	_execute_text_property_command(changed_ids, before, after, NotLightL10n.text("runtime.ui.board_screen.2b657afe6b"), true)


func _change_selected_background_opacity(opacity: float) -> void:
	var safe_opacity: float = clampf(opacity, 0.0, 1.0)
	if _editing_text_entity_id > 0:
		_board_view.apply_editor_background_opacity(safe_opacity)
		return
	var ids: PackedInt64Array = _selected_text_ids()
	if session == null or ids.is_empty():
		return
	var changed_ids: PackedInt64Array = PackedInt64Array()
	var before: Array[Dictionary] = []
	var after: Array[Dictionary] = []
	for entity_id: int in ids:
		var previous: Dictionary = session.runtime.model.text_blocks.get_record(entity_id)
		var background: Color = Color.from_string(str(previous.get("background_color", Color.TRANSPARENT.to_html(true))), Color.TRANSPARENT)
		if background.a <= 0.001 and safe_opacity > 0.0:
			background = Color("#e8f4e8")
		background.a = safe_opacity
		var next: Dictionary = previous.duplicate(true)
		next["background_color"] = background.to_html(true)
		if next == previous:
			continue
		changed_ids.append(entity_id)
		before.append(previous)
		after.append(next)
	_execute_text_property_command(changed_ids, before, after, NotLightL10n.text("runtime.ui.board_screen.bd7b345fcd"), true)


func _execute_text_property_command(
	ids: PackedInt64Array,
	before: Array[Dictionary],
	after: Array[Dictionary],
	label: String,
	recalculate_bounds: bool
) -> void:
	if session == null or ids.is_empty() or ids.size() != before.size() or ids.size() != after.size():
		return
	var before_bounds: Array[Rect2] = []
	var after_bounds: Array[Rect2] = []
	if recalculate_bounds:
		for index: int in range(ids.size()):
			var entity_id: int = int(ids[index])
			var bounds: Rect2 = session.runtime.model.get_entity_bounds(entity_id)
			before_bounds.append(bounds)
			after_bounds.append(TextLayoutUtils.fit_record_bounds(bounds, after[index], TextLayoutUtils.DEFAULT_MINIMUM_SIZE))
	var command: UpdateTextPropertiesCommand = UpdateTextPropertiesCommand.new(
		ids,
		before,
		after,
		label,
		before_bounds,
		after_bounds
	)
	session.execute_command(command)


func _normalized_record_paragraphs(record: Dictionary) -> Array:
	var text: String = str(record.get("text", ""))
	var target_count: int = TextBlockStore.paragraph_count_for_text(text)
	var source: Array = record.get("paragraphs", []) as Array
	var result: Array = []
	for index: int in range(target_count):
		var list_type: int = TextBlockStore.LIST_NONE
		var indent: int = 0
		if index < source.size() and source[index] is Dictionary:
			var paragraph: Dictionary = source[index] as Dictionary
			list_type = clampi(int(paragraph.get("list_type", TextBlockStore.LIST_NONE)), TextBlockStore.LIST_NONE, TextBlockStore.LIST_NUMBERED)
			indent = clampi(int(paragraph.get("indent", 0)), 0, TextBlockStore.MAX_LIST_INDENT)
		result.append({"list_type": list_type, "indent": indent})
	return result


func _update_hint_text() -> void:
	if _hint_label == null:
		return
	if _board_view != null and _board_view.is_shape_placement_active():
		NotLightL10n.bind_text(_hint_label, "visual.shape_place")
		_layout_tool_hint()
		return
	var tool_id: StringName = BoardToolController.TOOL_SELECT
	if session != null:
		tool_id = session.runtime.tools.active_tool_id
	match tool_id:
		BoardToolController.TOOL_TEXT:
			NotLightL10n.bind_text(_hint_label, "board.hint.text")
		BoardToolController.TOOL_FORMULA:
			NotLightL10n.bind_text(_hint_label, "board.hint.formula")
		BoardToolController.TOOL_DRAW:
			NotLightL10n.bind_text(_hint_label, "board.hint.draw")
		BoardToolController.TOOL_SELECT:
			var primary_id: int = session.runtime.selection.primary_id if session != null else 0
			if session != null and primary_id > 0 and session.runtime.model.connectors.contains(primary_id):
				NotLightL10n.bind_text(_hint_label, "board.hint.connector")
			else:
				NotLightL10n.bind_text(_hint_label, "board.hint.select")
		_:
			var input_mode: int = int(settings.get_snapshot().get("input_mode", int(AppSettingsStore.InputMode.MOUSE))) if settings != null else int(AppSettingsStore.InputMode.MOUSE)
			_hint_label.text = (
				NotLightL10n.text("board.hint.hand_trackpad")
				if input_mode == int(AppSettingsStore.InputMode.TRACKPAD)
				else NotLightL10n.text("board.hint.hand_mouse")
			)
	_layout_tool_hint()


func _open_rename_dialog() -> void:
	if session == null:
		return
	_rename_dialog.open_dialog(
		NotLightL10n.text("hub.board.rename_title"),
		NotLightL10n.text("runtime.ui.board_screen.411db88b78"),
		str(session.metadata.get("name", "")),
		NotLightL10n.text("common.save")
	)


func _open_settings_dialog() -> void:
	_settings_dialog.open_dialog()


func _rename_current_board(clean_name: String) -> void:
	if session != null:
		session.rename_current_board(clean_name)


func _show_info(message: String) -> void:
	if message.is_empty():
		return
	_error_label.add_theme_color_override("font_color", NotLightTheme.semantic_color("accent"))
	_error_label.text = message
	_error_panel.visible = true
	_error_timer.start()


func _show_error(message: String) -> void:
	if message.is_empty():
		return
	_error_label.add_theme_color_override("font_color", NotLightTheme.semantic_color("danger"))
	_error_label.text = message
	_error_panel.visible = true
	_error_timer.start()


func _change_selected_formula_mode(mode: int) -> bool:
	var entity_id: int = _selected_formula_id()
	if session == null or entity_id <= 0:
		return false
	var before: Dictionary = session.runtime.model.formulas.get_record(entity_id)
	var after: Dictionary = before.duplicate(true)
	after["display_mode"] = FormulaStore.normalize_display_mode(mode)
	if FormulaRenderService.normalize_record(before) == FormulaRenderService.normalize_record(after):
		return true
	return session.execute_command(UpdateFormulaCommand.new(entity_id, before, after))


func _change_selected_formula_color(color: Color) -> void:
	var entity_id: int = _selected_formula_id()
	if session == null or entity_id <= 0:
		return
	var before: Dictionary = session.runtime.model.formulas.get_record(entity_id)
	var after: Dictionary = before.duplicate(true)
	after["foreground"] = Color(color.r, color.g, color.b, 1.0)
	if FormulaRenderService.normalize_record(before) == FormulaRenderService.normalize_record(after):
		return
	session.execute_command(UpdateFormulaCommand.new(entity_id, before, after))


func action_formula_compute_result_place() -> bool:
	return _formula_compute_panel != null and _formula_compute_panel.action_place()


func action_formula_compute_result_replace() -> bool:
	return _formula_compute_panel != null and _formula_compute_panel.action_replace()


func action_formula_compute_result_copy() -> bool:
	return _formula_compute_panel != null and _formula_compute_panel.action_copy()


func action_formula_compute_result_cancel() -> bool:
	return _formula_compute_panel != null and _formula_compute_panel.action_cancel()


func action_formula_compute_result_close() -> bool:
	return _formula_compute_panel != null and _formula_compute_panel.action_close()


func action_formula_compute(operation: StringName) -> bool:
	# Formula Actions keep one semantic owner. When the editor is foreground, the
	# exact same Action computes the current unsaved draft; on the board it computes
	# the selected Formula. Buttons and Pie therefore never diverge in meaning.
	if _formula_editor != null and _formula_editor.visible:
		return _formula_editor.action_compute(operation)
	if session == null or math_computation == null:
		_show_error(NotLightL10n.text("formula.compute.error.unavailable"))
		return false
	var entity_id: int = _selected_formula_id()
	if entity_id <= 0 or not session.runtime.model.formulas.contains(entity_id):
		return false
	var source_record: Dictionary = FormulaMathSemantics.record_with_resolved_semantics(
		session.runtime.model.formulas.get_record(entity_id)
	)
	var math_document: Dictionary = MathContractV1.normalize_document(source_record.get("math", {}))
	if not MathContractV1.is_valid_document(math_document):
		_show_error(NotLightL10n.text("formula.compute.error.no_semantics"))
		return false
	if not math_computation.operation_available(operation, math_document):
		_show_error(NotLightL10n.text("formula.compute.error.unavailable_operation"))
		return false
	var bounds: Rect2 = session.runtime.model.get_entity_bounds(entity_id)
	_formula_compute_origin = FormulaComputeOrigin.BOARD
	_formula_compute_source_entity_id = entity_id
	_formula_compute_source_record = source_record.duplicate(true)
	_formula_compute_source_record["math"] = math_document
	_formula_compute_target_world = Vector2(bounds.end.x + maxf(180.0, bounds.size.x * 0.35), bounds.get_center().y)
	var request_id: String = math_computation.request(operation, math_document)
	if request_id.is_empty():
		_clear_formula_compute_state()
		_show_error(NotLightL10n.text("formula.compute.error.unavailable_operation"))
		return false
	_formula_compute_request_id = request_id
	if _formula_compute_panel != null:
		_formula_compute_panel.show_pending(operation, _text_toolbar_anchor, size)
	return true


func _on_formula_editor_compute_requested(operation: StringName, record: Dictionary) -> void:
	if _formula_editor == null or not _formula_editor.visible:
		return
	if math_computation == null:
		_formula_editor.show_compute_error_key("formula.compute.error.unavailable")
		return
	# Use the exact semantic record emitted by FormulaEditorPanel. Re-normalizing
	# presentation and reparsing the source here used to create a second semantic
	# path, which is precisely how a root Formula could succeed on the Board but
	# fail inside the editor. Both surfaces now submit one canonical Math Contract.
	var resolved_record: Dictionary = FormulaMathSemantics.record_with_resolved_semantics(record)
	var math_document: Dictionary = MathContractV1.normalize_document(resolved_record.get("math", {}))
	if not MathContractV1.is_valid_document(math_document):
		_formula_editor.show_compute_error_key("formula.compute.error.no_semantics")
		return
	if not math_computation.operation_available(operation, math_document):
		_formula_editor.show_compute_error_key("formula.compute.error.unavailable_operation")
		return
	resolved_record["math"] = math_document
	if not _formula_compute_request_id.is_empty() and math_computation.active_request_id() == _formula_compute_request_id:
		math_computation.cancel_request(_formula_compute_request_id)
	_formula_compute_origin = FormulaComputeOrigin.EDITOR
	_formula_compute_source_entity_id = _formula_edit_entity_id
	_formula_compute_source_record = resolved_record.duplicate(true)
	var request_id: String = math_computation.request(operation, math_document)
	if request_id.is_empty():
		_clear_formula_compute_state()
		_formula_editor.show_compute_error_key("formula.compute.error.unavailable_operation")
		return
	_formula_compute_request_id = request_id
	_formula_editor.show_compute_pending(operation)


func _on_formula_editor_compute_cancel_requested() -> void:
	if _formula_compute_origin != FormulaComputeOrigin.EDITOR:
		return
	if math_computation != null and not _formula_compute_request_id.is_empty():
		math_computation.cancel_request(_formula_compute_request_id)
	else:
		_clear_formula_compute_state()


func set_math_computation_service(service: MathComputationService) -> void:
	if math_computation == service:
		return
	if math_computation != null:
		if math_computation.computation_succeeded.is_connected(_on_formula_compute_succeeded):
			math_computation.computation_succeeded.disconnect(_on_formula_compute_succeeded)
		if math_computation.computation_failed.is_connected(_on_formula_compute_failed):
			math_computation.computation_failed.disconnect(_on_formula_compute_failed)
		if math_computation.computation_cancelled.is_connected(_on_formula_compute_cancelled):
			math_computation.computation_cancelled.disconnect(_on_formula_compute_cancelled)
	math_computation = service
	if math_computation == null:
		return
	if not math_computation.computation_succeeded.is_connected(_on_formula_compute_succeeded):
		math_computation.computation_succeeded.connect(_on_formula_compute_succeeded)
	if not math_computation.computation_failed.is_connected(_on_formula_compute_failed):
		math_computation.computation_failed.connect(_on_formula_compute_failed)
	if not math_computation.computation_cancelled.is_connected(_on_formula_compute_cancelled):
		math_computation.computation_cancelled.connect(_on_formula_compute_cancelled)


func _on_formula_compute_succeeded(request_id: String, result: MathComputationResult) -> void:
	if request_id != _formula_compute_request_id or result == null:
		return
	if _formula_compute_origin == FormulaComputeOrigin.EDITOR:
		if _formula_editor != null and _formula_editor.visible:
			_formula_editor.show_compute_result(result)
		_clear_formula_compute_state()
		return
	var can_replace: bool = result.operation != MathComputationOperation.SOLVE
	if _formula_compute_panel != null:
		_formula_compute_panel.show_result(result, _formula_compute_source_record, can_replace)


func _on_formula_compute_failed(request_id: String, error_code: StringName, detail: String) -> void:
	if request_id != _formula_compute_request_id:
		return
	var message_key: String = _formula_compute_error_key(error_code)
	if _formula_compute_origin == FormulaComputeOrigin.EDITOR:
		if _formula_editor != null and _formula_editor.visible:
			_formula_editor.show_compute_error_key(message_key)
		_clear_formula_compute_state()
	elif _formula_compute_panel != null:
		_formula_compute_panel.show_error_key(message_key)
	if not detail.strip_edges().is_empty():
		push_warning(String(error_code) + ": " + detail.left(2048))


func _on_formula_compute_cancelled(request_id: String) -> void:
	if request_id != _formula_compute_request_id:
		return
	if _formula_compute_origin == FormulaComputeOrigin.EDITOR:
		if _formula_editor != null and _formula_editor.visible:
			_formula_editor.clear_compute_feedback()
	else:
		if _formula_compute_panel != null:
			_formula_compute_panel.close_panel()
	_clear_formula_compute_state()


func _on_formula_compute_place_requested(result: MathComputationResult) -> void:
	if result == null or not result.ok:
		return
	var record: Dictionary = result.formula_record(_formula_compute_source_record)
	if record.is_empty():
		return
	if _create_formula_record_at(record, _formula_compute_target_world):
		if _formula_compute_panel != null:
			_formula_compute_panel.close_panel()
		_clear_formula_compute_state()


func _on_formula_compute_replace_requested(result: MathComputationResult) -> void:
	if result == null or not result.ok or session == null:
		return
	var entity_id: int = _formula_compute_source_entity_id
	if entity_id <= 0 or not session.runtime.model.formulas.contains(entity_id):
		_show_error(NotLightL10n.text("formula.compute.error.source_changed"))
		return
	var before: Dictionary = session.runtime.model.formulas.get_record(entity_id)
	var after: Dictionary = result.formula_record(before)
	if after.is_empty():
		return
	if not session.execute_command(UpdateFormulaCommand.new(entity_id, before, after)):
		_show_error(NotLightL10n.text("formula.error.update_failed"))
		return
	session.runtime.selection.set_single(entity_id)
	_mark_board_search_snapshot_dirty()
	if _formula_compute_panel != null:
		_formula_compute_panel.close_panel()
	_clear_formula_compute_state()


func _on_formula_compute_cancel_requested() -> void:
	if math_computation != null and not _formula_compute_request_id.is_empty():
		math_computation.cancel_request(_formula_compute_request_id)
	else:
		_on_formula_compute_close_requested()


func _on_formula_compute_close_requested() -> void:
	if math_computation != null and not _formula_compute_request_id.is_empty() and math_computation.active_request_id() == _formula_compute_request_id:
		math_computation.cancel_request(_formula_compute_request_id)
	if _formula_compute_panel != null:
		_formula_compute_panel.close_panel()
	_clear_formula_compute_state()


func _clear_formula_compute_state() -> void:
	_formula_compute_origin = FormulaComputeOrigin.NONE
	_formula_compute_request_id = ""
	_formula_compute_source_entity_id = 0
	_formula_compute_source_record = {}
	_formula_compute_target_world = Vector2.ZERO


func _formula_compute_error_key(error_code: StringName) -> String:
	match String(error_code):
		"formula.compute.error.runtime_missing":
			return "formula.compute.error.runtime_missing"
		"formula.compute.error.sidecar_missing":
			return "formula.compute.error.sidecar_missing"
		"formula.compute.error.runtime_unverified":
			return "formula.compute.error.runtime_unverified"
		"formula.compute.error.backend_start", "formula.compute.error.backend_exit":
			return "formula.compute.error.backend"
		"formula.compute.error.timeout":
			return "formula.compute.error.timeout"
		"formula.compute.error.submit":
			return "formula.compute.error.submit"
		"formula.compute.error.protocol", "formula.compute.error.invalid_result", "invalid_protocol", "invalid_json", "invalid_request":
			return "formula.compute.error.protocol"
		"invalid_math_contract":
			return "formula.compute.error.math_contract"
		"internal_error":
			return "formula.compute.error.internal"
		"solve_requires_equation", "solve_requires_relation", "solve_symbol_missing", "solve_requires_one_unknown":
			return "formula.compute.error.solve_shape"
		"evaluate_requires_expression", "evaluate_requires_constant_expression", "evaluate_requires_known_expression":
			return "formula.compute.error.evaluate_shape"
		"outside_real_domain":
			return "formula.compute.error.real_domain"
		"unsupported_solution_set", "unsupported_solution_family", "unsupported_multivariable_inequality_system", "solve_system_size", "unsupported_result", "unsupported_domain":
			return "formula.compute.error.unsupported_result"
		"result_too_complex", "result_too_large":
			return "formula.compute.error.result_too_large"
		_:
			return "formula.compute.error.generic"


func _copy_selected_formula_latex() -> void:
	_copy_selected_formula_latex_action()


func _copy_selected_formula_latex_action() -> bool:
	var entity_id: int = _selected_formula_id()
	if session == null or entity_id <= 0:
		return false
	ClipboardService.copy_text(session.runtime.model.formulas.get_source(entity_id))
	return true


func _build_formula_ocr_overlay() -> void:
	_formula_ocr_overlay = FormulaRecognitionProgressOverlay.new()
	_formula_ocr_overlay.name = "FormulaRecognitionProgressOverlay"
	_formula_ocr_overlay.cancel_requested.connect(_on_formula_ocr_cancel_requested)
	add_child(_formula_ocr_overlay)
	_bind_spatial_input_ownership_control(_formula_ocr_overlay)


func _on_formula_ocr_started(request_id: String) -> void:
	_formula_ocr_request_id = request_id


func _on_formula_ocr_status(request_id: String, status_key: String) -> void:
	if _formula_ocr_overlay != null:
		_formula_ocr_overlay.set_status_key(request_id, status_key)


func _on_formula_ocr_succeeded(request_id: String, result: FormulaRecognitionResult) -> void:
	if request_id != _formula_ocr_request_id or result == null or not result.is_valid():
		return
	if _formula_ocr_overlay != null:
		_formula_ocr_overlay.close()
	var source_image: Image = _formula_ocr_source_image
	if _formula_editor == null:
		_clear_formula_ocr_state()
		return
	if _formula_editor.visible:
		_formula_editor.apply_recognized_source(result.latex, source_image)
	else:
		_formula_edit_entity_id = 0
		_formula_new_world_position = _formula_ocr_target_world
		_formula_editor.open_recognized_draft({
			"source_latex": result.latex,
			"display_mode": FormulaStore.DEFAULT_DISPLAY_MODE,
			"font_scale": FormulaStore.DEFAULT_FONT_SCALE,
			"foreground": FormulaStore.DEFAULT_FOREGROUND,
		}, source_image)
	_clear_formula_ocr_state()


func _on_formula_ocr_failed(request_id: String, message_key: String, detail: String) -> void:
	if request_id != _formula_ocr_request_id:
		return
	if _formula_ocr_overlay != null:
		_formula_ocr_overlay.show_error(request_id, NotLightL10n.text(message_key), detail)
	_formula_ocr_source_image = null


func _on_formula_ocr_cancelled(request_id: String) -> void:
	if request_id != _formula_ocr_request_id:
		return
	if _formula_ocr_overlay != null:
		_formula_ocr_overlay.close()
	_clear_formula_ocr_state()


func _on_formula_ocr_cancel_requested(request_id: String) -> void:
	if formula_recognition != null and not request_id.is_empty() and formula_recognition.cancel_request(request_id):
		return
	if _formula_ocr_overlay != null:
		_formula_ocr_overlay.close()
	_clear_formula_ocr_state()


func _clear_formula_ocr_state() -> void:
	_formula_ocr_request_id = ""
	_formula_ocr_source_image = null
	_formula_ocr_target_world = Vector2.ZERO


func _on_formula_editor_recognize_clipboard_requested() -> void:
	action_recognize_formula_clipboard(_formula_new_world_position if _formula_edit_entity_id <= 0 else Vector2.ZERO)


func _on_formula_editor_visibility_changed(active: bool) -> void:
	_close_color_popover()
	if active:
		_set_library_drawer_open(false)
	else:
		if _formula_compute_origin == FormulaComputeOrigin.EDITOR and math_computation != null and not _formula_compute_request_id.is_empty():
			math_computation.cancel_request(_formula_compute_request_id)
		if _latex_reference_panel != null:
			_latex_reference_panel.close()
	if _library_button != null:
		_library_button.disabled = active
		_library_button.tooltip_text = (
			NotLightL10n.text("formula.editor.library_locked")
			if active
			else NotLightL10n.text("board.library.tooltip")
		)
	_refresh_context_toolbars()
	_update_hint_text()


func _build_handwritten_formula_overlay() -> void:
	_handwritten_formula_overlay = HandwrittenFormulaOverlay.new()
	_handwritten_formula_overlay.name = "HandwrittenFormulaOverlay"
	_handwritten_formula_overlay.draft_committed.connect(_on_handwritten_formula_committed)
	_handwritten_formula_overlay.closed.connect(_on_handwriting_overlay_closed)
	_handwritten_formula_overlay.error_requested.connect(_show_error)
	_handwritten_formula_overlay.latex_reference_requested.connect(action_handwriting_toggle_reference)
	add_child(_handwritten_formula_overlay)
	_handwritten_formula_overlay.configure(handwritten_math, formula_render)
	_bind_spatial_input_ownership_control(_handwritten_formula_overlay)


func _build_board_spatial_move_overlay() -> void:
	_board_spatial_move_overlay = BoardSpatialMoveOverlay.new()
	_board_spatial_move_overlay.name = "BoardSpatialMoveOverlay"
	_board_spatial_move_overlay.pointer_moved.connect(_on_spatial_move_pointer_moved)
	_board_spatial_move_overlay.committed.connect(_on_spatial_move_committed)
	_board_spatial_move_overlay.cancelled.connect(_on_spatial_move_cancelled)
	add_child(_board_spatial_move_overlay)
	_bind_spatial_input_ownership_control(_board_spatial_move_overlay)


func _on_formula_editor_handwriting_requested() -> void:
	if handwritten_math == null or not handwritten_math.is_runtime_available():
		_show_error(NotLightL10n.text("optional.need_seshat"))
		return
	if _handwritten_formula_overlay == null or handwritten_math == null or _formula_editor == null or not _formula_editor.visible:
		return
	# A reference opened from the compact Formula Editor is a different surface
	# contract. Close it before entering the handwriting workspace; handwriting can
	# reopen the same catalog as a coordinated companion surface immediately after.
	if _latex_reference_panel != null and _latex_reference_panel.is_open():
		_latex_reference_panel.close()
	_handwriting_return_to_editor = true
	var draft: HandwrittenFormulaDraft = HandwrittenFormulaDraft.new()
	draft.formula_record = _formula_editor.current_record()
	draft.target_world_position = _formula_new_world_position
	_handwritten_formula_overlay.open_draft(draft)


func _on_handwriting_overlay_closed() -> void:
	if _latex_reference_panel != null and _latex_reference_panel.is_compact_mode():
		_latex_reference_panel.close()
	_clear_formula_companion_layout()
	_handwriting_return_to_editor = false


func _on_handwritten_formula_committed(draft: HandwrittenFormulaDraft) -> void:
	# The unified workspace supersedes the old open_handwritten_draft editor hop;
	# only an explicitly opened Formula Editor receives the recognized source back.
	if draft == null:
		return
	var normalized: Dictionary = draft.normalized_record()
	var latex: String = str(normalized.get("source_latex", ""))
	if latex.is_empty():
		return
	if _handwriting_return_to_editor and _formula_editor.visible:
		_formula_editor.apply_handwritten_source(latex)
	elif not _create_formula_from_handwritten_draft(draft):
		return
	_handwriting_return_to_editor = false


func _create_formula_from_handwritten_draft(draft: HandwrittenFormulaDraft) -> bool:
	if session == null or draft == null:
		return false
	var normalized: Dictionary = draft.normalized_record()
	if str(normalized.get("source_latex", "")).strip_edges().is_empty():
		return false
	var center: Vector2 = draft.target_world_position
	if center == Vector2.ZERO:
		center = _formula_new_world_position
	var bounds: Rect2 = _recommended_formula_bounds(normalized, center)
	var foreground_value: Variant = normalized.get("foreground", FormulaStore.DEFAULT_FOREGROUND)
	var foreground: Color = foreground_value if foreground_value is Color else FormulaStore.DEFAULT_FOREGROUND
	var create_formula: CreateFormulaCommand = CreateFormulaCommand.new(
		bounds,
		str(normalized.get("source_latex", "")),
		int(normalized.get("display_mode", FormulaStore.DEFAULT_DISPLAY_MODE)),
		float(normalized.get("font_scale", FormulaStore.DEFAULT_FONT_SCALE)),
		foreground,
		session.runtime.model.get_max_z_order() + 1
	)
	var replace_source: bool = draft.source_disposition == HandwrittenFormulaDraft.SourceDisposition.REPLACE_STROKES
	var command: CreateFormulaFromStrokesCommand = CreateFormulaFromStrokesCommand.new(create_formula, draft.source_stroke_ids, replace_source)
	if not session.execute_command(command):
		_show_error(NotLightL10n.text("handwriting.error.commit_failed"))
		return false
	if create_formula.created_entity_id > 0:
		session.runtime.selection.set_single(create_formula.created_entity_id)
	_set_active_tool(BoardToolController.TOOL_SELECT)
	_mark_board_search_snapshot_dirty()
	return true


func _selection_contains_only_strokes(entity_ids: PackedInt64Array) -> bool:
	if session == null or entity_ids.is_empty():
		return false
	for entity_id: int in entity_ids:
		if not session.runtime.model.contains(entity_id) or session.runtime.model.get_entity_type(entity_id) != BoardEntityTypes.STROKE:
			return false
	return true


func _selection_contains_only_math_ink(entity_ids: PackedInt64Array) -> bool:
	if not _selection_contains_only_strokes(entity_ids) or session == null:
		return false
	for entity_id: int in entity_ids:
		if session.runtime.model.strokes.get_style_id(entity_id) != StrokeStore.STYLE_PEN:
			return false
	return true


func _on_spatial_move_pointer_moved(viewport_position: Vector2) -> void:
	if _board_view != null:
		# BoardSpatialMoveOverlay reports Viewport coordinates so the modal overlay
		# and the Board do not need to share the same local origin. Godot 4.4.1
		# provides the inverse conversion directly on CanvasItem.
		var board_local: Vector2 = _board_view.make_canvas_position_local(viewport_position)
		_board_view.update_spatial_move_pointer(board_local)


func _on_spatial_move_committed() -> void:
	if _board_view != null:
		_board_view.commit_spatial_move()


func _on_spatial_move_cancelled() -> void:
	if _board_view != null:
		_board_view.cancel_spatial_move()


func _update_formula_companion_layout(preparing_reference: bool = false) -> void:
	if _handwritten_formula_overlay == null or not _handwritten_formula_overlay.is_open() or _latex_reference_panel == null:
		_clear_formula_companion_layout()
		return
	var reference_active: bool = preparing_reference or (_latex_reference_panel.is_open() and _latex_reference_panel.is_compact_mode())
	if not reference_active:
		_clear_formula_companion_layout()
		return
	var plan: CompanionPanelLayoutPlan = CompanionPanelLayout.horizontal(
		size,
		FORMULA_COMPANION_WORKSPACE_PREFERRED_SIZE,
		FORMULA_COMPANION_WORKSPACE_MINIMUM_SIZE,
		FORMULA_COMPANION_REFERENCE_PREFERRED_WIDTH,
		FORMULA_COMPANION_REFERENCE_MINIMUM_WIDTH,
		FORMULA_COMPANION_GAP,
		FORMULA_COMPANION_MARGIN,
		FORMULA_COMPANION_MAX_HEIGHT_RATIO
	)
	_handwritten_formula_overlay.apply_companion_layout(plan)
	_latex_reference_panel.set_layout_rect_override(plan.companion_rect)


func _clear_formula_companion_layout() -> void:
	if _handwritten_formula_overlay != null:
		_handwritten_formula_overlay.clear_companion_layout()
	if _latex_reference_panel != null:
		_latex_reference_panel.clear_layout_rect_override()


func _build_formula_editor_panel() -> void:
	_formula_editor = FormulaEditorPanel.new()
	_formula_editor.name = "FormulaEditorPanel"
	_formula_editor.apply_requested.connect(_on_formula_editor_apply)
	_formula_editor.canceled.connect(_on_formula_editor_canceled)
	_formula_editor.color_picker_requested.connect(_open_formula_editor_color_popover)
	_formula_editor.editor_visibility_changed.connect(_on_formula_editor_visibility_changed)
	_formula_editor.recognize_clipboard_requested.connect(_on_formula_editor_recognize_clipboard_requested)
	_formula_editor.handwriting_requested.connect(_on_formula_editor_handwriting_requested)
	_formula_editor.latex_reference_requested.connect(_on_formula_reference_requested)
	_formula_editor.compute_requested.connect(_on_formula_editor_compute_requested)
	_formula_editor.compute_cancel_requested.connect(_on_formula_editor_compute_cancel_requested)
	add_child(_formula_editor)


func _build_latex_reference_panel() -> void:
	_latex_reference_panel = FormulaLatexReferencePanel.new()
	_latex_reference_panel.name = "FormulaLatexReferencePanel"
	_latex_reference_panel.entry_requested.connect(_on_latex_reference_entry_requested)
	_latex_reference_panel.closed.connect(_on_latex_reference_closed)
	add_child(_latex_reference_panel)
	if formula_render != null:
		_latex_reference_panel.configure(formula_render)


func _on_formula_reference_requested(spatial_mode: bool) -> void:
	action_formula_open_reference(spatial_mode)


func _on_latex_reference_entry_requested(entry_id: StringName) -> void:
	if _handwritten_formula_overlay != null and _handwritten_formula_overlay.is_open():
		_handwritten_formula_overlay.insert_reference_entry(entry_id)
	elif _formula_editor != null and _formula_editor.visible:
		_formula_editor.insert_reference_entry(entry_id)


func _on_latex_reference_closed() -> void:
	if _handwritten_formula_overlay != null and _handwritten_formula_overlay.is_open():
		_clear_formula_companion_layout()
		return
	if _formula_editor != null and _formula_editor.visible:
		_formula_editor.action_focus_source()


func _on_formula_create_requested(world_position: Vector2) -> void:
	if session == null or _formula_editor == null:
		return
	_formula_edit_entity_id = 0
	_formula_new_world_position = world_position
	_formula_editor.open_editor({
		"source_latex": "",
		"display_mode": FormulaStore.DEFAULT_DISPLAY_MODE,
		"font_scale": FormulaStore.DEFAULT_FONT_SCALE,
		"foreground": FormulaStore.DEFAULT_FOREGROUND,
	}, true)


func _on_formula_edit_requested(entity_id: int) -> void:
	if session == null or _formula_editor == null or not session.runtime.model.formulas.contains(entity_id):
		return
	_formula_edit_entity_id = entity_id
	_formula_new_world_position = Vector2.ZERO
	_formula_editor.open_editor(session.runtime.model.formulas.get_record(entity_id), false)


func _on_formula_editor_apply(record: Dictionary) -> void:
	if session == null or _formula_editor == null:
		return
	var normalized: Dictionary = FormulaRenderService.normalize_record(record)
	if str(normalized.get("source_latex", "")).strip_edges().is_empty():
		return
	if _formula_edit_entity_id > 0:
		var entity_id: int = _formula_edit_entity_id
		if not session.runtime.model.formulas.contains(entity_id):
			_discard_formula_draft()
			return
		var before_stored: Dictionary = session.runtime.model.formulas.get_record(entity_id)
		var before_normalized: Dictionary = FormulaRenderService.normalize_record(before_stored)
		if before_normalized != normalized:
			var update_command: UpdateFormulaCommand = UpdateFormulaCommand.new(entity_id, before_stored, normalized)
			if not session.execute_command(update_command):
				_show_error(NotLightL10n.text("formula.error.update_failed"))
				return
		_formula_editor.close_editor()
		_formula_edit_entity_id = 0
		_mark_board_search_snapshot_dirty()
		return
	if not _create_formula_record_at(normalized, _formula_new_world_position):
		return
	_formula_editor.close_editor()
	_formula_edit_entity_id = 0


func _create_formula_record_at(record: Dictionary, world_position: Vector2) -> bool:
	if session == null:
		return false
	var normalized: Dictionary = FormulaRenderService.normalize_record(record)
	if str(normalized.get("source_latex", "")).strip_edges().is_empty():
		return false
	var bounds: Rect2 = _recommended_formula_bounds(normalized, world_position)
	var z_order: int = session.runtime.model.get_max_z_order() + 1
	var foreground_value: Variant = normalized.get("foreground", FormulaStore.DEFAULT_FOREGROUND)
	var foreground: Color = foreground_value if foreground_value is Color else FormulaStore.DEFAULT_FOREGROUND
	var create_command: CreateFormulaCommand = CreateFormulaCommand.new(
		bounds,
		str(normalized.get("source_latex", "")),
		int(normalized.get("display_mode", FormulaStore.DEFAULT_DISPLAY_MODE)),
		float(normalized.get("font_scale", FormulaStore.DEFAULT_FONT_SCALE)),
		foreground,
		z_order,
		MathContractV1.normalize_document(normalized.get("math", {}))
	)
	if not session.execute_command(create_command):
		_show_error(NotLightL10n.text("formula.error.create_failed"))
		return false
	if create_command.created_entity_id > 0:
		session.runtime.selection.set_single(create_command.created_entity_id)
	# Formula creation is a one-shot placement action regardless of whether it
	# came from the editor, plain-text preview or a future semantic input path.
	_set_active_tool(BoardToolController.TOOL_SELECT)
	_mark_board_search_snapshot_dirty()
	return true


func _on_formula_editor_canceled() -> void:
	_formula_edit_entity_id = 0
	_formula_new_world_position = Vector2.ZERO


func _discard_formula_draft() -> void:
	if _formula_editor != null and _formula_editor.visible:
		_formula_editor.close_editor()
	_formula_edit_entity_id = 0
	_formula_new_world_position = Vector2.ZERO


func _recommended_formula_bounds(record: Dictionary, center: Vector2) -> Rect2:
	var default_size: Vector2 = Vector2(300.0, 104.0)
	if int(record.get("display_mode", FormulaStore.DEFAULT_DISPLAY_MODE)) == FormulaStore.DISPLAY_INLINE:
		default_size = Vector2(250.0, 76.0)
	if formula_render != null:
		var texture: Texture2D = formula_render.get_cached_texture(record, 512.0)
		if texture != null:
			var source: Vector2 = texture.get_size()
			if source.x > 0.0 and source.y > 0.0:
				var scale_value: float = minf(0.48, minf(520.0 / source.x, 260.0 / source.y))
				default_size = (source * scale_value).ceil() + Vector2.ONE * 8.0
				default_size = default_size.max(Vector2(36.0, 28.0))
	return Rect2(center - default_size * 0.5, default_size)


func _ensure_content_transformations() -> void:
	if is_instance_valid(_transform_panel):
		return
	_transform_preview = NotLightContentPreview.new()
	add_child(_transform_preview)
	_transform_preview.hide()
	_transform_preview.set_formula_service(formula_render)
	_transform_preview.configure_resources(image_cache, pdf_media, video_media, audio_media)
	_transform_panel = NotLightContentTransformPanel.new()
	add_child(_transform_panel)
	_transform_panel.dismissed.connect(func() -> void:
		_sync_spatial_input_ownership()
		_reposition_context_toolbars())
	_transform_panel.history_requested.connect(func() -> void: action_open_clipboard_history(_board_view.get_pointer_world_position()))
	_transform_panel.applied.connect(_mark_board_search_snapshot_dirty)


func _open_special_paste(world_position: Vector2) -> void:
	if session == null or _board_view == null or session.current_board_id.is_empty() or _board_view.is_text_editor_active():
		return
	ClipboardService.capture_current()
	var source: String = ClipboardService.read_text()
	var options: Dictionary = {}
	var original: Callable = Callable()
	var thumbnail: Texture2D = null
	if source == NativeBoardView.INTERNAL_CLIPBOARD_MARKER:
		var command: PasteBoardObjectsCommand = session.runtime.clipboard.make_paste_command_at(world_position)
		if command != null:
			original = func() -> bool:
				if not session.execute_command(command):
					return false
				var ids: PackedInt64Array = command.created_selectable_ids
				session.runtime.selection.set_many(ids, ids[-1] if not ids.is_empty() else 0)
				return true
	else:
		options = NotLightContentTransformations.paste_options(source)
		if ClipboardService.has_image():
			var image: Image = ClipboardService.read_image()
			if image != null and not image.is_empty():
				original = func() -> bool: return _paste_image_payload_at(image, world_position)
				var thumb: Image = image.duplicate() as Image
				var ratio: float = minf(1.0, 320.0 / float(maxi(thumb.get_width(), thumb.get_height())))
				thumb.resize(maxi(1, int(thumb.get_width() * ratio)), maxi(1, int(thumb.get_height() * ratio)))
				thumbnail = ImageTexture.create_from_image(thumb)
	_ensure_content_transformations()
	if _ai_panel != null and _ai_panel.visible:
		_ai_panel.close_panel()
	_transform_panel.open_options(session, _board_view, _transform_preview, options, world_position, 0, NotLightContentTransformations.preferred_paste_mode(source, options), original, thumbnail)
	_sync_spatial_input_ownership()


func _extract_selected_content() -> void:
	var entity_id: int = _selected_rich_id()
	if entity_id <= 0 or _board_view == null:
		return
	if not NotLightRichContent.is_builtin(session.runtime.model.modules.get_module_id(entity_id)): return
	var state: Dictionary = session.runtime.model.modules.get_state(entity_id)
	var source: String = NotLightRichContent.source_from_state(state)
	var options: Dictionary = {}
	for mode: StringName in [&"blocks", &"formulas", &"tables", &"code"]:
		var plan: NotLightContentPlan = NotLightContentTransformations.extract(source, mode)
		if plan != null:
			for item: NotLightContentItem in plan.items:
				if item.kind == &"table" and item.content.strip_edges() == source.strip_edges():
					item.dimensions = state.duplicate(true)
			options[mode] = plan
	_ensure_content_transformations()
	if _ai_panel != null and _ai_panel.visible:
		_ai_panel.close_panel()
	var bounds: Rect2 = session.runtime.model.get_entity_bounds(entity_id)
	_transform_panel.open_options(session, _board_view, _transform_preview, options, Vector2(bounds.end.x + 80.0, bounds.position.y), entity_id)
	_sync_spatial_input_ownership()


func _on_content_board_closed() -> void:
	_navigation_history.clear()
	_navigation_departure_view.clear()
	_navigation_restore_view.clear()
	_navigation_previous_id = ""
	_navigating_back = false
	_refresh_navigation_back()
	_close_other_workspace(null)
	_cancel_embedded()
	if is_instance_valid(_transform_panel):
		_transform_panel.cancel()
	if is_instance_valid(_visual_editor):
		_visual_editor.dismiss()
	if is_instance_valid(_rich_editor):
		_rich_editor._dismiss()


func _build_workspace_navigator() -> void:
	_navigator = NotLightBoardNavigatorPanel.new()
	add_child(_navigator)
	_navigator.minimum_size_changed.connect(_queue_workspace_fit)
	_navigator.closed.connect(_on_navigator_closed)
	_navigator.open_requested.connect(_navigate_to_board)
	_navigator.reference_requested.connect(_create_board_reference)
	_navigator.create_requested.connect(_create_board_from_navigator)
	_navigator.back_requested.connect(_navigate_back)
	_navigator.embedded_requested.connect(_create_embedded_board)
	_navigator.visibility_changed.connect(_sync_spatial_input_ownership)
	_workspace_menu = PopupMenu.new()
	add_child(_workspace_menu)
	_workspace_menu.id_pressed.connect(_on_workspace_menu_selected)

func _open_workspace_menu() -> void:
	_workspace_menu.clear()
	var keys: Array[String] = ["spaces.ai", "spaces.modules", "spaces.resources", "spaces.boards"]
	var shortcuts: Array[String] = ["J", "K", "L", ";"]
	for index: int in range(keys.size()):
		_workspace_menu.add_item(NotLightL10n.text(keys[index]) + "   Ctrl+" + shortcuts[index], index)
	_workspace_menu.add_separator(NotLightL10n.text("spaces.docked"))
	for index: int in range(keys.size()):
		_workspace_menu.add_item(NotLightL10n.text(keys[index]) + "   Ctrl+Shift+" + shortcuts[index], index + 4)
	_workspace_menu.position = Vector2i(Vector2(_library_button.get_global_rect().end.x + 8.0, _library_button.get_global_rect().position.y))
	_workspace_menu.popup()

func _on_workspace_menu_selected(id: int) -> void:
	_open_workspace_panel(id % 4, id >= 4)

func _close_other_workspace(keep: Control) -> void:
	if _navigator != null and _navigator != keep:
		_navigator.hide()
	if _ai_panel != null and _ai_panel != keep and _ai_panel.visible:
		_ai_panel.close_panel()
	if _library_drawer != null and _library_drawer != keep:
		_library_drawer_open = false
		_library_drawer.hide()
	if _module_picker != null and _module_picker != keep:
		_module_picker_open = false
		_module_picker.hide()

func _open_workspace_panel(id: int, docked: bool) -> void:
	if session == null or session.current_board_id.is_empty() or is_instance_valid(_space_editor):
		return
	if (_settings_dialog != null and _settings_dialog.visible) or (_formula_editor != null and _formula_editor.visible) or (_asset_preview != null and _asset_preview.visible) or (_notes_workspace != null and _notes_workspace.visible) or (_resource_graph != null and _resource_graph.is_open()) or (_spatial_library != null and _spatial_library.is_open()) or (_feed != null and _feed.is_open()):
		return
	_workspace_anchor = _board_view.get_pointer_screen_position()
	_workspace_floating = not docked
	var target: Control = null
	match id:
		0: target = _ai_panel
		1: target = _module_picker
		2: target = _library_drawer
		3: target = _navigator
	_close_other_workspace(target)
	_sync_spatial_input_ownership()
	match id:
		0: action_open_ai(docked)
		1: _set_module_picker_open(true)
		2: _set_library_drawer_open(true)
		3:
			if repository == null:
				return
			_navigator.populate(repository.list_boards(), session.current_board_id, not _navigation_history.is_empty())
			_begin_workspace_show(_navigator, _navigator.focus_search)
	_sync_spatial_input_ownership()

func _queue_workspace_fit() -> void:
	if _workspace_fit_queued:
		return
	_workspace_fit_queued = true
	call_deferred("_flush_workspace_fit")

func _flush_workspace_fit() -> void:
	_workspace_fit_queued = false
	_fit_library_drawers()

func _begin_workspace_show(panel: Control, focus_action: Callable) -> void:
	# Visible but transparent: Godot Containers only settle while participating in layout.
	panel.modulate.a = 0.0
	panel.show()
	panel.move_to_front()
	_stabilize_workspace(panel)
	_workspace_warmup.schedule(self, _finish_workspace_show.bind(panel, focus_action), 3, _stabilize_workspace.bind(panel))

func _stabilize_workspace(panel: Control) -> void:
	if not is_instance_valid(panel) or not panel.visible:
		return
	_place_workspace(panel, not _workspace_floating)
	ControlLayoutWarmup.refresh_layout_tree(panel)
	_place_workspace(panel, not _workspace_floating)

func _finish_workspace_show(panel: Control, focus_action: Callable) -> void:
	if not is_instance_valid(panel) or not panel.visible:
		return
	_place_workspace(panel, not _workspace_floating)
	panel.modulate.a = 1.0
	if focus_action.is_valid():
		focus_action.call()

func _place_workspace(panel: Control, docked: bool) -> void:
	panel.clip_contents = true
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	var width: float = minf(_library_drawer_width(), maxf(1.0, size.x - 24.0))
	var available_height: float = maxf(1.0, size.y - (112.0 if docked else 40.0))
	var height: float = available_height if docked else minf(600.0, available_height)
	var extent: Vector2 = Vector2(width, height)
	var minimum: Vector2 = panel.get_combined_minimum_size().max(Vector2.ONE)
	# Respect intrinsic minimums without letting a transient container grow outside its screen allocation.
	var factor: float = ControlLayoutWarmup.bounded_scale(extent, minimum)
	var origin: Vector2 = Vector2(size.x - width - 22.0, 22.0) if docked else _workspace_anchor + Vector2(16.0, 16.0)
	panel.pivot_offset = Vector2.ZERO
	panel.size = extent / factor
	panel.scale = Vector2.ONE * factor
	panel.position = Vector2(clampf(origin.x, 8.0, maxf(8.0, size.x - extent.x - 8.0)), clampf(origin.y, 8.0, maxf(8.0, size.y - extent.y - 8.0)))

func _on_navigator_closed() -> void:
	_board_view.grab_focus()
	_sync_spatial_input_ownership()

func _navigate_to_board(board_id: String) -> void:
	if session == null or repository == null or board_id == session.current_board_id:
		return
	if not repository.contains_board(board_id):
		_show_error(NotLightL10n.text("spaces.missing"))
		return
	if not finish_embedded_if_active():
		return
	_board_view.commit_active_editor()
	flush_view_state()
	if not session.save_now_sync():
		_show_error(NotLightL10n.text("spaces.save_failed"))
		return
	_navigation_departure_view = _board_view.get_view_state()
	_close_other_workspace(null)
	board_switch_requested.emit(board_id)
	_navigation_departure_view.clear()

func _refresh_navigation_back() -> void:
	if _navigation_back_button == null:
		return
	while not _navigation_history.is_empty():
		var candidate: String = str(_navigation_history[-1].get("board_id", ""))
		if repository != null and session != null and candidate != session.current_board_id and repository.contains_board(candidate):
			break
		_navigation_history.remove_at(_navigation_history.size() - 1)
	_navigation_back_button.visible = not _navigation_history.is_empty()
	if _navigation_back_button.visible:
		_navigation_back_button.tooltip_text = NotLightL10n.text("spaces.back_board")

func _navigate_back() -> void:
	while not _navigation_history.is_empty():
		var entry: Dictionary = _navigation_history[-1]
		var board_id: String = str(entry.get("board_id", ""))
		_navigation_history.remove_at(_navigation_history.size() - 1)
		if repository != null and session != null and repository.contains_board(board_id) and board_id != session.current_board_id:
			_navigating_back = true
			_navigation_restore_view = (entry.get("view", {}) as Dictionary).duplicate(true)
			_navigate_to_board(board_id)
			if _navigating_back:
				# Save/open failed: retain the exact previous history entry.
				_navigation_history.append(entry)
				_navigating_back = false
			_navigation_restore_view.clear()
			_refresh_navigation_back()
			return
	_refresh_navigation_back()

func _create_board_from_navigator(title: String) -> void:
	if repository == null:
		return
	var created: Dictionary = repository.create_board(title)
	if created.is_empty():
		_show_error(repository.get_last_error())
		return
	_navigate_to_board(str(created.get("id", "")))

func _create_board_reference(board_id: String, title: String) -> void:
	if session == null or repository == null or board_id == session.current_board_id or not repository.contains_board(board_id):
		return
	_create_space_object(NotLightBoardSpaceContent.REFERENCE_ID, {"board_id": board_id}, title, Vector2(320, 180))

func _create_embedded_board() -> void:
	_create_space_object(NotLightBoardSpaceContent.EMBEDDED_ID, NotLightBoardSpaceContent.make_embedded(), NotLightL10n.text("spaces.embedded"), Vector2(640, 420))

func _create_space_object(module_id: String, state: Dictionary, title: String, extent: Vector2) -> void:
	if session == null:
		return
	var location: Vector2 = _board_view.get_view_center_world_position() - extent * 0.5
	var command: CreateModuleCommand = CreateModuleCommand.new(Rect2(location, extent), module_id, 1, state, title, PackedStringArray(), session.runtime.model.get_max_z_order() + 1)
	if not session.execute_command(command):
		_show_error(NotLightL10n.text("transform.failed"))
		return
	_close_other_workspace(null)
	_set_active_tool(BoardToolController.TOOL_SELECT)
	session.runtime.selection.set_single(command.created_entity_id)
	_board_view.grab_focus()
	_sync_spatial_input_ownership()

func _open_embedded_board(id: int) -> void:
	if is_instance_valid(_space_editor) or session == null or not session.runtime.model.modules.contains(id):
		return
	_board_view.commit_active_editor()
	_close_other_workspace(null)
	var editor: NotLightEmbeddedBoardEditor = NotLightEmbeddedBoardEditor.new()
	editor.theme = theme
	add_child(editor)
	if not editor.configure(id, session.current_board_id, session.runtime.model.modules.get_record(id), formula_render, settings.get_snapshot()):
		editor.queue_free()
		_show_error(NotLightL10n.text("spaces.invalid"))
		return
	_space_editor = editor
	editor.runtime.clipboard = session.runtime.clipboard
	editor.configure_resources(asset_library, image_cache, pdf_media, video_media, audio_media, video_extract, settings)
	_space_backdrop = Control.new()
	_space_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_space_backdrop.z_index = 540
	add_child(_space_backdrop)
	_space_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	move_child(_space_backdrop, editor.get_index())
	editor.finish_requested.connect(_finish_embedded_requested)
	editor.cancel_requested.connect(_cancel_embedded)
	# Keep the editor inside the actual object. Bring tiny/offscreen cards into a comfortable view first.
	var bounds: Rect2 = session.runtime.model.get_entity_bounds(id)
	var safe: Rect2 = Rect2(Vector2(90, 85), (size - Vector2(120, 175)).max(Vector2(120, 120)))
	var rotated_bounds: Rect2 = BoardTransformGeometry.enclosing_aabb(bounds, session.runtime.model.transforms.get_rotation(id))
	var screen_bounds: Rect2 = Rect2(_board_view.world_to_screen(rotated_bounds.position), rotated_bounds.size * _board_view.zoom)
	if screen_bounds.size.x < 520.0 or screen_bounds.size.y < 330.0 or not safe.encloses(screen_bounds):
		_board_view.focus_world_rect(rotated_bounds, safe)
		_board_view.set_view_state(_board_view.get_view_state())
	editor.modulate.a = 0.0
	_place_embedded_editor()
	editor.prepare_layout(_place_embedded_editor)
	_board_view.set_module_surface_active(id, true)
	_sync_spatial_input_ownership()
	editor.board_view.grab_focus()

func _place_embedded_editor() -> void:
	if not is_instance_valid(_space_editor) or session == null:
		return
	var bounds: Rect2 = session.runtime.model.get_entity_bounds(_space_editor.entity_id)
	var extent: Vector2 = (bounds.size * _board_view.zoom).max(Vector2.ONE)
	var minimum: Vector2 = _space_editor.get_combined_minimum_size().max(Vector2(560, 360))
	# Bound the render target on large/high-zoom cards. Scale the editor, not its world data.
	var factor: float = ControlLayoutWarmup.bounded_scale(extent, minimum, Vector2(1600, 1000))
	_space_editor.size = extent / factor
	_space_editor.pivot_offset = _space_editor.size * 0.5
	_space_editor.scale = Vector2.ONE * factor
	_space_editor.rotation = session.runtime.model.transforms.get_rotation(_space_editor.entity_id)
	_space_editor.position = _board_view.world_to_screen(bounds.get_center()) - _space_editor.size * 0.5
	_space_editor.update_surface_budget()

func _finish_embedded_requested() -> void:
	finish_embedded_if_active()

func finish_embedded_if_active() -> bool:
	if not is_instance_valid(_space_editor):
		return true
	if session.current_board_id != _space_editor.owner_board_id or session.runtime.model.modules.get_record(_space_editor.entity_id) != _space_editor.original_record:
		_show_error(NotLightL10n.text("rich.conflict"))
		return false
	if _space_editor.has_open_rich_editor():
		return false
	var record: Dictionary = _space_editor.make_record()
	if record.is_empty():
		return false
	if record != _space_editor.original_record:
		var command: UpdateModuleStateCommand = UpdateModuleStateCommand.new(_space_editor.entity_id, _space_editor.original_record, record, NotLightL10n.text("spaces.embedded_edit"))
		command.merge_enabled = false
		if not session.execute_command(command):
			return false
	_cancel_embedded()
	return true

func _cancel_embedded() -> void:
	if not is_instance_valid(_space_editor):
		return
	var editor: NotLightEmbeddedBoardEditor = _space_editor
	editor.shutdown()
	_space_editor = null
	if is_instance_valid(_space_backdrop):
		_space_backdrop.hide()
		_space_backdrop.queue_free()
	_space_backdrop = null
	_board_view.set_module_surface_active(editor.entity_id, false)
	editor.hide()
	editor.queue_free()
	_board_view.grab_focus()
	_sync_spatial_input_ownership()
	_refresh_context_toolbars()

func _build_group_toolbar() -> void:
	_group_toolbar = PanelContainer.new()
	_group_toolbar.theme_type_variation = &"ContextToolbarPanel"
	_group_toolbar.z_index = 220
	_group_toolbar.hide()
	add_child(_group_toolbar)
	var stack: VBoxContainer = VBoxContainer.new()
	_group_toolbar.add_child(stack)
	_group_label = Label.new()
	_group_label.theme_type_variation = &"CaptionStrongLabel"
	stack.add_child(_group_label)
	var row: HBoxContainer = HBoxContainer.new()
	stack.add_child(row)
	_group_action_button = Button.new()
	_group_action_button.pressed.connect(_group_toolbar_action)
	row.add_child(_group_action_button)
	_alignment_menu = MenuButton.new()
	_alignment_menu.icon = preload("res://assets/icons/spatial_alignment.svg")
	_alignment_menu.theme_type_variation = &"IconButton"
	NotLightL10n.bind_tooltip(_alignment_menu, "alignment.menu")
	_alignment_menu.get_popup().about_to_popup.connect(_prepare_alignment_menu)
	_alignment_menu.get_popup().id_pressed.connect(_apply_alignment)
	row.add_child(_alignment_menu)
	NotLightSpatialAlignmentMenu.populate_menu(_alignment_menu, 2)
	NotLightTheme.style_borderless_window(_alignment_menu.get_popup())
	_group_transform_button = Button.new()
	_group_transform_button.theme_type_variation = &"IconButton"
	_group_transform_button.icon = preload("res://assets/icons/pages.svg")
	NotLightL10n.bind_tooltip(_group_transform_button, "transform.spatial_title")
	_group_transform_button.pressed.connect(_transform_selected_space)
	row.add_child(_group_transform_button)
	_space_open_button = Button.new()
	NotLightL10n.bind_text(_space_open_button, "spaces.open")
	_space_open_button.pressed.connect(_open_selected_space)
	row.add_child(_space_open_button)
	_space_rename_button = Button.new()
	_space_rename_button.theme_type_variation = &"IconButton"
	_space_rename_button.icon = preload("res://assets/icons/edit.svg")
	NotLightL10n.bind_tooltip(_space_rename_button, "spaces.rename")
	_space_rename_button.pressed.connect(_open_space_rename)
	row.add_child(_space_rename_button)
	_space_rename_dialog = NameDialog.new()
	_space_rename_dialog.submitted.connect(_rename_space)
	add_child(_space_rename_dialog)
	_group_copy_button = Button.new()
	_group_copy_button.theme_type_variation = &"IconButton"
	_group_copy_button.icon = preload("res://assets/icons/copy.svg")
	NotLightL10n.bind_tooltip(_group_copy_button, "common.duplicate")
	_group_copy_button.pressed.connect(_board_view.duplicate_selection)
	row.add_child(_group_copy_button)
	_group_delete_button = Button.new()
	_group_delete_button.theme_type_variation = &"IconButton"
	_group_delete_button.icon = preload("res://assets/icons/trash.svg")
	NotLightL10n.bind_tooltip(_group_delete_button, "common.delete")
	_group_delete_button.pressed.connect(_board_view.delete_selection)
	row.add_child(_group_delete_button)

func _change_selected_group(mode: int) -> void:
	if session == null:
		return
	_board_view.commit_active_editor()
	session.execute_command(ChangeBoardGroupCommand.new(session.runtime.selection.get_selected_ids(), mode))
	_refresh_context_toolbars()

func _group_toolbar_action() -> void:
	var ids: PackedInt64Array = session.runtime.selection.get_selected_ids()
	var mode: int = 1 if session.runtime.groups.selected_group(ids) > 0 else (2 if ids.size() == 1 else 0)
	_change_selected_group(mode)

func _open_selected_space() -> void:
	if session != null and session.runtime.selection.size() == 1:
		_on_module_open_requested(session.runtime.selection.primary_id)

func _open_space_rename() -> void:
	if session == null or session.runtime.selection.size() != 1:
		return
	var id: int = session.runtime.selection.primary_id
	if session.runtime.model.modules.get_module_id(id) != NotLightBoardSpaceContent.EMBEDDED_ID:
		return
	_space_rename_id = id
	_space_rename_owner = session.current_board_id
	_space_rename_dialog.open_dialog(NotLightL10n.text("spaces.rename"), NotLightL10n.text("spaces.rename_help"), session.runtime.model.modules.get_instance_title(id), NotLightL10n.text("common.save"))

func _rename_space(value: String) -> void:
	if session == null or session.current_board_id != _space_rename_owner or session.runtime.model.modules.get_module_id(_space_rename_id) != NotLightBoardSpaceContent.EMBEDDED_ID:
		return
	var old_title: String = session.runtime.model.modules.get_instance_title(_space_rename_id)
	var clean: String = value.strip_edges().left(ModuleStore.MAX_TITLE_LENGTH)
	if clean.is_empty() or clean == old_title:
		return
	if session.execute_command(RenameEmbeddedBoardCommand.new(_space_rename_id, old_title, clean)):
		_refresh_context_toolbars()

func _reposition_group_toolbar(allowed: bool) -> void:
	if _group_toolbar == null or session == null:
		return
	var ids: PackedInt64Array = session.runtime.selection.get_selected_ids()
	var grouped: bool = session.runtime.groups.selected_group(ids) > 0
	var child: bool = ids.size() == 1 and session.runtime.groups.group_of(ids[0]) > 0
	var module_id: String = session.runtime.model.modules.get_module_id(ids[0]) if ids.size() == 1 else ""
	var space: bool = NotLightBoardSpaceContent.is_space(module_id)
	_group_toolbar.visible = allowed and not is_instance_valid(_space_editor) and (ids.size() > 1 or child or space)
	if not _group_toolbar.visible:
		return
	_group_label.text = NotLightL10n.text("spaces.group_type" if grouped or child else ("spaces.embedded" if module_id == NotLightBoardSpaceContent.EMBEDDED_ID else ("spaces.reference_type" if space else "spaces.selection")))
	if grouped:
		_group_label.text += " · %d" % ids.size()
	elif module_id == NotLightBoardSpaceContent.EMBEDDED_ID and not child:
		var title: String = session.runtime.model.modules.get_instance_title(ids[0])
		if not title.is_empty():
			_group_label.text = title.left(42) + ("…" if title.length() > 42 else "")
	_group_action_button.visible = ids.size() > 1 or child
	_group_transform_button.visible = ids.size() > 1
	_alignment_menu.visible = ids.size() > 1 and not grouped
	_group_action_button.text = NotLightL10n.text("spaces.ungroup" if grouped else ("spaces.detach" if child else "spaces.group"))
	_space_open_button.visible = space
	_space_rename_button.visible = module_id == NotLightBoardSpaceContent.EMBEDDED_ID
	_group_copy_button.visible = grouped or space
	_group_delete_button.visible = grouped or space
	var desired: Vector2 = _group_toolbar.get_combined_minimum_size()
	_group_toolbar.size = desired
	var y: float = _text_toolbar_anchor.position.y - desired.y - 12.0 if child or (ids.size() > 1 and not grouped) else _text_toolbar_anchor.end.y + 10.0
	if y + desired.y > size.y - 10.0:
		y = _text_toolbar_anchor.position.y - desired.y - 10.0
	_group_toolbar.position = Vector2(clampf(_text_toolbar_anchor.get_center().x - desired.x * 0.5, 14.0, maxf(14.0, size.x - desired.x - 14.0)), clampf(y, 10.0, maxf(10.0, size.y - desired.y - 10.0)))


func _transform_selected_space() -> void:
	if session == null or is_instance_valid(_space_editor):
		return
	_board_view.commit_active_editor()
	var proposal: NotLightSpatialContentPlan = NotLightContentTransformations.spatial_options(session.runtime, session.runtime.selection.get_selected_ids())
	_ensure_content_transformations()
	_close_other_workspace(null)
	_transform_panel.open_spatial(session, _board_view, _transform_preview, proposal)
	_sync_spatial_input_ownership()


func _toggle_spatial_alignment(enabled: bool) -> void:
	_board_view.set_spatial_alignment_enabled(enabled)
	if is_instance_valid(_space_editor):
		_space_editor.board_view.set_spatial_alignment_enabled(enabled)
	if settings != null:
		settings.set_spatial_alignment_enabled(enabled)

func _prepare_alignment_menu() -> void:
	if session == null: return
	NotLightSpatialAlignmentMenu.populate_menu(_alignment_menu, BoardSpatialAlignment.units(session.runtime, session.runtime.selection.get_selected_ids()).size())

func _apply_alignment(mode: int) -> void:
	if session == null or is_instance_valid(_space_editor): return
	_board_view.align_selection(mode)
	_refresh_context_toolbars()
