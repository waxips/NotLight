# SPDX-License-Identifier: GPL-3.0-or-later
class_name ResourceGraphOverlay
extends Control

signal closed
signal asset_preview_requested(asset_id: String)
signal error_requested(message: String)

const THUMBNAIL_POLL_INTERVAL_SECONDS: float = 0.16
const THUMBNAIL_REQUESTS_PER_TICK: int = 2
const THUMBNAIL_VISIBLE_BUDGET: int = 96
const IMAGE_THUMBNAIL_EXTENT: float = 192.0

var _asset_library: AssetLibraryService
var _settings: AppSettingsStore
var _image_cache: ImageAssetCache
var _video_media: VideoMediaService
var _audio_media: AudioMediaService
var _pdf_media: PdfMediaService
var _canvas: NotesGraphCanvas
var _selected_asset_id: String = ""
var _hovered_asset_id: String = ""
var _title_label: Label
var _stats_label: Label
var _selection_label: Label
var _cursor_button: Button
var _link_button: Button
var _thumbnail_button: Button
var _previous_focus: Control
var _navigation_suspended: bool = false
var _thumbnail_poll_elapsed: float = 0.0
var _thumbnail_requested: Dictionary = {}
var _history: InteractionCommandHistory = InteractionCommandHistory.new()
var _history_controller: ContextualHistoryController
var _local_mode: bool = false
var _local_center_id: String = ""
var _local_hops: int = 2


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	visible = false
	z_as_relative = false
	z_index = 1850
	_build_ui()
	_history_controller = ContextualHistoryController.new()
	_history_controller.configure(_history)
	_history_controller.history_action_applied.connect(func() -> void: _refresh_graph(true))
	add_child(_history_controller)
	NotLightL10n.connect_locale_changed(_on_locale_changed)
	set_process(false)


func _exit_tree() -> void:
	NotLightL10n.disconnect_locale_changed(_on_locale_changed)
	_disconnect_media_signals()


func configure(
	asset_library: AssetLibraryService,
	settings: AppSettingsStore = null,
	image_cache: ImageAssetCache = null,
	video_media: VideoMediaService = null,
	audio_media: AudioMediaService = null,
	pdf_media: PdfMediaService = null
) -> void:
	_disconnect_library_signals()
	_disconnect_media_signals()
	_asset_library = asset_library
	_settings = settings
	_image_cache = image_cache
	_video_media = video_media
	_audio_media = audio_media
	_pdf_media = pdf_media
	_thumbnail_requested.clear()
	if _canvas != null:
		_canvas.configure_cursor_navigation_settings(_settings)
	_connect_library_signals()
	_connect_media_signals()
	_refresh_graph(false)


func open_graph(focus_asset_id: String = "") -> bool:
	if _asset_library == null or not _asset_library.is_available():
		return false
	_previous_focus = get_viewport().gui_get_focus_owner()
	visible = true
	_navigation_suspended = false
	_hovered_asset_id = ""
	_thumbnail_poll_elapsed = THUMBNAIL_POLL_INTERVAL_SECONDS
	_canvas.set_interaction_suspended(false)
	set_process_input(true)
	_update_processing_state()
	_selected_asset_id = focus_asset_id.strip_edges()
	_refresh_graph(true)
	if not _selected_asset_id.is_empty():
		_canvas.focus_note(_selected_asset_id, false)
	grab_focus()
	return true


func close_graph() -> void:
	if not visible:
		return
	visible = false
	set_process_input(false)
	set_process(false)
	_navigation_suspended = false
	_hovered_asset_id = ""
	_canvas.set_interaction_suspended(false)
	_canvas.set_cursor_navigation_enabled(false)
	_canvas.set_link_mode_enabled(false)
	if _previous_focus != null and is_instance_valid(_previous_focus) and _previous_focus.is_inside_tree() and _previous_focus.is_visible_in_tree():
		_previous_focus.grab_focus()
	_previous_focus = null
	closed.emit()


func is_open() -> bool:
	return visible


func can_use_global_pie() -> bool:
	return visible and not _navigation_suspended and (_history_controller == null or not _history_controller.is_busy()) and (_canvas == null or (not _canvas.is_link_mode_enabled() and not _canvas.is_value_gesture_active()))


func set_navigation_suspended(suspended: bool) -> void:
	_navigation_suspended = suspended
	if _canvas != null:
		_canvas.set_interaction_suspended(suspended)
	set_process_input(visible and not suspended)
	_update_processing_state()


func get_selected_asset_id() -> String:
	return _selected_asset_id


func get_interaction_asset_id() -> String:
	if _canvas == null:
		return _selected_asset_id
	var interaction_id: String = _canvas.get_interaction_node_id().strip_edges()
	return interaction_id if not interaction_id.is_empty() else _selected_asset_id


func is_cursor_navigation_enabled() -> bool:
	return _canvas != null and _canvas.is_cursor_navigation_enabled()


func is_link_mode_enabled() -> bool:
	return _canvas != null and _canvas.is_link_mode_enabled()


func is_thumbnail_mode_enabled() -> bool:
	return _canvas != null and _canvas.is_thumbnail_mode_enabled()


func action_toggle_cursor_navigation() -> bool:
	if _canvas == null:
		return false
	_canvas.toggle_cursor_navigation()
	_refresh_cursor_button()
	return true


func action_adjust_zoom() -> bool:
	return _canvas != null and visible and _canvas.action_adjust_zoom()


func action_toggle_link_mode() -> bool:
	if _canvas == null:
		return false
	if _canvas.is_link_mode_enabled():
		_canvas.set_link_mode_enabled(false)
	else:
		var source_id: String = get_interaction_asset_id()
		if source_id.is_empty() or not _canvas.start_link_from_node(source_id):
			_canvas.set_link_mode_enabled(true)
	_canvas.grab_focus()
	_refresh_link_button()
	return true


func can_undo() -> bool:
	return _history.can_undo()


func can_redo() -> bool:
	return _history.can_redo()


func is_local_scope_active() -> bool:
	return visible and _local_mode


func get_local_hops() -> int:
	return _local_hops if _local_mode else 0


func action_undo() -> bool:
	return _history.undo()


func action_redo() -> bool:
	return _history.redo()


func action_scope_global() -> bool:
	if _canvas == null or not visible:
		return false
	_local_mode = false
	_local_center_id = ""
	_refresh_graph(true)
	return true


func action_scope_local(hops: int = -1) -> bool:
	if _canvas == null or not visible:
		return false
	var center_id: String = get_interaction_asset_id()
	if center_id.is_empty():
		return false
	_local_mode = true
	_local_center_id = center_id
	if hops > 0:
		_local_hops = clampi(hops, 1, 3)
	_refresh_graph(true)
	_canvas.focus_note(center_id, true)
	return true


func action_set_local_hops(hops: int) -> bool:
	_local_hops = clampi(hops, 1, 3)
	return action_scope_local(_local_hops)


func action_toggle_thumbnails() -> bool:
	if _canvas == null:
		return false
	_canvas.set_thumbnail_mode_enabled(not _canvas.is_thumbnail_mode_enabled())
	if not _canvas.is_thumbnail_mode_enabled():
		_canvas.clear_node_thumbnails()
	else:
		_thumbnail_poll_elapsed = THUMBNAIL_POLL_INTERVAL_SECONDS
	_refresh_thumbnail_button()
	_update_processing_state()
	return true


func action_fit_all() -> bool:
	if _canvas == null or not visible:
		return false
	_canvas.fit_all()
	return true


func action_focus_selected() -> bool:
	if _canvas == null or not visible:
		return false
	var asset_id: String = get_interaction_asset_id()
	if asset_id.is_empty():
		return false
	_selected_asset_id = asset_id
	_canvas.focus_note(asset_id, true)
	_refresh_labels()
	return true


func action_reset_layout() -> bool:
	if _canvas == null or not visible:
		return false
	_canvas.reset_layout(true)
	return true


func action_close() -> bool:
	if not visible:
		return false
	close_graph()
	return true


func action_preview_selected() -> bool:
	var asset_id: String = get_interaction_asset_id()
	if asset_id.is_empty() or _asset_library == null or _asset_library.get_asset(asset_id).is_empty():
		return false
	_selected_asset_id = asset_id
	asset_preview_requested.emit(asset_id)
	return true


func _input(event: InputEvent) -> void:
	if not visible or _navigation_suspended:
		return
	if _history_controller != null and _history_controller.handle_input(event, true):
		get_viewport().set_input_as_handled()
		return
	if event is not InputEventKey:
		return
	var key: InputEventKey = event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.keycode == KEY_ESCAPE:
		if _canvas != null and _canvas.is_link_mode_enabled():
			_canvas.set_link_mode_enabled(false)
			_refresh_link_button()
		else:
			close_graph()
		get_viewport().set_input_as_handled()
	elif key.keycode == KEY_C and not key.ctrl_pressed and not key.meta_pressed and not key.alt_pressed:
		action_toggle_cursor_navigation()
		get_viewport().set_input_as_handled()
	elif key.keycode == KEY_L and not key.ctrl_pressed and not key.meta_pressed and not key.alt_pressed:
		action_toggle_link_mode()
		get_viewport().set_input_as_handled()
	elif key.keycode == KEY_T and not key.ctrl_pressed and not key.meta_pressed and not key.alt_pressed:
		action_toggle_thumbnails()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible or _navigation_suspended or _canvas == null or not _canvas.is_thumbnail_mode_enabled():
		return
	_thumbnail_poll_elapsed += minf(maxf(delta, 0.0), 0.1)
	if _thumbnail_poll_elapsed < THUMBNAIL_POLL_INTERVAL_SECONDS:
		return
	_thumbnail_poll_elapsed = 0.0
	_materialize_visible_thumbnails()


func _build_ui() -> void:
	var background: PanelContainer = PanelContainer.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.theme_type_variation = "CardPanel"
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	_canvas = NotesGraphCanvas.new()
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.set_text_namespace("resource_graph")
	_canvas.node_open_requested.connect(_on_node_open_requested)
	_canvas.node_selection_changed.connect(_on_node_selection_changed)
	_canvas.node_hover_changed.connect(_on_node_hover_changed)
	_canvas.node_position_changed.connect(_on_node_position_changed)
	_canvas.layout_positions_changed.connect(_on_layout_positions_changed)
	_canvas.edge_create_requested.connect(_on_edge_create_requested)
	_canvas.edge_remove_requested.connect(_on_edge_remove_requested)
	_canvas.cursor_navigation_changed.connect(func(_enabled: bool) -> void: _refresh_cursor_button())
	_canvas.link_mode_changed.connect(func(_enabled: bool) -> void: _refresh_link_button())
	add_child(_canvas)

	var top_panel: PanelContainer = PanelContainer.new()
	top_panel.theme_type_variation = "FloatingPanel"
	top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_panel.offset_left = 18.0
	top_panel.offset_top = 16.0
	top_panel.offset_right = -18.0
	top_panel.offset_bottom = 76.0
	top_panel.z_index = 20
	add_child(top_panel)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	top_panel.add_child(row)
	_title_label = Label.new()
	NotLightL10n.bind_text(_title_label, "resource_graph.title")
	_title_label.theme_type_variation = "TitleLabel"
	row.add_child(_title_label)
	_stats_label = Label.new()
	_stats_label.theme_type_variation = "BodyMutedLabel"
	row.add_child(_stats_label)
	_selection_label = Label.new()
	_selection_label.theme_type_variation = "CaptionStrongLabel"
	_selection_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_selection_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_selection_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_selection_label)
	_cursor_button = Button.new()
	_cursor_button.theme_type_variation = "GhostButton"
	_cursor_button.focus_mode = Control.FOCUS_NONE
	_cursor_button.pressed.connect(action_toggle_cursor_navigation)
	row.add_child(_cursor_button)
	_link_button = Button.new()
	_link_button.theme_type_variation = "GhostButton"
	_link_button.focus_mode = Control.FOCUS_NONE
	_link_button.pressed.connect(action_toggle_link_mode)
	row.add_child(_link_button)
	_thumbnail_button = Button.new()
	_thumbnail_button.theme_type_variation = "GhostButton"
	_thumbnail_button.focus_mode = Control.FOCUS_NONE
	_thumbnail_button.pressed.connect(action_toggle_thumbnails)
	row.add_child(_thumbnail_button)
	var fit_button: Button = Button.new()
	NotLightL10n.bind_text(fit_button, "resource_graph.fit")
	fit_button.theme_type_variation = "GhostButton"
	fit_button.focus_mode = Control.FOCUS_NONE
	fit_button.pressed.connect(action_fit_all)
	row.add_child(fit_button)
	var reset_button: Button = Button.new()
	NotLightL10n.bind_text(reset_button, "resource_graph.reset")
	reset_button.theme_type_variation = "GhostButton"
	reset_button.focus_mode = Control.FOCUS_NONE
	reset_button.pressed.connect(action_reset_layout)
	row.add_child(reset_button)
	var close_button: Button = Button.new()
	NotLightL10n.bind_text(close_button, "common.close")
	close_button.theme_type_variation = "GhostButton"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(close_graph)
	row.add_child(close_button)
	_refresh_cursor_button()
	_refresh_link_button()
	_refresh_thumbnail_button()
	_refresh_labels()


func _refresh_graph(preserve_positions: bool) -> void:
	if _canvas == null:
		return
	var snapshot: Dictionary = {"nodes": [], "edges": [], "positions": {}, "truncated": false}
	if _asset_library != null:
		if _local_mode and not _local_center_id.is_empty():
			if _asset_library.get_asset(_local_center_id).is_empty():
				_local_mode = false
				_local_center_id = ""
				snapshot = _asset_library.resource_relation_snapshot()
			else:
				snapshot = _asset_library.resource_relation_snapshot_local(_local_center_id, _local_hops)
		else:
			snapshot = _asset_library.resource_relation_snapshot()
	_canvas.set_external_snapshot(snapshot, preserve_positions)
	if not _selected_asset_id.is_empty() and (_asset_library == null or _asset_library.get_asset(_selected_asset_id).is_empty()):
		_selected_asset_id = ""
	if not _hovered_asset_id.is_empty() and (_asset_library == null or _asset_library.get_asset(_hovered_asset_id).is_empty()):
		_hovered_asset_id = ""
	_thumbnail_requested.clear()
	if _canvas.is_thumbnail_mode_enabled():
		_thumbnail_poll_elapsed = THUMBNAIL_POLL_INTERVAL_SECONDS
	_refresh_labels()


func _refresh_labels() -> void:
	if _canvas != null and _stats_label != null:
		var summary: Dictionary = _canvas.get_graph_summary()
		_stats_label.text = NotLightL10n.text("resource_graph.stats", {
			"nodes": int(summary.get("nodes", 0)),
			"edges": int(summary.get("edges", 0)),
		})
	if _selection_label == null:
		return
	var interaction_id: String = get_interaction_asset_id()
	if interaction_id.is_empty() or _asset_library == null:
		_selection_label.text = NotLightL10n.text("resource_graph.selection.none")
		return
	var asset: Dictionary = _asset_library.get_asset(interaction_id)
	_selection_label.text = str(asset.get("display_name", asset.get("original_name", interaction_id))) if not asset.is_empty() else NotLightL10n.text("resource_graph.selection.none")


func _refresh_cursor_button() -> void:
	if _cursor_button == null or _canvas == null:
		return
	_cursor_button.text = NotLightL10n.text("spatial_navigation.freeze") if _canvas.is_cursor_navigation_enabled() else NotLightL10n.text("spatial_navigation.enable")
	_cursor_button.tooltip_text = NotLightL10n.text("spatial_navigation.graph_help")


func _refresh_link_button() -> void:
	if _link_button == null or _canvas == null:
		return
	_link_button.text = NotLightL10n.text("resource_graph.link_mode.disable") if _canvas.is_link_mode_enabled() else NotLightL10n.text("resource_graph.link_mode.enable")
	_link_button.tooltip_text = NotLightL10n.text("resource_graph.link_mode.help")


func _refresh_thumbnail_button() -> void:
	if _thumbnail_button == null or _canvas == null:
		return
	_thumbnail_button.text = NotLightL10n.text("resource_graph.thumbnails.disable") if _canvas.is_thumbnail_mode_enabled() else NotLightL10n.text("resource_graph.thumbnails.enable")
	_thumbnail_button.tooltip_text = NotLightL10n.text("resource_graph.thumbnails.help")


func _materialize_visible_thumbnails() -> void:
	if _asset_library == null or _canvas == null or not _canvas.is_thumbnail_mode_enabled():
		return
	var visible_ids: PackedStringArray = _canvas.visible_node_ids(THUMBNAIL_VISIBLE_BUDGET)
	var issued: int = 0
	for asset_id: String in visible_ids:
		if issued >= THUMBNAIL_REQUESTS_PER_TICK:
			break
		var asset: Dictionary = _asset_library.get_asset(asset_id)
		if asset.is_empty():
			continue
		var kind: int = int(asset.get("kind", AssetKinds.OTHER))
		if kind == AssetKinds.NOTE:
			continue
		var texture: Texture2D = _thumbnail_for_asset(asset_id, kind, not _thumbnail_requested.has(asset_id))
		if texture != null:
			_canvas.set_node_thumbnail(asset_id, texture)
			_thumbnail_requested[asset_id] = true
			continue
		if not _thumbnail_requested.has(asset_id):
			_thumbnail_requested[asset_id] = true
			issued += 1


func _thumbnail_for_asset(asset_id: String, kind: int, allow_request: bool) -> Texture2D:
	match kind:
		AssetKinds.IMAGE:
			return _image_cache.request_texture(asset_id, IMAGE_THUMBNAIL_EXTENT) if _image_cache != null and allow_request else null
		AssetKinds.VIDEO:
			# VideoMediaService.get_thumbnail() may synchronously invoke FFmpeg when the
			# poster does not exist yet. A spatial graph must never introduce that
			# blocking work into its frame loop. Use already materialized posters here;
			# the normal video surfaces can still generate them through the existing
			# media pipeline, after which thumbnail_ready refreshes this node.
			if _video_media != null and allow_request and FileAccess.file_exists(_video_media.thumbnail_path(asset_id)):
				return _video_media.get_thumbnail(asset_id)
			return null
		AssetKinds.AUDIO:
			return _audio_media.get_waveform(asset_id, allow_request) if _audio_media != null else null
		AssetKinds.PDF:
			return _pdf_media.request_thumbnail(asset_id) if _pdf_media != null and allow_request else null
	return null


func _refresh_thumbnail_asset(asset_id: String) -> void:
	if _canvas == null or not _canvas.is_thumbnail_mode_enabled() or _asset_library == null:
		return
	var asset: Dictionary = _asset_library.get_asset(asset_id)
	if asset.is_empty():
		return
	var kind: int = int(asset.get("kind", AssetKinds.OTHER))
	var texture: Texture2D = null
	match kind:
		AssetKinds.IMAGE:
			texture = _image_cache.request_texture(asset_id, IMAGE_THUMBNAIL_EXTENT) if _image_cache != null else null
		AssetKinds.VIDEO:
			if _video_media != null and FileAccess.file_exists(_video_media.thumbnail_path(asset_id)):
				texture = _video_media.get_thumbnail(asset_id)
		AssetKinds.AUDIO:
			texture = _audio_media.get_waveform(asset_id, false) if _audio_media != null else null
		AssetKinds.PDF:
			texture = _pdf_media.request_thumbnail(asset_id) if _pdf_media != null else null
	if texture != null:
		_canvas.set_node_thumbnail(asset_id, texture)
		_thumbnail_requested[asset_id] = true


func _connect_library_signals() -> void:
	if _asset_library == null:
		return
	if not _asset_library.library_changed.is_connected(_on_library_changed):
		_asset_library.library_changed.connect(_on_library_changed)
	if not _asset_library.asset_metadata_changed.is_connected(_on_asset_metadata_changed):
		_asset_library.asset_metadata_changed.connect(_on_asset_metadata_changed)
	if not _asset_library.resource_relations_changed.is_connected(_on_resource_relations_changed):
		_asset_library.resource_relations_changed.connect(_on_resource_relations_changed)


func _disconnect_library_signals() -> void:
	if _asset_library == null:
		return
	if _asset_library.library_changed.is_connected(_on_library_changed):
		_asset_library.library_changed.disconnect(_on_library_changed)
	if _asset_library.asset_metadata_changed.is_connected(_on_asset_metadata_changed):
		_asset_library.asset_metadata_changed.disconnect(_on_asset_metadata_changed)
	if _asset_library.resource_relations_changed.is_connected(_on_resource_relations_changed):
		_asset_library.resource_relations_changed.disconnect(_on_resource_relations_changed)


func _connect_media_signals() -> void:
	if _image_cache != null and not _image_cache.texture_ready.is_connected(_on_image_texture_ready):
		_image_cache.texture_ready.connect(_on_image_texture_ready)
	if _video_media != null and not _video_media.thumbnail_ready.is_connected(_on_video_thumbnail_ready):
		_video_media.thumbnail_ready.connect(_on_video_thumbnail_ready)
	if _audio_media != null and not _audio_media.waveform_ready.is_connected(_on_audio_waveform_ready):
		_audio_media.waveform_ready.connect(_on_audio_waveform_ready)
	if _pdf_media != null and not _pdf_media.page_ready.is_connected(_on_pdf_page_ready):
		_pdf_media.page_ready.connect(_on_pdf_page_ready)


func _disconnect_media_signals() -> void:
	if _image_cache != null and _image_cache.texture_ready.is_connected(_on_image_texture_ready):
		_image_cache.texture_ready.disconnect(_on_image_texture_ready)
	if _video_media != null and _video_media.thumbnail_ready.is_connected(_on_video_thumbnail_ready):
		_video_media.thumbnail_ready.disconnect(_on_video_thumbnail_ready)
	if _audio_media != null and _audio_media.waveform_ready.is_connected(_on_audio_waveform_ready):
		_audio_media.waveform_ready.disconnect(_on_audio_waveform_ready)
	if _pdf_media != null and _pdf_media.page_ready.is_connected(_on_pdf_page_ready):
		_pdf_media.page_ready.disconnect(_on_pdf_page_ready)


func _update_processing_state() -> void:
	set_process(visible and not _navigation_suspended and _canvas != null and _canvas.is_thumbnail_mode_enabled())


func _on_node_open_requested(asset_id: String) -> void:
	_selected_asset_id = asset_id.strip_edges()
	_refresh_labels()
	action_preview_selected()


func _on_node_selection_changed(asset_id: String) -> void:
	_selected_asset_id = asset_id.strip_edges()
	_refresh_labels()


func _on_node_hover_changed(asset_id: String) -> void:
	_hovered_asset_id = asset_id.strip_edges()
	_refresh_labels()


func _on_node_position_changed(asset_id: String, position: Vector2) -> void:
	if _asset_library == null:
		return
	if not _asset_library.set_resource_graph_position(asset_id, position):
		error_requested.emit(_asset_library.get_last_error())


func _on_layout_positions_changed(positions: Dictionary) -> void:
	if _asset_library == null:
		return
	if not _asset_library.set_resource_graph_positions(positions):
		error_requested.emit(_asset_library.get_last_error())


func _on_edge_create_requested(source_id: String, target_id: String) -> void:
	if _asset_library == null:
		return
	if _asset_library.has_resource_relation(source_id, target_id):
		return
	var label: String = _relation_label("resource_graph.history.linked", source_id, target_id)
	if not _asset_library.add_resource_relation(source_id, target_id):
		error_requested.emit(_asset_library.get_last_error())
		return
	_history.record_applied(InteractionUndoCommand.make(
		label,
		func() -> bool: return _asset_library.remove_resource_relation(source_id, target_id),
		func() -> bool: return _asset_library.add_resource_relation(source_id, target_id)
	))


func _on_edge_remove_requested(source_id: String, target_id: String) -> void:
	if _asset_library == null or not _asset_library.has_resource_relation(source_id, target_id):
		return
	var label: String = _relation_label("resource_graph.history.unlinked", source_id, target_id)
	if not _asset_library.remove_resource_relation(source_id, target_id):
		error_requested.emit(_asset_library.get_last_error())
		return
	_history.record_applied(InteractionUndoCommand.make(
		label,
		func() -> bool: return _asset_library.add_resource_relation(source_id, target_id),
		func() -> bool: return _asset_library.remove_resource_relation(source_id, target_id)
	))


func _relation_label(key: String, source_id: String, target_id: String) -> String:
	var source: Dictionary = _asset_library.get_asset(source_id) if _asset_library != null else {}
	var target: Dictionary = _asset_library.get_asset(target_id) if _asset_library != null else {}
	var source_name: String = str(source.get("display_name", source.get("original_name", source_id)))
	var target_name: String = str(target.get("display_name", target.get("original_name", target_id)))
	return NotLightL10n.text(key, {"source": source_name, "target": target_name})


func _on_image_texture_ready(asset_id: String) -> void:
	_refresh_thumbnail_asset(asset_id)


func _on_video_thumbnail_ready(asset_id: String) -> void:
	_refresh_thumbnail_asset(asset_id)


func _on_audio_waveform_ready(asset_id: String) -> void:
	_refresh_thumbnail_asset(asset_id)


func _on_pdf_page_ready(asset_id: String, page_index: int) -> void:
	if page_index == 0:
		_refresh_thumbnail_asset(asset_id)


func _on_library_changed() -> void:
	_refresh_graph(true)


func _on_asset_metadata_changed(asset_id: String) -> void:
	_thumbnail_requested.erase(asset_id)
	_refresh_graph(true)


func _on_resource_relations_changed() -> void:
	_refresh_graph(true)


func _on_locale_changed(_locale: String) -> void:
	_refresh_cursor_button()
	_refresh_link_button()
	_refresh_thumbnail_button()
	_refresh_labels()
	if _canvas != null:
		_canvas.queue_redraw()
