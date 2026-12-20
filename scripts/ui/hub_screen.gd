# SPDX-License-Identifier: GPL-3.0-or-later
class_name HubScreen
extends Control

signal board_open_requested(board_id: String)
signal exit_requested

const SECTION_BOARDS: int = 0
const SECTION_LIBRARY: int = 1
const SECTION_MODULES: int = 2
const BOARD_PAGE_SIZE: int = 24
const ALL_FOLDERS: String = "*"

var repository: BoardRepository
var asset_library: AssetLibraryService
var note_repository: NoteRepository
var formula_render: FormulaRenderService
var app_audio: AppAudioService
var settings: AppSettingsStore
var portable_packages: NotLightPortablePackageService
var pdf_media: PdfMediaService
var pdf_optimizer: PdfOptimizationService
var video_extract: VideoExtractService
var module_registry: ModuleRegistry
var module_packages: ModulePackageService
var _section_nav: HubSectionNav
var _boards_page: Control
var _library_page: Control
var _modules_page: Control
var _create_button: Button
var _board_import_button: Button
var _search_edit: LineEdit
var _grid: GridContainer
var _empty_panel: PanelContainer
var _empty_title: Label
var _empty_description: Label
var _empty_create_button: Button
var _count_label: Label
var _boards_load_more_button: Button
var _board_page_index: int = 0
var _boards_previous_button: Button
var _boards_page_label: Label
var _boards_pager: PanelContainer
var _boards_scroll: ScrollContainer
var _boards_scroll_margin: MarginContainer
var _search_timer: Timer
var _folder_filter: OptionButton
var _favorite_filter: Button
var _sort_filter: OptionButton
var _sort_mode: int = 0
var _favorites_only: bool = false
var _empty_reset_button: Button
var _folder_menu: MenuButton
var _folder_dialog: NameDialog
var _folder_delete_dialog: ConfirmActionDialog
var _move_folder_menu: PopupMenu
var _move_folder_ids: PackedStringArray = PackedStringArray()
var _move_board_id: String = ""
var _folder_data: Dictionary = {}
var _selected_folder: String = ALL_FOLDERS
var _folder_edit_id: String = ""
var _create_dialog: NameDialog
var _rename_dialog: NameDialog
var _delete_dialog: ConfirmActionDialog
var _settings_dialog: SettingsDialog
var _credits_dialog: CreditsDialog
var _about_dialog: ProjectAboutDialog
const DEMO_BOARD_DIR: String = "res://demo_boards"
var _demo_menu: MenuButton
var _demo_paths: PackedStringArray = PackedStringArray()
var _pending_import_demo: bool = false
var _board_import_dialog: FileDialog
var _board_import_preflight: AssetImportPreflightDialog
var _pending_import_path: String = ""
var _pending_import_token: String = ""
var _board_export_dialog: FileDialog
var _board_export_options_dialog: BoardExportOptionsDialog
var _asset_view: AssetLibraryView
var _asset_preview: AssetPreviewOverlay
var _feed: VideoFeedOverlay
var _spatial_library: SpatialResourceLibraryOverlay
var _resource_graph: ResourceGraphOverlay
var _notes_workspace: NoteWorkspaceOverlay
var _module_view: ModuleLibraryView
var _module_preview: ModulePreviewOverlay
var _resource_rename_controller: ResourceRenameController
var _pending_board_id: String = ""
var _pending_export_board_id: String = ""
var _pending_export_board_name: String = ""
var _pending_export_options: Dictionary = {}
var _all_boards: Array[Dictionary] = []
var _message_panel: PanelContainer
var _message_label: Label
var _message_timer: Timer
var _section: int = SECTION_BOARDS
var _boards_refresh_pending: bool = false
var _global_spatial_input_suspended: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_build_dialogs()
	_build_resource_rename_controller()
	resized.connect(_update_grid_columns)
	_set_section(SECTION_BOARDS)
	NotLightL10n.connect_locale_changed(_on_locale_changed)


func configure(
	board_repository: BoardRepository,
	library_service: AssetLibraryService,
	app_settings: AppSettingsStore,
	image_cache: ImageAssetCache = null,
	pdf_service: PdfMediaService = null,
	video_media: VideoMediaService = null,
	video_extract: VideoExtractService = null,
	audio_media: AudioMediaService = null,
	package_service: NotLightPortablePackageService = null,
	pdf_optimization_service: PdfOptimizationService = null,
	module_registry_service: ModuleRegistry = null,
	module_package_service: ModulePackageService = null,
	note_repository_service: NoteRepository = null,
	formula_service: FormulaRenderService = null,
	app_audio_service: AppAudioService = null
) -> void:
	repository = board_repository
	asset_library = library_service
	settings = app_settings
	portable_packages = package_service
	_refresh_demo_menu()
	pdf_media = pdf_service
	pdf_optimizer = pdf_optimization_service
	self.video_extract = video_extract
	module_registry = module_registry_service
	module_packages = module_package_service
	note_repository = note_repository_service
	formula_render = formula_service
	app_audio = app_audio_service
	if _resource_rename_controller != null:
		_resource_rename_controller.configure(asset_library, note_repository)
	if not repository.boards_changed.is_connected(_on_boards_changed):
		repository.boards_changed.connect(_on_boards_changed)
	if not repository.repository_error.is_connected(_show_error):
		repository.repository_error.connect(_show_error)
	if asset_library != null:
		_asset_view.configure(asset_library, image_cache, video_media, settings, audio_media, portable_packages, pdf_media, pdf_optimizer)
		if _asset_preview != null:
			_asset_preview.configure(asset_library, image_cache, video_media, audio_media, pdf_media, video_extract, false)
		if _feed != null:
			_feed.configure(asset_library, video_media, video_extract, false)
		if _spatial_library != null:
			_spatial_library.configure(asset_library, image_cache, video_media, audio_media, pdf_media, settings, note_repository)
		if _resource_graph != null:
			_resource_graph.configure(asset_library, settings, image_cache, video_media, audio_media, pdf_media)
	if _notes_workspace != null:
		_notes_workspace.configure(note_repository, false, formula_render, settings, asset_library, image_cache, video_media, audio_media, pdf_media, module_registry, "hub")
	if _module_view != null:
		_module_view.configure(module_registry, module_packages, repository)
	if _module_preview != null:
		_module_preview.configure(module_registry)
	if settings != null:
		_settings_dialog.configure(settings, asset_library, video_media, true, module_registry, app_audio, repository)
		if not settings.settings_error.is_connected(_show_error):
			settings.settings_error.connect(_show_error)
	var window: Window = get_window()
	if window != null and not window.files_dropped.is_connected(_on_files_dropped):
		window.files_dropped.connect(_on_files_dropped)
	_reload_boards()


func _exit_tree() -> void:
	var window: Window = get_window()
	if window != null and window.files_dropped.is_connected(_on_files_dropped):
		window.files_dropped.disconnect(_on_files_dropped)
	NotLightL10n.disconnect_locale_changed(_on_locale_changed)


func prepare_for_activation() -> void:
	# Hub is retained between board visits. Hidden views only mark themselves dirty;
	# materialization is deferred until the Hub is actually visible again. This keeps
	# board saves/imports from rebuilding hundreds of hidden cards.
	if _boards_refresh_pending and _section == SECTION_BOARDS:
		_reload_boards()
	if _section == SECTION_LIBRARY and _asset_view != null:
		_asset_view.resume_deferred_refresh()
	elif _section == SECTION_MODULES and _module_view != null:
		_module_view.resume_deferred_refresh()
	_release_incidental_text_focus()
	call_deferred("_focus_section_context")


func _release_incidental_text_focus() -> void:
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return
	var focused: Control = viewport.gui_get_focus_owner()
	if focused != null and focused.is_inside_tree() and (focused is LineEdit or focused is TextEdit):
		focused.release_focus()


func _focus_section_context() -> void:
	if not is_visible_in_tree():
		return
	if (_feed != null and _feed.is_open()) or (_asset_preview != null and _asset_preview.visible) or (_notes_workspace != null and _notes_workspace.visible) or (_spatial_library != null and _spatial_library.is_open()):
		return
	if _section == SECTION_LIBRARY and _asset_view != null:
		_asset_view.focus_context()
	elif _section == SECTION_MODULES and _module_view != null:
		_module_view.focus_context()
	elif _boards_page != null:
		_boards_page.focus_mode = Control.FOCUS_ALL
		_boards_page.grab_focus()


func focus_create_board() -> void:
	_open_create_dialog()


func is_global_interaction_available() -> bool:
	if _resource_rename_controller != null and _resource_rename_controller.is_open():
		return false
	if _feed != null and _feed.is_open():
		return _feed.can_use_global_pie()
	# Resource preview is itself a first-class Pie surface. It stays modal for all
	# ordinary UI input, but Space/Ctrl+Space is allowed through AppRoot.
	if _asset_preview != null and _asset_preview.visible:
		return _asset_preview.can_use_global_pie()
	if _notes_workspace != null and _notes_workspace.visible:
		return _notes_workspace.can_use_global_pie()
	if _resource_graph != null and _resource_graph.is_open():
		return _resource_graph.can_use_global_pie()
	if _spatial_library != null and _spatial_library.is_open():
		return _spatial_library.can_use_global_pie()
	if _module_preview != null and _module_preview.visible:
		return false
	# Settings has its own contextual Pie and therefore remains a valid global
	# interaction surface. Other modal workflows still block the global Pie.
	if (_folder_dialog != null and _folder_dialog.visible) or (_folder_delete_dialog != null and _folder_delete_dialog.visible) or (_move_folder_menu != null and _move_folder_menu.visible):
		return false
	if (_about_dialog != null and _about_dialog.visible) or (_credits_dialog != null and _credits_dialog.visible):
		return false
	if _create_dialog != null and _create_dialog.visible:
		return false
	if _rename_dialog != null and _rename_dialog.visible:
		return false
	if _delete_dialog != null and _delete_dialog.visible:
		return false
	if _board_import_preflight != null and _board_import_preflight.visible:
		return false
	if _board_export_options_dialog != null and _board_export_options_dialog.visible:
		return false
	return true


func build_interaction_context(screen_position: Vector2) -> InteractionContext:
	var context: InteractionContext = InteractionContext.new()
	context.screen_position = screen_position
	if _feed != null and _feed.is_open():
		_populate_resource_identity(context, _feed.get_current_asset_id(), AssetKinds.VIDEO)
		_feed.apply_interaction_context(context)
		return context
	if _asset_preview != null and _asset_preview.visible:
		_populate_resource_identity(context, _asset_preview.get_interaction_asset_id(), _asset_preview.get_interaction_asset_kind())
		context.spatial_origin_active = _spatial_library != null and _spatial_library.is_open()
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
		context.spatial_origin_active = _spatial_library != null and _spatial_library.is_open()
		return context
	if _resource_graph != null and _resource_graph.is_open():
		context.surface = InteractionContext.Surface.RESOURCE_GRAPH
		context.graph_local_scope_active = _resource_graph.is_local_scope_active()
		context.graph_local_hops = _resource_graph.get_local_hops()
		context.cursor_navigation_enabled = _resource_graph.is_cursor_navigation_enabled()
		context.context_history_can_undo = _resource_graph.can_undo()
		context.context_history_can_redo = _resource_graph.can_redo()
		_populate_resource_identity(context, _resource_graph.get_interaction_asset_id())
		return context
	if _spatial_library != null and _spatial_library.is_open():
		context.surface = InteractionContext.Surface.SPATIAL_LIBRARY
		context.cursor_navigation_enabled = _spatial_library.is_cursor_navigation_enabled()
		context.spatial_filter_kind = _spatial_library.get_filter_kind()
		context.spatial_origin_active = true
		context.selected_folder_id = _spatial_library.get_selected_folder_id()
		context.spatial_can_go_up = _spatial_library.can_navigate_folder_up()
		_populate_resource_identity(context, _spatial_library.get_selected_asset_id())
		return context
	if _settings_dialog != null and _settings_dialog.visible:
		context.surface = InteractionContext.Surface.SETTINGS
		context.settings_page = _settings_dialog.get_current_page()
		return context
	match _section:
		SECTION_LIBRARY:
			context.surface = InteractionContext.Surface.HUB_LIBRARY
			if _asset_view != null:
				var selected_id: String = _asset_view.get_selected_asset_id()
				_populate_resource_identity(context, selected_id)
		SECTION_MODULES:
			context.surface = InteractionContext.Surface.HUB_MODULES
			if _module_view != null:
				context.selected_module_id = _module_view.get_selected_module_id()
		_:
			context.surface = InteractionContext.Surface.HUB_BOARDS
			_populate_recent_boards(context)
	return context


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


func _sync_spatial_input_ownership() -> void:
	# Spatial cursor movement is foreground input. A lower surface must never keep
	# sampling pointer position while Settings, Preview, Notes, Graph or the global
	# Pie owns that same pointer. The enabled preference itself is preserved.
	var settings_open: bool = _settings_dialog != null and _settings_dialog.visible
	var feed_open: bool = _feed != null and _feed.is_open()
	var preview_open: bool = _asset_preview != null and _asset_preview.visible
	var notes_open: bool = _notes_workspace != null and _notes_workspace.visible
	var graph_open: bool = _resource_graph != null and _resource_graph.is_open()
	var spatial_open: bool = _spatial_library != null and _spatial_library.is_open()
	var upper_modal_open: bool = _global_spatial_input_suspended or settings_open or feed_open

	var notes_owns_pointer: bool = notes_open and not preview_open and not upper_modal_open
	var graph_owns_pointer: bool = graph_open and not notes_open and not preview_open and not upper_modal_open
	var spatial_owns_pointer: bool = spatial_open and not graph_open and not notes_open and not preview_open and not upper_modal_open
	var library_owns_pointer: bool = _section == SECTION_LIBRARY and not spatial_open and not graph_open and not notes_open and not preview_open and not upper_modal_open

	if _spatial_library != null and spatial_open:
		_spatial_library.set_navigation_suspended(not spatial_owns_pointer)
	if _resource_graph != null and graph_open:
		_resource_graph.set_navigation_suspended(not graph_owns_pointer)
	if _notes_workspace != null:
		_notes_workspace.set_spatial_input_suspended(not notes_owns_pointer)
	if _asset_view != null:
		_asset_view.set_spatial_input_suspended(not library_owns_pointer)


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
	# Notes are mutable logical resources rather than immutable CAS blobs in the
	# interaction language. Do not advertise Copy SHA for them even if storage
	# metadata happens to contain an implementation hash.
	context.selected_resource_hash = "" if context.selected_resource_kind == AssetKinds.NOTE else str(asset.get("hash_sha256", "")).strip_edges().to_lower()


func get_active_resource_preview() -> AssetPreviewOverlay:
	if _asset_preview != null and _asset_preview.visible:
		return _asset_preview
	return null


func _populate_recent_boards(context: InteractionContext) -> void:
	if context == null or settings == null:
		return
	var metadata_by_id: Dictionary = {}
	for metadata: Dictionary in _all_boards:
		var board_id: String = str(metadata.get("id", "")).strip_edges()
		if not board_id.is_empty():
			metadata_by_id[board_id] = metadata

	var added_ids: Dictionary = {}
	for board_id: String in settings.get_recent_board_ids():
		if context.recent_board_ids.size() >= AppSettingsStore.MAX_RECENT_BOARDS:
			break
		if not metadata_by_id.has(board_id) or added_ids.has(board_id):
			continue
		var metadata: Dictionary = metadata_by_id[board_id] as Dictionary
		context.recent_board_ids.append(board_id)
		context.recent_board_names.append(str(metadata.get("name", NotLightL10n.text("hub.board.untitled"))))
		added_ids[board_id] = true

	# v23 only started recording explicit board opens. On an existing installation the
	# persisted recent list can therefore be empty even though the user has years of
	# boards. BoardRepository.list_boards() is already sorted by updated_at_unix, so
	# fill the remaining slots from that durable history. This makes Recent useful on
	# the very first launch after upgrading, not only after five new opens.
	for metadata: Dictionary in _all_boards:
		if context.recent_board_ids.size() >= AppSettingsStore.MAX_RECENT_BOARDS:
			break
		var board_id: String = str(metadata.get("id", "")).strip_edges()
		if board_id.is_empty() or added_ids.has(board_id):
			continue
		context.recent_board_ids.append(board_id)
		context.recent_board_names.append(str(metadata.get("name", NotLightL10n.text("hub.board.untitled"))))
		added_ids[board_id] = true


func action_open_board(board_id: String) -> bool:
	var clean_id: String = board_id.strip_edges()
	if clean_id.is_empty():
		return false
	for metadata: Dictionary in _all_boards:
		if str(metadata.get("id", "")) == clean_id:
			board_open_requested.emit(clean_id)
			return true
	return false


func action_show_section(section: int) -> bool:
	if section < SECTION_BOARDS or section > SECTION_MODULES:
		return false
	_set_section(section)
	return true


func action_create_board() -> bool:
	_open_create_dialog()
	return true


func action_focus_search() -> bool:
	match _section:
		SECTION_LIBRARY:
			if _asset_view == null:
				return false
			_asset_view.focus_search()
		SECTION_MODULES:
			if _module_view == null:
				return false
			_module_view.focus_search()
		_:
			if _search_edit == null:
				return false
			_search_edit.grab_focus()
	return true


func action_open_settings() -> bool:
	if _settings_dialog == null:
		return false
	_settings_dialog.open_dialog(SettingsDialog.PAGE_FEEL)
	return true


func action_show_settings_page(page: int) -> bool:
	return _settings_dialog != null and _settings_dialog.visible and _settings_dialog.action_show_page(page)


func action_close_settings() -> bool:
	return _settings_dialog != null and _settings_dialog.action_close()


func action_import_resource() -> bool:
	if _asset_view == null:
		return false
	_set_section(SECTION_LIBRARY)
	_asset_view.open_import_dialog()
	return true


func action_clear_library_selection() -> bool:
	return _section == SECTION_LIBRARY and _asset_view != null and _asset_view.clear_interaction_selection()


func action_reset_library_filters() -> bool:
	return _section == SECTION_LIBRARY and _asset_view != null and _asset_view.action_reset_filters()


func action_set_library_kind_filter(kind: int) -> bool:
	return _section == SECTION_LIBRARY and _asset_view != null and _asset_view.action_set_kind_filter(kind)


func action_set_library_usage_filter(usage: int) -> bool:
	return _section == SECTION_LIBRARY and _asset_view != null and _asset_view.action_set_usage_filter(usage)


func action_clear_module_selection() -> bool:
	return _section == SECTION_MODULES and _module_view != null and _module_view.clear_interaction_selection()


func action_open_feed() -> bool:
	if _feed == null:
		return false
	_set_section(SECTION_LIBRARY)
	return _feed.open_feed()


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
	return _asset_preview != null and _asset_preview.visible and _asset_preview.action_video_extract_frame()


func action_video_extract_clip() -> bool:
	if _feed != null and _feed.is_open():
		return _feed.action_open_extract_clip()
	return _asset_preview != null and _asset_preview.visible and _asset_preview.action_video_extract_clip()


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


func action_open_spatial_library() -> bool:
	if _spatial_library == null:
		return false
	_set_section(SECTION_LIBRARY)
	return _spatial_library.open_library()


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
	_set_section(SECTION_LIBRARY)
	var selected_id: String = _asset_view.get_selected_asset_id() if _asset_view != null else ""
	var opened: bool = _resource_graph.open_graph(selected_id)
	_sync_spatial_input_ownership()
	return opened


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


func action_preview_resource(asset_id: String) -> bool:
	var clean_id: String = asset_id.strip_edges()
	if clean_id.is_empty() or asset_library == null or asset_library.get_asset(clean_id).is_empty():
		return false
	_set_section(SECTION_LIBRARY)
	_open_asset_preview(clean_id)
	return true


func action_install_module() -> bool:
	if _module_view == null:
		return false
	_set_section(SECTION_MODULES)
	_module_view.open_import_dialog()
	return true


func action_preview_module(module_id: String) -> bool:
	var clean_id: String = module_id.strip_edges().to_lower()
	if clean_id.is_empty() or module_registry == null:
		return false
	if module_registry.get_known_module_info(clean_id).is_empty():
		return false
	_set_section(SECTION_MODULES)
	_open_module_preview(clean_id)
	return true


func show_action_message(localized_message_key: String, values: Dictionary = {}, danger: bool = false) -> void:
	if localized_message_key.is_empty():
		return
	_show_error(NotLightL10n.text(localized_message_key, values), danger)


func _unhandled_key_input(event: InputEvent) -> void:
	if (_about_dialog != null and _about_dialog.visible) or (_credits_dialog != null and _credits_dialog.visible) or (_folder_dialog != null and _folder_dialog.visible) or (_folder_delete_dialog != null and _folder_delete_dialog.visible) or (_move_folder_menu != null and _move_folder_menu.visible):
		return
	if (_asset_preview != null and _asset_preview.visible) or (_notes_workspace != null and _notes_workspace.visible) or (_spatial_library != null and _spatial_library.is_open()) or (_board_export_options_dialog != null and _board_export_options_dialog.visible):
		return
	if event is not InputEventKey:
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused is LineEdit or focused is TextEdit:
		return
	if key_event.keycode == KEY_ESCAPE:
		if _settings_dialog.visible:
			_settings_dialog.close_dialog()
		else:
			_settings_dialog.open_dialog()
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	var background: ColorRect = ColorRect.new()
	background.color = NotLightTheme.semantic_color("background")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var ambient_phrases: HubAmbientPhraseLayer = HubAmbientPhraseLayer.new()
	ambient_phrases.name = "AmbientPhrases"
	add_child(ambient_phrases)

	var outer: MarginContainer = MarginContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.add_theme_constant_override("margin_left", 46)
	outer.add_theme_constant_override("margin_top", 28)
	outer.add_theme_constant_override("margin_right", 46)
	outer.add_theme_constant_override("margin_bottom", 24)
	add_child(outer)
	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 22)
	outer.add_child(root)
	_build_header(root)

	var content_host: Control = Control.new()
	content_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(content_host)
	_build_boards_page(content_host)
	_build_library_page(content_host)
	_build_modules_page(content_host)
	_build_message_panel()


func _build_header(parent: VBoxContainer) -> void:
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	parent.add_child(header)
	var brand: HBoxContainer = HBoxContainer.new()
	brand.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	brand.add_theme_constant_override("separation", 12)
	header.add_child(brand)
	var logo: TextureRect = TextureRect.new()
	logo.texture = load("res://assets/brand/notlight_internal_triad.svg") as Texture2D
	logo.custom_minimum_size = Vector2(46.0, 46.0)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	brand.add_child(logo)
	var brand_copy: VBoxContainer = VBoxContainer.new()
	brand_copy.add_theme_constant_override("separation", 0)
	brand.add_child(brand_copy)
	var title: Label = Label.new()
	NotLightL10n.bind_text(title, "app.name")
	title.theme_type_variation = "TitleLabel"
	brand_copy.add_child(title)
	var subtitle: Label = Label.new()
	NotLightL10n.bind_text(subtitle, "app.subtitle")
	subtitle.theme_type_variation = "CaptionLabel"
	brand_copy.add_child(subtitle)

	var spacer_left: Control = Control.new()
	spacer_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer_left)
	_section_nav = HubSectionNav.new()
	_section_nav.name = "HubSectionNav"
	_section_nav.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_section_nav.section_selected.connect(_set_section)
	header.add_child(_section_nav)

	var spacer_right: Control = Control.new()
	spacer_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer_right)
	var about_button: Button = Button.new()
	NotLightL10n.bind_text(about_button, "about.title")
	NotLightL10n.bind_tooltip(about_button, "hub.about_tooltip")
	about_button.theme_type_variation = "GhostButton"
	about_button.custom_minimum_size = Vector2(112.0, 44.0)
	about_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	about_button.pressed.connect(func() -> void: _about_dialog.open_dialog())
	header.add_child(about_button)
	var credits_button: Button = Button.new()
	NotLightL10n.bind_text(credits_button, "credits.title")
	NotLightL10n.bind_tooltip(credits_button, "hub.credits_tooltip")
	credits_button.theme_type_variation = "GhostButton"
	credits_button.custom_minimum_size = Vector2(124.0, 44.0)
	credits_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	credits_button.pressed.connect(func() -> void: _credits_dialog.open_dialog())
	header.add_child(credits_button)
	var settings_button: Button = Button.new()
	settings_button.icon = load("res://assets/icons/settings.svg") as Texture2D
	NotLightL10n.bind_tooltip(settings_button, "hub.settings_tooltip")
	settings_button.theme_type_variation = "IconButton"
	settings_button.custom_minimum_size = Vector2(44.0, 44.0)
	settings_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	settings_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settings_button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	settings_button.expand_icon = true
	settings_button.add_theme_constant_override("icon_max_width", 20)
	settings_button.pressed.connect(func() -> void: _settings_dialog.open_dialog())
	header.add_child(settings_button)
	var exit_button: Button = Button.new()
	exit_button.icon = load("res://assets/icons/close.svg") as Texture2D
	NotLightL10n.bind_tooltip(exit_button, "hub.exit_tooltip")
	exit_button.theme_type_variation = "IconButton"
	exit_button.custom_minimum_size = Vector2(44.0, 44.0)
	exit_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	exit_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	exit_button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	exit_button.expand_icon = true
	exit_button.add_theme_constant_override("icon_max_width", 18)
	exit_button.pressed.connect(func() -> void: exit_requested.emit())
	header.add_child(exit_button)


func _build_boards_page(parent: Control) -> void:
	_boards_page = VBoxContainer.new()
	_boards_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	(_boards_page as VBoxContainer).add_theme_constant_override("separation", 18)
	parent.add_child(_boards_page)
	var page: VBoxContainer = _boards_page as VBoxContainer
	var intro: HBoxContainer = HBoxContainer.new()
	intro.add_theme_constant_override("separation", 22)
	page.add_child(intro)
	var copy: VBoxContainer = VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_theme_constant_override("separation", 5)
	intro.add_child(copy)
	var heading: Label = Label.new()
	NotLightL10n.bind_text(heading, "hub.boards.title")
	heading.theme_type_variation = "DisplayLabel"
	copy.add_child(heading)
	var description: Label = Label.new()
	NotLightL10n.bind_text(description, "hub.boards.description")
	description.theme_type_variation = "BodyMutedLabel"
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.add_child(description)
	var board_actions: HBoxContainer = HBoxContainer.new()
	board_actions.add_theme_constant_override("separation", 8)
	intro.add_child(board_actions)
	_create_button = Button.new()
	NotLightL10n.bind_text(_create_button, "hub.boards.new")
	_create_button.theme_type_variation = "PrimaryButton"
	_create_button.custom_minimum_size = Vector2(166.0, 44.0)
	_create_button.pressed.connect(_open_create_dialog)
	board_actions.add_child(_create_button)

	_board_import_button = Button.new()
	NotLightL10n.bind_text(_board_import_button, "exchange.board.import")
	_board_import_button.icon = load("res://assets/icons/import.svg") as Texture2D
	NotLightL10n.bind_tooltip(_board_import_button, "exchange.board.import_help")
	_board_import_button.theme_type_variation = "GhostButton"
	_board_import_button.custom_minimum_size = Vector2(138.0, 44.0)
	_board_import_button.pressed.connect(_open_board_import_dialog)
	board_actions.add_child(_board_import_button)

	_search_edit = LineEdit.new()
	NotLightL10n.bind_placeholder_text(_search_edit, "hub.boards.search")
	_search_edit.clear_button_enabled = true
	_search_edit.right_icon = load("res://assets/icons/search.svg") as Texture2D
	_search_edit.custom_minimum_size = Vector2(240.0, 44.0)
	_search_timer = Timer.new()
	_search_timer.one_shot = true
	_search_timer.wait_time = 0.18
	_search_timer.timeout.connect(_reset_board_paging_and_render)
	add_child(_search_timer)
	_search_edit.text_changed.connect(func(_text: String) -> void: _search_timer.start())
	_search_edit.text_submitted.connect(func(_text: String) -> void:
		_search_timer.stop()
		_reset_board_paging_and_render())
	board_actions.add_child(_search_edit)
	var list_header: HBoxContainer = HBoxContainer.new()
	page.add_child(list_header)
	_count_label = Label.new()
	_count_label.theme_type_variation = "SectionLabel"
	_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_header.add_child(_count_label)
	_demo_menu = MenuButton.new()
	_demo_menu.theme_type_variation = &"GhostButton"
	NotLightL10n.bind_text(_demo_menu, "hub.examples.title")
	NotLightL10n.bind_tooltip(_demo_menu, "hub.examples.help")
	_demo_menu.get_popup().id_pressed.connect(_on_demo_selected)
	list_header.add_child(_demo_menu)
	NotLightTheme.style_borderless_window(_demo_menu.get_popup())
	_demo_menu.hide()
	_folder_filter = OptionButton.new()
	_folder_filter.fit_to_longest_item = false
	_folder_filter.custom_minimum_size = Vector2(210, 40)
	_folder_filter.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_folder_filter.theme_type_variation = &"SettingsOptionButton"
	_folder_filter.item_selected.connect(_on_folder_selected)
	list_header.add_child(_folder_filter)
	_folder_menu = MenuButton.new()
	_folder_menu.icon = preload("res://assets/icons/folder.svg")
	_folder_menu.theme_type_variation = &"GhostButton"
	NotLightL10n.bind_text(_folder_menu, "hub.folders.manage")
	_folder_menu.get_popup().about_to_popup.connect(_prepare_folder_menu)
	_folder_menu.get_popup().id_pressed.connect(_on_folder_action)
	list_header.add_child(_folder_menu)
	_favorite_filter = Button.new()
	_favorite_filter.theme_type_variation = &"GhostButton"
	_favorite_filter.toggle_mode = true
	_favorite_filter.icon = preload("res://assets/icons/board_star.svg")
	NotLightL10n.bind_text(_favorite_filter, "hub.favorite.filter")
	_favorite_filter.toggled.connect(func(enabled: bool) -> void:
		_favorites_only = enabled
		_reset_board_paging_and_render())
	list_header.add_child(_favorite_filter)
	_sort_filter = OptionButton.new()
	_sort_filter.theme_type_variation = &"SettingsOptionButton"
	_sort_filter.fit_to_longest_item = false
	_sort_filter.custom_minimum_size = Vector2(190, 40)
	_sort_filter.item_selected.connect(func(index: int) -> void:
		_sort_mode = index
		_reset_board_paging_and_render())
	list_header.add_child(_sort_filter)
	_refresh_sort_filter()
	NotLightTheme.style_borderless_window(_folder_menu.get_popup())
	# The scroll viewport owns all available height; the pager is an overlay,
	# not a row in the VBox that cuts off the board cards.
	var board_viewport: Control = Control.new()
	board_viewport.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_viewport.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_viewport.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(board_viewport)
	var scroll: ScrollContainer = ScrollContainer.new()
	board_viewport.add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_boards_scroll = scroll
	var margin: MarginContainer = MarginContainer.new()
	_boards_scroll_margin = margin
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_bottom", 12)
	scroll.add_child(margin)
	var stack: VBoxContainer = VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", 14)
	margin.add_child(stack)
	_grid = GridContainer.new()
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 18)
	_grid.add_theme_constant_override("v_separation", 18)
	stack.add_child(_grid)
	_boards_pager = PanelContainer.new()
	_boards_pager.theme_type_variation = &"HubPagerPanel"
	_boards_pager.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_boards_pager.mouse_filter = Control.MOUSE_FILTER_STOP
	board_viewport.add_child(_boards_pager)
	_boards_pager.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_boards_pager.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_boards_pager.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_boards_pager.hide()
	board_viewport.resized.connect(_position_boards_pager)
	_boards_pager.minimum_size_changed.connect(_position_boards_pager)
	var pager: HBoxContainer = HBoxContainer.new()
	pager.alignment = BoxContainer.ALIGNMENT_CENTER
	pager.add_theme_constant_override("separation",10)
	_boards_pager.add_child(pager)
	_boards_previous_button = Button.new()
	_boards_previous_button.theme_type_variation = &"HubNavButton"
	_boards_previous_button.text = "‹"
	_boards_previous_button.custom_minimum_size=Vector2(44,38)
	NotLightL10n.bind_tooltip(_boards_previous_button,"hub.folders.previous")
	_boards_previous_button.pressed.connect(_previous_board_page)
	pager.add_child(_boards_previous_button)
	_boards_page_label = Label.new()
	_boards_page_label.theme_type_variation = &"CaptionStrongLabel"
	_boards_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boards_page_label.custom_minimum_size = Vector2(92, 22)
	pager.add_child(_boards_page_label)
	_boards_load_more_button = Button.new()
	_boards_load_more_button.theme_type_variation = &"HubNavButton"
	_boards_load_more_button.text = "›"
	_boards_load_more_button.custom_minimum_size=Vector2(44,38)
	NotLightL10n.bind_tooltip(_boards_load_more_button,"hub.folders.next")
	_boards_load_more_button.pressed.connect(_load_more_boards)
	pager.add_child(_boards_load_more_button)
	_empty_panel = PanelContainer.new()
	_empty_panel.theme_type_variation = "CardPanel"
	_empty_panel.custom_minimum_size = Vector2(0.0, 300.0)
	stack.add_child(_empty_panel)
	_build_empty_state(_empty_panel)


func _build_library_page(parent: Control) -> void:
	_library_page = VBoxContainer.new()
	_library_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	(_library_page as VBoxContainer).add_theme_constant_override("separation", 14)
	parent.add_child(_library_page)
	var page: VBoxContainer = _library_page as VBoxContainer
	var intro: VBoxContainer = VBoxContainer.new()
	intro.add_theme_constant_override("separation", 5)
	page.add_child(intro)
	var heading: Label = Label.new()
	NotLightL10n.bind_text(heading, "library.title")
	heading.theme_type_variation = "DisplayLabel"
	intro.add_child(heading)
	var description: Label = Label.new()
	NotLightL10n.bind_text(description, "library.description")
	description.theme_type_variation = "BodyMutedLabel"
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.add_child(description)
	_asset_view = AssetLibraryView.new()
	_asset_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_asset_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_asset_view.error_requested.connect(_show_error)
	_asset_view.info_requested.connect(_show_info)
	_asset_view.asset_preview_requested.connect(_open_asset_preview)
	_asset_view.notes_graph_requested.connect(_open_notes_graph)
	_asset_view.resource_graph_requested.connect(action_open_resource_graph)
	_asset_view.spatial_requested.connect(action_open_spatial_library)
	_asset_view.feed_requested.connect(action_open_feed)
	page.add_child(_asset_view)


func _build_modules_page(parent: Control) -> void:
	_modules_page = VBoxContainer.new()
	_modules_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	(_modules_page as VBoxContainer).add_theme_constant_override("separation", 14)
	parent.add_child(_modules_page)
	var page: VBoxContainer = _modules_page as VBoxContainer
	var intro: HBoxContainer = HBoxContainer.new()
	intro.add_theme_constant_override("separation", 10)
	page.add_child(intro)
	var text_box: VBoxContainer = VBoxContainer.new()
	text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_box.add_theme_constant_override("separation", 5)
	intro.add_child(text_box)
	var heading: Label = Label.new()
	NotLightL10n.bind_text(heading, "hub.modules.title")
	heading.theme_type_variation = "DisplayLabel"
	text_box.add_child(heading)
	var description: Label = Label.new()
	NotLightL10n.bind_text(description, "hub.modules.description_beta")
	description.theme_type_variation = "BodyMutedLabel"
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_box.add_child(description)
	_module_view = ModuleLibraryView.new()
	_module_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_module_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_module_view.error_requested.connect(_show_error)
	_module_view.info_requested.connect(_show_info)
	_module_view.module_preview_requested.connect(_open_module_preview)
	page.add_child(_module_view)


func _build_empty_state(panel: PanelContainer) -> void:
	var center: CenterContainer = CenterContainer.new()
	panel.add_child(center)
	var content: VBoxContainer = VBoxContainer.new()
	content.custom_minimum_size = Vector2(430.0, 0.0)
	content.add_theme_constant_override("separation", 12)
	center.add_child(content)
	var mark: Label = Label.new()
	mark.text = "＋"
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.add_theme_font_size_override("font_size", 44)
	mark.add_theme_color_override("font_color", NotLightTheme.semantic_color("accent"))
	content.add_child(mark)
	_empty_title = Label.new()
	NotLightL10n.bind_text(_empty_title, "hub.boards.empty_title")
	_empty_title.theme_type_variation = "TitleLabel"
	_empty_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(_empty_title)
	_empty_description = Label.new()
	NotLightL10n.bind_text(_empty_description, "hub.boards.empty_description")
	_empty_description.theme_type_variation = "BodyMutedLabel"
	_empty_description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(_empty_description)
	_empty_create_button = Button.new()
	NotLightL10n.bind_text(_empty_create_button, "hub.boards.create")
	_empty_create_button.theme_type_variation = "PrimaryButton"
	_empty_create_button.custom_minimum_size = Vector2(200.0, 44.0)
	_empty_create_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_empty_create_button.pressed.connect(_open_create_dialog)
	content.add_child(_empty_create_button)
	_empty_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty_reset_button = Button.new()
	_empty_reset_button.theme_type_variation = &"GhostButton"
	_empty_reset_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	NotLightL10n.bind_text(_empty_reset_button, "hub.filters.clear")
	_empty_reset_button.pressed.connect(_clear_board_filters)
	content.add_child(_empty_reset_button)


func _build_resource_rename_controller() -> void:
	_resource_rename_controller = ResourceRenameController.new()
	_resource_rename_controller.error_requested.connect(_show_error)
	add_child(_resource_rename_controller)
	_resource_rename_controller.configure(asset_library, note_repository)


func _build_dialogs() -> void:
	_folder_dialog = NameDialog.new()
	_folder_dialog.submitted.connect(_save_folder_name)
	add_child(_folder_dialog)
	_folder_delete_dialog = ConfirmActionDialog.new()
	_folder_delete_dialog.confirmed.connect(_delete_folder)
	add_child(_folder_delete_dialog)
	_move_folder_menu = PopupMenu.new()
	_move_folder_menu.id_pressed.connect(_move_board_to_folder)
	add_child(_move_folder_menu)
	NotLightTheme.style_borderless_window(_move_folder_menu)
	_create_dialog = NameDialog.new()
	_create_dialog.submitted.connect(_create_board)
	add_child(_create_dialog)
	_rename_dialog = NameDialog.new()
	_rename_dialog.submitted.connect(_rename_board)
	add_child(_rename_dialog)
	_delete_dialog = ConfirmActionDialog.new()
	_delete_dialog.confirmed.connect(_delete_board)
	add_child(_delete_dialog)
	_settings_dialog = SettingsDialog.new()
	add_child(_settings_dialog)
	_about_dialog = ProjectAboutDialog.new()
	add_child(_about_dialog)
	_credits_dialog = CreditsDialog.new()
	add_child(_credits_dialog)
	_board_import_dialog = FileDialog.new()
	_board_import_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_board_import_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_board_import_dialog.use_native_dialog = true
	_board_import_dialog.filters = PackedStringArray(["*.notlight-board;%s;application/octet-stream" % NotLightL10n.text("file_filter.board_package")])
	_board_import_dialog.file_selected.connect(_on_board_package_selected)
	add_child(_board_import_dialog)
	_board_import_preflight = AssetImportPreflightDialog.new()
	_board_import_preflight.board_import_requested.connect(_on_board_import_approved)
	_board_import_preflight.cancel_requested.connect(func() -> void:
		_pending_import_path = ""
		_pending_import_token = ""
		_pending_import_demo = false)
	add_child(_board_import_preflight)
	_board_export_dialog = FileDialog.new()
	_board_export_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_board_export_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_board_export_dialog.use_native_dialog = true
	_board_export_dialog.filters = PackedStringArray(["*.notlight-board;%s;application/octet-stream" % NotLightL10n.text("file_filter.board_package")])
	_board_export_dialog.file_selected.connect(_on_board_export_path_selected)
	add_child(_board_export_dialog)
	_board_export_options_dialog = BoardExportOptionsDialog.new()
	_board_export_options_dialog.submitted.connect(_on_board_export_options_submitted)
	add_child(_board_export_options_dialog)
	_feed = VideoFeedOverlay.new()
	_feed.info_requested.connect(_show_info)
	_feed.error_requested.connect(_show_error)
	add_child(_feed)
	_spatial_library = SpatialResourceLibraryOverlay.new()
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
	add_child(_asset_preview)
	_module_preview = ModulePreviewOverlay.new()
	add_child(_module_preview)
	_notes_workspace = NoteWorkspaceOverlay.new()
	_notes_workspace.closed.connect(_on_notes_workspace_closed)
	_notes_workspace.error_requested.connect(_show_error)
	_notes_workspace.asset_preview_requested.connect(_open_asset_preview)
	_notes_workspace.video_extract_requested.connect(_on_note_video_extract_requested)
	add_child(_notes_workspace)
	_bind_spatial_input_ownership_control(_settings_dialog)
	_bind_spatial_input_ownership_control(_feed)
	_bind_spatial_input_ownership_control(_spatial_library)
	_bind_spatial_input_ownership_control(_resource_graph)
	_bind_spatial_input_ownership_control(_asset_preview)
	_bind_spatial_input_ownership_control(_notes_workspace)
	call_deferred("_sync_spatial_input_ownership")


func _open_module_preview(module_id: String) -> void:
	if _module_preview == null or module_registry == null:
		return
	_module_preview.open_module(module_id)


func _on_note_video_extract_requested(asset_id: String, mode: int, position_seconds: float) -> void:
	if asset_id.is_empty() or _asset_preview == null or video_extract == null or not video_extract.is_available():
		_show_error(NotLightL10n.text("extract.error.unavailable"))
		return
	_open_asset_preview(asset_id)
	if not _asset_preview.visible:
		return
	var extract_mode: VideoExtractEditor.Mode = VideoExtractEditor.Mode.CLIP if mode == int(VideoExtractEditor.Mode.CLIP) else VideoExtractEditor.Mode.FRAME
	_asset_preview.open_video_extract_at(extract_mode, position_seconds, true)


func _open_asset_preview(asset_id: String) -> void:
	var sequence: PackedStringArray = _library_preview_sequence(asset_id)
	if asset_library != null and note_repository != null:
		var asset: Dictionary = asset_library.get_asset(asset_id)
		if int(asset.get("kind", AssetKinds.OTHER)) == AssetKinds.NOTE:
			_notes_workspace.open_note(asset_id)
			return
	if _asset_preview != null:
		if sequence.has(asset_id):
			_asset_preview.open_asset_with_sequence(asset_id, sequence)
		else:
			_asset_preview.open_asset(asset_id)
	call_deferred("_sync_spatial_input_ownership")


func _library_preview_sequence(asset_id: String) -> PackedStringArray:
	if _spatial_library != null and _spatial_library.is_open():
		return _spatial_library.get_preview_sequence_ids()
	if (_resource_graph != null and _resource_graph.is_open()) or (_notes_workspace != null and _notes_workspace.visible):
		return PackedStringArray()
	if _section == SECTION_LIBRARY and _asset_view != null:
		return _asset_view.get_preview_sequence_ids()
	return PackedStringArray()


func _on_asset_preview_closed() -> void:
	_sync_spatial_input_ownership()


func _on_notes_workspace_closed() -> void:
	_sync_spatial_input_ownership()


func _on_resource_graph_closed() -> void:
	_sync_spatial_input_ownership()


func _open_notes_graph() -> void:
	if _notes_workspace != null:
		_notes_workspace.open_graph()


func _build_message_panel() -> void:
	_message_panel = PanelContainer.new()
	_message_panel.theme_type_variation = "FloatingPanel"
	_message_panel.visible = false
	_message_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_message_panel.position = Vector2(-260.0, -76.0)
	_message_panel.custom_minimum_size = Vector2(520.0, 50.0)
	add_child(_message_panel)
	_message_label = Label.new()
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_panel.add_child(_message_label)
	_message_timer = Timer.new()
	_message_timer.one_shot = true
	_message_timer.wait_time = 3.8
	_message_timer.timeout.connect(func() -> void: _message_panel.visible = false)
	add_child(_message_timer)



func _set_section(section: int) -> void:
	_section = clampi(section, SECTION_BOARDS, SECTION_MODULES)
	if _boards_page != null:
		_boards_page.visible = _section == SECTION_BOARDS
	if _library_page != null:
		_library_page.visible = _section == SECTION_LIBRARY
	if _modules_page != null:
		_modules_page.visible = _section == SECTION_MODULES
	if _section_nav != null:
		_section_nav.set_section(_section)
	# Switching sections must not silently enter text-input mode. Keep keyboard
	# ownership on the section surface; Search receives focus only by explicit user
	# intent (click, Ctrl+F in a future mapping, or the Pie Search action).
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null:
		focused.release_focus()
	if _section == SECTION_LIBRARY and _asset_view != null:
		_asset_view.resume_deferred_refresh()
	elif _section == SECTION_MODULES and _module_view != null:
		_module_view.resume_deferred_refresh()
	if _section == SECTION_BOARDS and _boards_refresh_pending:
		_reload_boards()
	_sync_spatial_input_ownership()
	call_deferred("_focus_section_context")


func _on_boards_changed() -> void:
	if not is_visible_in_tree() or _section != SECTION_BOARDS:
		_boards_refresh_pending = true
		return
	_reload_boards()


func _reload_boards() -> void:
	if repository == null:
		return
	_boards_refresh_pending = false
	_all_boards = repository.list_boards()
	_folder_data = repository.get_board_folders()
	_refresh_folder_filter()
	_render_boards()


func _folder_names() -> Dictionary:
	return _folder_data.get("folders", {}) as Dictionary


func _folder_ids() -> Array[String]:
	var names: Dictionary = _folder_names()
	var ids: Array[String] = []
	for id: Variant in names:
		ids.append(str(id))
	ids.sort_custom(func(a: String, b: String) -> bool: return str(names[a]).nocasecmp_to(str(names[b])) < 0)
	return ids


func _board_folder(board_id: String) -> String:
	var membership: Dictionary = _folder_data.get("membership", {}) as Dictionary
	var id: String = str(membership.get(board_id, ""))
	return id if _folder_names().has(id) else ""


func _refresh_folder_filter() -> void:
	if _folder_filter == null:
		return
	if _selected_folder != ALL_FOLDERS and not _selected_folder.is_empty() and not _folder_names().has(_selected_folder):
		_selected_folder = ALL_FOLDERS
	_folder_filter.clear()
	_folder_filter.add_item(NotLightL10n.text("hub.folders.all"))
	_folder_filter.set_item_metadata(0, ALL_FOLDERS)
	_folder_filter.add_item(NotLightL10n.text("hub.folders.unfiled"))
	_folder_filter.set_item_metadata(1, "")
	for id: String in _folder_ids():
		_folder_filter.add_icon_item(preload("res://assets/icons/folder.svg"), str(_folder_names()[id]))
		_folder_filter.set_item_metadata(_folder_filter.item_count - 1, id)
	for index: int in range(_folder_filter.item_count):
		if str(_folder_filter.get_item_metadata(index)) == _selected_folder:
			_folder_filter.select(index)
			break
	_folder_menu.disabled = _folder_data.is_empty()


func _on_folder_selected(index: int) -> void:
	_selected_folder = str(_folder_filter.get_item_metadata(index))
	_reset_board_paging_and_render()


func _prepare_folder_menu() -> void:
	var popup: PopupMenu = _folder_menu.get_popup()
	popup.clear()
	popup.add_item(NotLightL10n.text("hub.folders.new"), 0)
	popup.add_item(NotLightL10n.text("common.rename"), 1)
	popup.add_item(NotLightL10n.text("common.delete"), 2)
	var named: bool = _folder_names().has(_selected_folder)
	popup.set_item_disabled(1, not named)
	popup.set_item_disabled(2, not named)


func _on_folder_action(action: int) -> void:
	_folder_edit_id = _selected_folder if action != 0 else ""
	if action == 2:
		_folder_delete_dialog.open_dialog(NotLightL10n.text("hub.folders.delete_title"), NotLightL10n.text("hub.folders.delete_help"), NotLightL10n.text("common.delete"), true)
	else:
		_folder_dialog.open_dialog(NotLightL10n.text("hub.folders.new" if action == 0 else "common.rename"), NotLightL10n.text("hub.folders.name_help"), str(_folder_names().get(_folder_edit_id, "")), NotLightL10n.text("common.save"))


func _save_folder_name(value: String) -> void:
	if _folder_edit_id.is_empty():
		var id: String = repository.create_board_folder(value)
		if id.is_empty():
			_show_error(NotLightL10n.text("hub.folders.error"))
			return
		_selected_folder = id
	elif not repository.rename_board_folder(_folder_edit_id, value):
		_show_error(NotLightL10n.text("hub.folders.error"))
		return
	_board_page_index = 0
	_reload_boards()


func _delete_folder() -> void:
	if not repository.delete_board_folder(_folder_edit_id):
		_show_error(NotLightL10n.text("hub.folders.error"))
		return
	_selected_folder = ALL_FOLDERS
	_board_page_index = 0
	_reload_boards()


func _open_move_folder_menu(board_id: String) -> void:
	if _folder_data.is_empty():
		_show_error(NotLightL10n.text("hub.folders.error"))
		return
	_move_board_id = board_id
	_move_folder_menu.clear()
	_move_folder_ids = PackedStringArray([""])
	_move_folder_ids.append_array(PackedStringArray(_folder_ids()))
	for index: int in range(_move_folder_ids.size()):
		var id: String = _move_folder_ids[index]
		_move_folder_menu.add_radio_check_item(NotLightL10n.text("hub.folders.unfiled") if id.is_empty() else str(_folder_names()[id]), index)
		_move_folder_menu.set_item_checked(index, id == _board_folder(board_id))
	_move_folder_menu.popup_centered(Vector2i(300, 0))


func _move_board_to_folder(index: int) -> void:
	if index < 0 or index >= _move_folder_ids.size():
		return
	if not repository.move_board_to_folder(_move_board_id, _move_folder_ids[index]):
		_show_error(NotLightL10n.text("hub.folders.error"))
		return
	_reload_boards()


func _assign_created_board_folder(board_id: String, folder_id: String) -> void:
	if not folder_id.is_empty() and folder_id != ALL_FOLDERS:
		if not repository.move_board_to_folder(board_id, folder_id):
			_show_error(NotLightL10n.text("hub.folders.error"))
		_reload_boards()


func _refresh_sort_filter() -> void:
	if _sort_filter == null:
		return
	_sort_filter.clear()
	for key: String in ["hub.sort.updated", "hub.sort.created", "hub.sort.name_asc", "hub.sort.name_desc"]:
		_sort_filter.add_item(NotLightL10n.text(key))
	_sort_filter.select(_sort_mode)


func _is_favorite(board_id: String) -> bool:
	var favorites: Variant = _folder_data.get("favorites", {})
	return bool((favorites as Dictionary).get(board_id, false)) if favorites is Dictionary else false


func _set_favorite(board_id: String, enabled: bool) -> void:
	if not repository.set_board_favorite(board_id, enabled):
		_show_error(NotLightL10n.text("hub.favorite.error"))
		return
	_folder_data = repository.get_board_folders()
	if _favorites_only:
		_render_boards()
	else:
		for child: Node in _grid.get_children():
			if child is BoardCard and str((child as BoardCard).metadata.get("id", "")) == board_id:
				(child as BoardCard).set_favorite(enabled)
				break


func _clear_board_filters() -> void:
	_search_timer.stop()
	_search_edit.text = ""
	_selected_folder = ALL_FOLDERS
	_favorites_only = false
	_favorite_filter.set_pressed_no_signal(false)
	_refresh_folder_filter()
	_reset_board_paging_and_render()


func _sort_boards(left: Dictionary, right: Dictionary) -> bool:
	if _sort_mode == 2 or _sort_mode == 3:
		var order: int = str(left.get("name", "")).naturalnocasecmp_to(str(right.get("name", "")))
		if order != 0:
			return order < 0 if _sort_mode == 2 else order > 0
	else:
		var key: String = "created_at_unix" if _sort_mode == 1 else "updated_at_unix"
		var a: int = int(left.get(key, 0))
		var b: int = int(right.get(key, 0))
		if a != b:
			return a > b
	return str(left.get("id", "")) < str(right.get("id", ""))


func _board_page_size() -> int:
	# A hard cap prevents "show more" from accumulating hundreds of live Controls.
	return BOARD_PAGE_SIZE


func _render_boards() -> void:
	if repository == null or _grid == null:
		return
	for child: Node in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	var query: String = _search_edit.text.strip_edges().to_lower()
	var matching: Array[Dictionary] = []
	for board_metadata: Dictionary in _all_boards:
		if _favorites_only and not _is_favorite(str(board_metadata.get("id", ""))):
			continue
		var folder_id: String = _board_folder(str(board_metadata.get("id", "")))
		if _selected_folder != ALL_FOLDERS and folder_id != _selected_folder:
			continue
		if not query.is_empty() and not str(board_metadata.get("name", "")).to_lower().contains(query):
			continue
		matching.append(board_metadata)
	matching.sort_custom(_sort_boards)
	var total_matching: int = matching.size()
	var page_size: int = _board_page_size()
	var page_count: int = maxi(1, ceili(float(total_matching) / float(page_size)))
	_board_page_index = clampi(_board_page_index, 0, page_count - 1)
	var first: int = _board_page_index * page_size
	for index: int in range(first, mini(first + page_size, total_matching)):
		var card: BoardCard = BoardCard.new()
		card.open_requested.connect(func(board_id: String) -> void: board_open_requested.emit(board_id))
		card.rename_requested.connect(_open_rename_dialog)
		card.duplicate_requested.connect(_duplicate_board)
		card.export_requested.connect(_open_board_export_dialog)
		card.delete_requested.connect(_open_delete_dialog)
		card.move_folder_requested.connect(_open_move_folder_menu)
		_grid.add_child(card)
		card.configure(matching[index])
		card.set_favorite(_is_favorite(str(matching[index].get("id", ""))))
		card.favorite_requested.connect(_set_favorite)
		card.set_folder_name(str(_folder_names().get(_board_folder(str(matching[index].get("id", ""))), "")))
	_count_label.text = NotLightL10n.text("hub.boards.count" if query.is_empty() else "hub.boards.found", {"count": total_matching})
	_boards_previous_button.disabled = _board_page_index == 0
	_boards_load_more_button.disabled = _board_page_index + 1 >= page_count
	_boards_page_label.text = "%d / %d" % [_board_page_index + 1, page_count]
	_boards_page_label.tooltip_text = NotLightL10n.text("hub.pager.page",{"page":_board_page_index+1,"total":page_count})
	_boards_pager.visible = page_count > 1
	_position_boards_pager()
	var show_empty: bool = total_matching == 0
	_empty_panel.visible = show_empty
	_grid.visible = not show_empty
	if show_empty:
		_empty_reset_button.visible = _favorites_only or not query.is_empty() or _selected_folder != ALL_FOLDERS
		if _favorites_only and query.is_empty():
			NotLightL10n.bind_text(_empty_title, "hub.favorite.empty")
			NotLightL10n.bind_text(_empty_description, "hub.favorite.empty_help")
			_empty_create_button.visible = false
		elif query.is_empty():
			NotLightL10n.bind_text(_empty_title, "hub.boards.empty_title" if _all_boards.is_empty() else "hub.folders.empty")
			NotLightL10n.bind_text(_empty_description, "hub.boards.empty_description" if _all_boards.is_empty() else "hub.folders.empty_help")
			_empty_create_button.visible = true
		else:
			NotLightL10n.bind_text(_empty_title, "common.nothing_found")
			NotLightL10n.bind_text(_empty_description, "hub.boards.search_empty")
			_empty_create_button.visible = false
	_update_grid_columns()


func _position_boards_pager() -> void:
	if not is_instance_valid(_boards_pager) or not is_instance_valid(_boards_scroll_margin):
		return
	var extent: Vector2 = _boards_pager.get_combined_minimum_size()
	# Padding is scrollable: the last card can move clear of the overlay.
	# Outside the actual pill the viewport stays fully visible and clickable.
	var bottom_gap: float = 12.0
	_boards_pager.offset_left = -extent.x * 0.5
	_boards_pager.offset_right = extent.x * 0.5
	_boards_pager.offset_top = -extent.y - bottom_gap
	_boards_pager.offset_bottom = -bottom_gap
	_boards_scroll_margin.add_theme_constant_override("margin_bottom", ceili(extent.y + bottom_gap * 2.0) if _boards_pager.visible else 12)


func _reset_board_paging_and_render() -> void:
	_board_page_index = 0
	if not is_visible_in_tree() or _section != SECTION_BOARDS:
		_boards_refresh_pending = true
		return
	_render_boards()
	_boards_scroll.scroll_vertical = 0


func _load_more_boards() -> void:
	_board_page_index += 1
	_render_boards()
	_boards_scroll.scroll_vertical = 0


func _previous_board_page() -> void:
	_board_page_index -= 1
	_render_boards()
	_boards_scroll.scroll_vertical = 0


func _update_grid_columns() -> void:
	if _grid == null:
		return
	var available: float = maxf(320.0, size.x - 104.0)
	_grid.columns = clampi(int(floor((available + 18.0) / 338.0)), 1, 6)


func _open_board_import_dialog() -> void:
	if portable_packages == null:
		_show_error(NotLightL10n.text("exchange.error.unavailable"))
		return
	_board_import_dialog.title = NotLightL10n.text("exchange.board.import_title")
	_board_import_dialog.popup_centered_ratio(0.72)


func _refresh_demo_menu() -> void:
	if _demo_menu == null:
		return
	_demo_paths.clear()
	var popup: PopupMenu = _demo_menu.get_popup()
	popup.clear()
	# Only the dedicated release directory is scanned. Existing developer/test
	# examples are deliberately not shipped as user-facing templates.
	if portable_packages != null and DirAccess.dir_exists_absolute(DEMO_BOARD_DIR):
		var names: PackedStringArray = DirAccess.get_files_at(DEMO_BOARD_DIR)
		names.sort()
		for filename: String in names:
			if filename.get_extension().to_lower() != "notlight-board":
				continue
			var path: String = DEMO_BOARD_DIR.path_join(filename)
			if not FileAccess.file_exists(path):
				continue
			popup.add_item(filename.get_basename().replace("_", " "), _demo_paths.size())
			_demo_paths.append(path)
	_demo_menu.visible = not _demo_paths.is_empty()


func _on_demo_selected(id: int) -> void:
	if id >= 0 and id < _demo_paths.size():
		_begin_board_import(_demo_paths[id], true)


func _on_board_package_selected(path: String) -> void:
	_begin_board_import(path, false)


func _begin_board_import(path: String, is_demo: bool) -> void:
	_pending_import_path = ""
	_pending_import_token = ""
	_pending_import_demo = false
	if portable_packages == null:
		return
	var plan: Dictionary = portable_packages.get_board_import_plan(path)
	if not bool(plan.get("ok", false)):
		_show_error(str(plan.get("error", portable_packages.get_last_error())))
		return
	_pending_import_path = path
	_pending_import_demo = is_demo
	_pending_import_token = str(plan.get("manifest_token", ""))
	if not (plan.get("assets", []) as Array).is_empty():
		_board_import_preflight.open_board_plan(plan)
		return
	_on_board_import_approved(PackedStringArray(), false)


func _on_board_import_approved(ids: PackedStringArray, board_only: bool) -> void:
	if portable_packages == null or _pending_import_path.is_empty(): return
	var path: String = _pending_import_path
	var is_demo: bool = _pending_import_demo
	var token: String = _pending_import_token
	_pending_import_path = ""
	_pending_import_token = ""
	_pending_import_demo = false
	var result: Dictionary = portable_packages.import_board(path, ids, token, board_only)
	if not bool(result.get("ok", false)):
		_show_error(str(result.get("error", portable_packages.get_last_error())))
		return
	_assign_created_board_folder(str(result.get("board_id", "")), _selected_folder)
	var message: String = NotLightL10n.text("exchange.board.import_done", {
		"name": str(result.get("board_name", NotLightL10n.text("hub.board.untitled"))),
		"added": int(result.get("assets_added", 0)),
		"reused": int(result.get("assets_reused", 0)),
	})
	if int(result.get("assets_omitted", 0)) > 0:
		message += " · " + NotLightL10n.text("exchange.board.import_omitted_count", {"count": int(result["assets_omitted"])})
	_show_error(message, false)
	if is_demo:
		var board_id: String = str(result.get("board_id", ""))
		if not board_id.is_empty():
			board_open_requested.emit(board_id)


func _open_board_export_dialog(board_id: String, board_name: String) -> void:
	if portable_packages == null:
		_show_error(NotLightL10n.text("exchange.error.unavailable"))
		return
	var plan: Dictionary = portable_packages.get_board_export_plan(board_id)
	if not bool(plan.get("ok", false)):
		_show_error(str(plan.get("error", portable_packages.get_last_error())))
		return
	_pending_export_board_id = board_id
	_pending_export_board_name = board_name
	_pending_export_options = {}
	_board_export_options_dialog.open_dialog(board_name, plan)


func _on_board_export_options_submitted(options: Dictionary) -> void:
	if portable_packages == null or _pending_export_board_id.is_empty():
		return
	_pending_export_options = options.duplicate(true)
	_board_export_dialog.title = NotLightL10n.text("exchange.board.export_title")
	_board_export_dialog.current_file = "%s.notlight-board" % _safe_export_filename(_pending_export_board_name, "board")
	_board_export_dialog.popup_centered_ratio(0.72)


func _on_board_export_path_selected(path: String) -> void:
	if portable_packages == null or _pending_export_board_id.is_empty():
		return
	var destination: String = _ensure_extension(path, NotLightPortablePackageFormat.BOARD_EXTENSION)
	var result: Dictionary = portable_packages.export_board_profile(_pending_export_board_id, destination, _pending_export_options)
	_pending_export_board_id = ""
	_pending_export_board_name = ""
	_pending_export_options = {}
	if not bool(result.get("ok", false)):
		_show_error(str(result.get("error", portable_packages.get_last_error())))
		return
	_show_error(NotLightL10n.text("exchange.board.export_done_profile", {
		"name": str(result.get("board_name", "")),
		"embedded": int(result.get("embedded_asset_count", 0)),
		"external": int(result.get("external_asset_count", 0)),
	}), false)


func _safe_export_filename(value: String, fallback: String) -> String:
	var clean: String = value.strip_edges()
	var result: String = ""
	const FORBIDDEN: String = "\\/:*?\"<>|"
	for index: int in range(clean.length()):
		var character: String = clean.substr(index, 1)
		if FORBIDDEN.contains(character) or character.unicode_at(0) < 32:
			result += "_"
		else:
			result += character
	result = result.strip_edges().trim_suffix(".")
	return result.left(96) if not result.is_empty() else fallback


func _ensure_extension(path: String, extension: String) -> String:
	var suffix: String = ".%s" % extension.strip_edges().trim_prefix(".")
	return path if path.to_lower().ends_with(suffix.to_lower()) else path + suffix


func _open_create_dialog() -> void:
	_create_dialog.open_dialog(NotLightL10n.text("hub.board.create_title"), NotLightL10n.text("hub.board.create_help"), "", NotLightL10n.text("common.create"))


func _create_board(board_name: String) -> void:
	if repository == null:
		return
	var metadata: Dictionary = repository.create_board(board_name)
	if metadata.is_empty():
		_show_error(repository.get_last_error())
		return
	_assign_created_board_folder(str(metadata.get("id", "")), _selected_folder)
	board_open_requested.emit(str(metadata.get("id", "")))


func _duplicate_board(board_id: String, current_name: String) -> void:
	if repository == null:
		return
	var copy_name: String = NotLightL10n.text("hub.board.copy_name", {"name": current_name})
	var result: Dictionary = repository.duplicate_board(board_id, copy_name)
	if result.is_empty():
		_show_error(repository.get_last_error())
		return
	_assign_created_board_folder(str(result.get("id", "")), _board_folder(board_id))
	_show_info(NotLightL10n.text("hub.board.duplicate_done", {"name": str(result.get("name", copy_name))}))


func _open_rename_dialog(board_id: String, current_name: String) -> void:
	_pending_board_id = board_id
	_rename_dialog.open_dialog(NotLightL10n.text("hub.board.rename_title"), NotLightL10n.text("hub.board.rename_help"), current_name, NotLightL10n.text("common.save"))


func _rename_board(clean_name: String) -> void:
	if repository == null:
		return
	var result: Dictionary = repository.rename_board(_pending_board_id, clean_name)
	if result.is_empty():
		_show_error(repository.get_last_error())


func _open_delete_dialog(board_id: String, current_name: String) -> void:
	_pending_board_id = board_id
	_delete_dialog.open_dialog(NotLightL10n.text("hub.board.delete_title"), NotLightL10n.text("hub.board.delete_help", {"name": current_name}), NotLightL10n.text("common.delete"), true)


func _delete_board() -> void:
	if repository != null and not repository.delete_board(_pending_board_id):
		_show_error(repository.get_last_error())


func _on_files_dropped(files: PackedStringArray) -> void:
	# AppRoot retains HubScreen while a board is active. Global window drops must
	# belong only to the visible screen.
	if not is_visible_in_tree() or _section != SECTION_MODULES or _module_view == null:
		return
	if _module_view.handle_external_files(files):
		get_viewport().set_input_as_handled()


func _on_locale_changed(_locale: String) -> void:
	NotLightL10n.refresh_tree(self)
	_refresh_sort_filter()
	_refresh_folder_filter()
	if is_visible_in_tree() and _section == SECTION_BOARDS:
		_render_boards()
	else:
		_boards_refresh_pending = true


func _show_info(message: String) -> void:
	_show_error(message, false)


func _show_error(message: String, danger: bool = true) -> void:
	if message.is_empty() or _message_panel == null:
		return
	_message_label.text = message
	_message_label.add_theme_color_override(
		"font_color",
		NotLightTheme.semantic_color("danger") if danger else NotLightTheme.semantic_color("text")
	)
	_message_panel.visible = true
	_message_timer.start()
