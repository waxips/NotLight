# SPDX-License-Identifier: GPL-3.0-or-later
class_name AssetPreviewOverlay
extends Control

signal closed
signal info_requested(message: String)
signal error_requested(message: String)
signal place_resource_requested(asset_id: String)

const PREVIEW_EXTENT: float = 1280.0
const PDF_PRIORITY_CURRENT: int = 100
const PDF_PRIORITY_PREFETCH: int = 20
const ICON_MEDIA_PLAY: Texture2D = preload("res://assets/icons/feed_play.svg")
const ICON_MEDIA_PAUSE: Texture2D = preload("res://assets/icons/feed_pause.svg")

var library: AssetLibraryService
var image_cache: ImageAssetCache
var video_media: VideoMediaService
var audio_media: AudioMediaService
var pdf_media: PdfMediaService
var video_extract: VideoExtractService

var asset_id: String = ""
var _kind: int = AssetKinds.OTHER
var _page_index: int = 0
var _page_count: int = 0
var _duration: float = 0.0
var _user_seeking: bool = false
var _resume_after_seek: bool = false
var _video_scrub_assist: VideoScrubAssist

var _title_label: Label
var _status_label: Label
var _image_view: TextureRect
var _pdf_view: TextureRect
var _waveform_view: TextureRect
var _video_aspect: AspectRatioContainer
var _video_player: VideoStreamPlayer
var _audio_player: AudioStreamPlayer
var _transport_panel: PanelContainer
var _transport: HBoxContainer
var _play_button: Button
var _repeat_button: Button
var _seek: HSlider
var _time_label: Label
var _volume: HSlider
var _pdf_controls: HBoxContainer
var _pdf_page_label: Label
var _pdf_page_input: LineEdit
var _pdf_prev: Button
var _pdf_next: Button
var _resource_prev_button: Button
var _resource_next_button: Button
var _previous_focus: Control
var _resource_sequence: ResourcePreviewSequence = ResourcePreviewSequence.new()
var _video_playback_generation: int = 0
var _cycle: MediaPlaybackCycleState = MediaPlaybackCycleState.new()
var _extract_workspace: VideoExtractWorkspace
var _extract_controls: HBoxContainer
var _extract_frame_button: Button
var _extract_clip_button: Button
var _can_place_extracted_resource: bool = false
var _resume_video_after_extract: bool = false
var _extract_source_asset_id: String = ""
var _close_preview_after_extract: bool = false


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_as_relative = false
	z_index = 2000
	_build_ui()
	_video_scrub_assist = VideoScrubAssist.new()
	_video_scrub_assist.name = "VideoScrubAssist"
	add_child(_video_scrub_assist)
	_video_scrub_assist.bind_player(_video_player)
	_build_extract_workspace()
	set_process(false)


func configure(
	asset_library: AssetLibraryService,
	cache: ImageAssetCache,
	video_service: VideoMediaService,
	audio_service: AudioMediaService,
	pdf_service: PdfMediaService,
	video_extract_service: VideoExtractService = null,
	can_place_extracted_resource: bool = false
) -> void:
	library = asset_library
	image_cache = cache
	video_media = video_service
	audio_media = audio_service
	pdf_media = pdf_service
	video_extract = video_extract_service
	_can_place_extracted_resource = can_place_extracted_resource
	if _extract_workspace != null:
		_extract_workspace.configure(video_extract, video_media)
	if video_media != null:
		if not video_media.metadata_ready.is_connected(_on_video_metadata_ready):
			video_media.metadata_ready.connect(_on_video_metadata_ready)
		if not video_media.playback_variant_changed.is_connected(_on_video_playback_variant_changed):
			video_media.playback_variant_changed.connect(_on_video_playback_variant_changed)
	if image_cache != null:
		if not image_cache.texture_ready.is_connected(_on_image_ready):
			image_cache.texture_ready.connect(_on_image_ready)
		if not image_cache.texture_failed.is_connected(_on_image_failed):
			image_cache.texture_failed.connect(_on_image_failed)
	if pdf_media != null:
		if not pdf_media.page_ready.is_connected(_on_pdf_page_ready):
			pdf_media.page_ready.connect(_on_pdf_page_ready)
		if not pdf_media.document_ready.is_connected(_on_pdf_document_ready):
			pdf_media.document_ready.connect(_on_pdf_document_ready)
		if not pdf_media.page_failed.is_connected(_on_pdf_page_failed):
			pdf_media.page_failed.connect(_on_pdf_page_failed)
		if not pdf_media.preparation_failed.is_connected(_on_pdf_preparation_failed):
			pdf_media.preparation_failed.connect(_on_pdf_preparation_failed)
	if audio_media != null:
		if not audio_media.waveform_ready.is_connected(_on_audio_waveform_ready):
			audio_media.waveform_ready.connect(_on_audio_waveform_ready)
		if not audio_media.playback_ready.is_connected(_on_audio_playback_ready):
			audio_media.playback_ready.connect(_on_audio_playback_ready)
		if not audio_media.metadata_ready.is_connected(_on_audio_metadata_ready):
			audio_media.metadata_ready.connect(_on_audio_metadata_ready)
		if not audio_media.preparation_failed.is_connected(_on_audio_preparation_failed):
			audio_media.preparation_failed.connect(_on_audio_preparation_failed)


func open_asset(new_asset_id: String) -> void:
	_resource_sequence.clear()
	_open_asset_internal(new_asset_id, false)


func open_asset_with_sequence(new_asset_id: String, resource_ids: PackedStringArray) -> void:
	_resource_sequence.configure(resource_ids, new_asset_id, false)
	_open_asset_internal(new_asset_id, false)


func _open_asset_internal(new_asset_id: String, preserve_focus_owner: bool) -> void:
	if library == null:
		return
	var clean_id: String = new_asset_id.strip_edges()
	var asset: Dictionary = library.get_asset(clean_id)
	if clean_id.is_empty() or asset.is_empty():
		return
	_stop_media()
	asset_id = clean_id
	_resource_sequence.sync_current(clean_id)
	_kind = int(asset.get("kind", AssetKinds.OTHER))
	_page_index = 0
	_page_count = 0
	_duration = 0.0
	_cycle.reset(false)
	_set_repeat_enabled(false)
	_title_label.text = str(asset.get("display_name", NotLightL10n.text("library.preview.title")))
	NotLightL10n.bind_text(_status_label, "library.preview.loading")
	_reset_views()
	if not preserve_focus_owner:
		_previous_focus = get_viewport().gui_get_focus_owner()
	visible = true
	move_to_front()
	grab_focus()
	_refresh_resource_navigation_controls()
	match _kind:
		AssetKinds.IMAGE:
			_open_image()
		AssetKinds.PDF:
			_open_pdf()
		AssetKinds.VIDEO:
			_open_video()
		AssetKinds.AUDIO:
			_open_audio()
		_:
			NotLightL10n.bind_text(_status_label, "library.preview.unsupported")


func close_preview() -> void:
	if not visible:
		return
	# Closing the parent preview must not briefly resume source playback while
	# the child Extract workspace is being torn down.
	_resume_video_after_extract = false
	_extract_source_asset_id = ""
	_close_preview_after_extract = false
	if _extract_workspace != null and _extract_workspace.is_open():
		_extract_workspace.close_editor()
	_stop_media()
	asset_id = ""
	_kind = AssetKinds.OTHER
	_resource_sequence.clear()
	visible = false
	set_process(false)
	if _previous_focus != null and is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree():
		_previous_focus.grab_focus()
	_previous_focus = null
	closed.emit()


func get_interaction_asset_id() -> String:
	return asset_id if visible else ""


func get_interaction_asset_kind() -> int:
	return _kind if visible else AssetKinds.OTHER


func is_extract_editor_open() -> bool:
	return _extract_workspace != null and _extract_workspace.is_open()


func can_use_global_pie() -> bool:
	return visible and (not is_extract_editor_open() or _extract_workspace.can_use_global_pie())


func apply_interaction_context(context: InteractionContext) -> void:
	if context == null:
		return
	if is_extract_editor_open():
		_extract_workspace.apply_interaction_context(context)
		return
	context.surface = InteractionContext.Surface.RESOURCE_PREVIEW
	context.resource_preview_can_playback = can_toggle_playback()
	context.resource_preview_can_repeat = can_toggle_repeat()
	context.resource_preview_repeat_enabled = is_repeat_enabled()
	context.resource_preview_can_previous = can_pdf_previous()
	context.resource_preview_can_next = can_pdf_next()
	context.resource_preview_can_previous_resource = can_resource_previous()
	context.resource_preview_can_next_resource = can_resource_next()
	context.video_extract_available = video_extract != null and video_extract.is_available()


func action_video_extract_frame() -> bool:
	return _open_extract_editor(VideoExtractEditor.Mode.FRAME)


func action_video_extract_clip() -> bool:
	return _open_extract_editor(VideoExtractEditor.Mode.CLIP)


func open_video_extract_at(mode: VideoExtractEditor.Mode, position_seconds: float, close_preview_after: bool = false) -> bool:
	return _open_extract_editor(mode, position_seconds, close_preview_after)


func action_extract_adjust_position() -> bool:
	return _extract_workspace != null and _extract_workspace.action_adjust_position()


func action_extract_adjust_start() -> bool:
	return _extract_workspace != null and _extract_workspace.action_adjust_start()


func action_extract_adjust_end() -> bool:
	return _extract_workspace != null and _extract_workspace.action_adjust_end()


func action_extract_toggle_playback() -> bool:
	return _extract_workspace != null and _extract_workspace.action_toggle_playback()


func action_extract_execute() -> bool:
	return _extract_workspace != null and _extract_workspace.action_execute()


func action_extract_save_result() -> bool:
	return _extract_workspace != null and _extract_workspace.action_save_result()


func action_extract_place_result() -> bool:
	return _extract_workspace != null and _extract_workspace.action_place_result()


func action_extract_edit_again() -> bool:
	return _extract_workspace != null and _extract_workspace.action_edit_result_again()


func action_extract_close() -> bool:
	return _extract_workspace != null and _extract_workspace.action_close()


func can_toggle_playback() -> bool:
	if not visible:
		return false
	if _kind == AssetKinds.VIDEO:
		return _video_player != null and _video_player.stream != null and not _play_button.disabled
	if _kind == AssetKinds.AUDIO:
		return audio_media != null
	return false


func can_toggle_repeat() -> bool:
	return visible and _kind in [AssetKinds.VIDEO, AssetKinds.AUDIO]


func is_repeat_enabled() -> bool:
	return can_toggle_repeat() and _cycle.is_repeat_enabled()


func can_pdf_previous() -> bool:
	return visible and _kind == AssetKinds.PDF and _page_count > 0 and _page_index > 0


func can_pdf_next() -> bool:
	return visible and _kind == AssetKinds.PDF and _page_count > 0 and _page_index < _page_count - 1


func can_resource_previous() -> bool:
	return visible and _resource_sequence.can_previous()


func can_resource_next() -> bool:
	return visible and _resource_sequence.can_next()


func action_resource_previous() -> bool:
	if not can_resource_previous():
		return false
	var previous_id: String = _resource_sequence.move(-1)
	if previous_id.is_empty():
		return false
	_open_asset_internal(previous_id, true)
	return true


func action_resource_next() -> bool:
	if not can_resource_next():
		return false
	var next_id: String = _resource_sequence.move(1)
	if next_id.is_empty():
		return false
	_open_asset_internal(next_id, true)
	return true


func action_toggle_playback() -> bool:
	if not can_toggle_playback():
		return false
	_toggle_play()
	return true


func action_toggle_repeat() -> bool:
	if not can_toggle_repeat():
		return false
	_set_repeat_enabled(not _cycle.is_repeat_enabled())
	return true


func action_pdf_previous() -> bool:
	if not can_pdf_previous():
		return false
	_show_pdf_page(_page_index - 1)
	return true


func action_pdf_next() -> bool:
	if not can_pdf_next():
		return false
	_show_pdf_page(_page_index + 1)
	return true


func action_close() -> bool:
	if not visible:
		return false
	close_preview()
	return true


func _build_ui() -> void:
	var backdrop: ColorRect = ColorRect.new()
	backdrop.color = Color(0.035, 0.045, 0.040, 0.72)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.gui_input.connect(_on_backdrop_input)
	add_child(backdrop)

	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = "SettingsModalPanel"
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.anchor_left = 0.08
	panel.anchor_top = 0.07
	panel.anchor_right = 0.92
	panel.anchor_bottom = 0.93
	panel.offset_left = 0.0
	panel.offset_top = 0.0
	panel.offset_right = 0.0
	panel.offset_bottom = 0.0
	panel.custom_minimum_size = Vector2(640.0, 420.0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)

	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	panel.add_child(root)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	root.add_child(header)
	_resource_prev_button = Button.new()
	_resource_prev_button.text = "←"
	_resource_prev_button.theme_type_variation = "IconButton"
	_resource_prev_button.custom_minimum_size = Vector2(40.0, 40.0)
	NotLightL10n.bind_tooltip(_resource_prev_button, "library.preview.previous_resource")
	_resource_prev_button.pressed.connect(func() -> void: action_resource_previous())
	header.add_child(_resource_prev_button)
	_resource_next_button = Button.new()
	_resource_next_button.text = "→"
	_resource_next_button.theme_type_variation = "IconButton"
	_resource_next_button.custom_minimum_size = Vector2(40.0, 40.0)
	NotLightL10n.bind_tooltip(_resource_next_button, "library.preview.next_resource")
	_resource_next_button.pressed.connect(func() -> void: action_resource_next())
	header.add_child(_resource_next_button)
	var title_box: VBoxContainer = VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 1)
	header.add_child(title_box)
	_title_label = Label.new()
	_title_label.theme_type_variation = "TitleLabel"
	_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_box.add_child(_title_label)
	_status_label = Label.new()
	_status_label.theme_type_variation = "CaptionLabel"
	_status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_box.add_child(_status_label)
	var close_button: Button = Button.new()
	close_button.icon = load("res://assets/icons/close.svg") as Texture2D
	NotLightL10n.bind_tooltip(close_button, "library.preview.close")
	close_button.theme_type_variation = "IconButton"
	close_button.custom_minimum_size = Vector2(40.0, 40.0)
	close_button.pressed.connect(close_preview)
	header.add_child(close_button)

	var stage_panel: PanelContainer = PanelContainer.new()
	stage_panel.theme_type_variation = "SoftPanel"
	stage_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_panel.custom_minimum_size = Vector2(0.0, 280.0)
	root.add_child(stage_panel)
	var stage: Control = Control.new()
	stage.clip_contents = true
	stage_panel.add_child(stage)

	_image_view = _make_texture_view()
	stage.add_child(_image_view)
	_pdf_view = _make_texture_view()
	stage.add_child(_pdf_view)
	_waveform_view = _make_texture_view()
	_waveform_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stage.add_child(_waveform_view)

	_video_aspect = AspectRatioContainer.new()
	_video_aspect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_video_aspect.ratio = 16.0 / 9.0
	_video_aspect.stretch_mode = AspectRatioContainer.STRETCH_FIT
	_video_aspect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_video_aspect)
	_video_player = VideoStreamPlayer.new()
	_video_player.expand = true
	_video_player.volume = 0.82
	_video_player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_video_player.finished.connect(_on_media_finished)
	_video_aspect.add_child(_video_player)
	_video_player.add_to_group(AppAudioService.FOREGROUND_MEDIA_GROUP)

	_audio_player = AudioStreamPlayer.new()
	_audio_player.volume_linear = 0.82
	_audio_player.finished.connect(_on_media_finished)
	add_child(_audio_player)
	_audio_player.add_to_group(AppAudioService.FOREGROUND_MEDIA_GROUP)

	_pdf_controls = HBoxContainer.new()
	_pdf_controls.alignment = BoxContainer.ALIGNMENT_CENTER
	_pdf_controls.add_theme_constant_override("separation", 8)
	root.add_child(_pdf_controls)
	_pdf_prev = Button.new()
	_pdf_prev.text = "←"
	_pdf_prev.theme_type_variation = "GhostButton"
	_pdf_prev.pressed.connect(func() -> void: _show_pdf_page(_page_index - 1))
	_pdf_controls.add_child(_pdf_prev)
	_pdf_page_label = Label.new()
	_pdf_page_label.theme_type_variation = "CaptionStrongLabel"
	_pdf_page_label.custom_minimum_size = Vector2(120.0, 0.0)
	_pdf_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pdf_controls.add_child(_pdf_page_label)
	_pdf_page_input = LineEdit.new()
	_pdf_page_input.max_length = 6
	_pdf_page_input.custom_minimum_size = Vector2(94.0, 36.0)
	_pdf_page_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pdf_page_input.editable = false
	NotLightL10n.bind_placeholder_text(_pdf_page_input, "library.preview.pdf_jump_placeholder")
	NotLightL10n.bind_tooltip(_pdf_page_input, "library.preview.pdf_jump")
	_pdf_page_input.text_submitted.connect(_on_pdf_page_submitted)
	_pdf_page_input.focus_entered.connect(func() -> void: _pdf_page_input.select_all())
	_pdf_controls.add_child(_pdf_page_input)
	_pdf_next = Button.new()
	_pdf_next.text = "→"
	_pdf_next.theme_type_variation = "GhostButton"
	_pdf_next.pressed.connect(func() -> void: _show_pdf_page(_page_index + 1))
	_pdf_controls.add_child(_pdf_next)

	_transport_panel = PanelContainer.new()
	_transport_panel.theme_type_variation = "MediaTransportPanel"
	_transport_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	root.add_child(_transport_panel)
	_transport = HBoxContainer.new()
	_transport.add_theme_constant_override("separation", 8)
	_transport.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_transport_panel.add_child(_transport)
	_play_button = Button.new()
	_play_button.icon = ICON_MEDIA_PLAY
	_play_button.expand_icon = true
	_play_button.theme_type_variation = "MediaPrimaryIconButton"
	_play_button.custom_minimum_size = Vector2(40.0, 38.0)
	_play_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	NotLightL10n.bind_tooltip(_play_button, "audio.player.play_pause")
	_play_button.pressed.connect(_toggle_play)
	_transport.add_child(_play_button)
	_repeat_button = Button.new()
	_repeat_button.text = "↻"
	_repeat_button.toggle_mode = true
	_repeat_button.theme_type_variation = "MediaIconButton"
	_repeat_button.custom_minimum_size = Vector2(40.0, 38.0)
	_repeat_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	NotLightL10n.bind_tooltip(_repeat_button, "media.repeat.enable")
	_repeat_button.toggled.connect(_set_repeat_enabled)
	_transport.add_child(_repeat_button)
	_seek = HSlider.new()
	_seek.scrollable = false
	_seek.min_value = 0.0
	_seek.max_value = 1.0
	_seek.step = 0.01
	_seek.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seek.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_seek.custom_minimum_size = Vector2(120.0, 28.0)
	_seek.drag_started.connect(_on_seek_started)
	_seek.drag_ended.connect(_on_seek_ended)
	_seek.value_changed.connect(_on_seek_changed)
	_transport.add_child(_seek)
	_time_label = Label.new()
	_time_label.text = NotLightL10n.text("ui.format.media_time_pair") % [NotLightL10n.text("ui.format.time_zero"), NotLightL10n.text("ui.format.time_zero")]
	_time_label.theme_type_variation = "CaptionStrongLabel"
	_time_label.custom_minimum_size = Vector2(120.0, 0.0)
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_time_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_time_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_transport.add_child(_time_label)
	var volume_label: Label = Label.new()
	volume_label.text = "♪"
	volume_label.theme_type_variation = "CaptionStrongLabel"
	_transport.add_child(volume_label)
	_volume = HSlider.new()
	_volume.scrollable = false
	_volume.min_value = 0.0
	_volume.max_value = 1.0
	_volume.step = 0.01
	_volume.value = 0.82
	_volume.custom_minimum_size = Vector2(110.0, 24.0)
	_volume.value_changed.connect(_on_volume_changed)
	_transport.add_child(_volume)

	_extract_controls = HBoxContainer.new()
	_extract_controls.add_theme_constant_override("separation", 6)
	_transport.add_child(_extract_controls)
	_extract_frame_button = Button.new()
	_extract_frame_button.icon = preload("res://assets/icons/image.svg")
	_extract_frame_button.theme_type_variation = "MediaIconButton"
	_extract_frame_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	NotLightL10n.bind_text(_extract_frame_button, "extract.frame.short")
	NotLightL10n.bind_tooltip(_extract_frame_button, "extract.frame.action")
	_extract_frame_button.pressed.connect(action_video_extract_frame)
	_extract_controls.add_child(_extract_frame_button)
	_extract_clip_button = Button.new()
	_extract_clip_button.icon = preload("res://assets/icons/video.svg")
	_extract_clip_button.theme_type_variation = "MediaIconButton"
	_extract_clip_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	NotLightL10n.bind_text(_extract_clip_button, "extract.clip.short")
	NotLightL10n.bind_tooltip(_extract_clip_button, "extract.clip.action")
	_extract_clip_button.pressed.connect(action_video_extract_clip)
	_extract_controls.add_child(_extract_clip_button)
	_reset_views()


func _refresh_resource_navigation_controls() -> void:
	if _resource_prev_button != null:
		_resource_prev_button.visible = _resource_sequence.is_active()
		_resource_prev_button.disabled = not can_resource_previous()
	if _resource_next_button != null:
		_resource_next_button.visible = _resource_sequence.is_active()
		_resource_next_button.disabled = not can_resource_next()


func _make_texture_view() -> TextureRect:
	var view: TextureRect = TextureRect.new()
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return view


func _reset_views() -> void:
	_video_playback_generation += 1
	_image_view.visible = false
	_pdf_view.visible = false
	_waveform_view.visible = false
	_video_aspect.visible = false
	_pdf_controls.visible = false
	_transport_panel.visible = false
	if _extract_controls != null:
		_extract_controls.visible = false
	_image_view.texture = null
	_pdf_view.texture = null
	_waveform_view.texture = null
	_pdf_page_input.text = ""
	_pdf_page_input.editable = false
	_user_seeking = false
	_resume_after_seek = false
	_seek.set_value_no_signal(0.0)
	_seek.max_value = 1.0
	_seek.editable = false
	_time_label.text = NotLightL10n.text("ui.format.media_time_pair") % [NotLightL10n.text("ui.format.time_zero"), NotLightL10n.text("ui.format.time_zero")]
	_set_play_button_state(false)
	_play_button.disabled = true


func _open_image() -> void:
	_image_view.visible = true
	if image_cache == null:
		NotLightL10n.bind_text(_status_label, "library.preview.backend_unavailable")
		return
	var texture: Texture2D = image_cache.request_texture(asset_id, PREVIEW_EXTENT)
	if texture != null:
		_image_view.texture = texture
		NotLightL10n.bind_text(_status_label, "library.preview.ready")


func _open_pdf() -> void:
	_pdf_view.visible = true
	_pdf_controls.visible = true
	if pdf_media == null:
		NotLightL10n.bind_text(_status_label, "library.preview.backend_unavailable")
		return
	pdf_media.ensure_document(asset_id, PDF_PRIORITY_CURRENT)
	_page_count = maxi(0, pdf_media.get_page_count(asset_id))
	_show_pdf_page(0)


func _show_pdf_page(requested_page: int) -> void:
	if pdf_media == null or asset_id.is_empty() or _kind != AssetKinds.PDF:
		return
	var max_index: int = maxi(0, _page_count - 1)
	_page_index = clampi(requested_page, 0, max_index) if _page_count > 0 else 0
	var texture: Texture2D = pdf_media.request_page(asset_id, _page_index, PREVIEW_EXTENT, PDF_PRIORITY_CURRENT)
	if texture != null:
		_pdf_view.texture = texture
		NotLightL10n.bind_text(_status_label, "library.preview.ready")
	else:
		_pdf_view.texture = null
		NotLightL10n.bind_text(_status_label, "library.preview.loading")
	_refresh_pdf_controls()
	_prefetch_pdf_neighbors()


func _prefetch_pdf_neighbors() -> void:
	if pdf_media == null or asset_id.is_empty() or _kind != AssetKinds.PDF or _page_count <= 1:
		return
	for neighbor: int in [_page_index - 1, _page_index + 1]:
		if neighbor < 0 or neighbor >= _page_count:
			continue
		pdf_media.request_page(asset_id, neighbor, PREVIEW_EXTENT, PDF_PRIORITY_PREFETCH)


func _refresh_pdf_controls() -> void:
	var shown_count: int = maxi(1, _page_count)
	_pdf_page_label.text = NotLightL10n.text("library.preview.pdf_page", {"page": _page_index + 1, "count": shown_count})
	_pdf_page_input.text = str(_page_index + 1) if _page_count > 0 else ""
	_pdf_page_input.editable = _page_count > 0
	_pdf_prev.disabled = _page_index <= 0
	_pdf_next.disabled = _page_count <= 0 or _page_index >= _page_count - 1


func _on_pdf_page_submitted(value: String) -> void:
	var clean: String = value.strip_edges()
	if _page_count <= 0 or not clean.is_valid_int():
		_refresh_pdf_controls()
		return
	var one_based_page: int = clampi(int(clean), 1, _page_count)
	_show_pdf_page(one_based_page - 1)
	_pdf_page_input.select_all()


func _open_video() -> void:
	_video_aspect.visible = true
	_transport_panel.visible = true
	if _extract_controls != null:
		_extract_controls.visible = video_extract != null and video_extract.is_available()
	if video_media == null:
		NotLightL10n.bind_text(_status_label, "library.preview.backend_unavailable")
		return
	_apply_video_playback_plan(video_media.get_cached_metadata(asset_id))


func _apply_video_playback_plan(metadata: Dictionary = {}) -> void:
	if video_media == null or asset_id.is_empty():
		return
	var plan: Dictionary = video_media.playback_plan(asset_id, metadata)
	if not bool(plan.get("ready", false)):
		_video_playback_generation += 1
		_video_player.stop()
		_video_player.stream = null
		_play_button.disabled = true
		set_process(false)
		var reason: String = str(plan.get("reason", ""))
		if reason == "metadata":
			NotLightL10n.bind_text(_status_label, "video.playback.checking")
		elif reason == "compatibility":
			NotLightL10n.bind_text(_status_label, "video.playback.preparing_compatibility")
		else:
			NotLightL10n.bind_text(_status_label, "library.preview.file_unavailable")
		return
	var path: String = str(plan.get("path", ""))
	if path.is_empty() or not FileAccess.file_exists(path):
		NotLightL10n.bind_text(_status_label, "library.preview.file_unavailable")
		return
	var stream: VideoStream = video_media.create_playback_stream(path)
	if stream == null:
		NotLightL10n.bind_text(_status_label, "library.preview.video_backend_unavailable")
		return
	# Keep the critical open path as small as possible. Duration/aspect are read
	# lazily from _process() after the decoder has had a frame to initialize.
	_video_player.stream = stream
	_duration = 0.0
	_seek.max_value = 1.0
	_seek.editable = false
	_update_time(0.0)
	_play_button.disabled = false
	NotLightL10n.bind_text(_status_label, "library.preview.ready")
	_video_playback_generation += 1
	var generation: int = _video_playback_generation
	call_deferred("_start_video_preview_playback", generation)


func _start_video_preview_playback(generation: int) -> void:
	if generation != _video_playback_generation or not visible or _kind != AssetKinds.VIDEO or _video_player.stream == null:
		return
	_video_player.play()
	_video_player.paused = true
	var metadata: Dictionary = video_media.get_cached_metadata(asset_id) if video_media != null else {}
	var delay: float = video_media.playback_warmup_seconds(metadata) if video_media != null else 0.18
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	if generation != _video_playback_generation or not visible or _kind != AssetKinds.VIDEO or _video_player.stream == null:
		return
	_video_player.paused = false
	_set_play_button_state(true)
	set_process(true)


func _on_video_metadata_ready(ready_asset_id: String, metadata: Dictionary) -> void:
	if ready_asset_id != asset_id or not visible or _kind != AssetKinds.VIDEO or video_media == null:
		return
	if _video_player.stream == null:
		_apply_video_playback_plan(metadata)


func _on_video_playback_variant_changed(ready_asset_id: String, _path: String, _variant: String) -> void:
	if ready_asset_id != asset_id or not visible or _kind != AssetKinds.VIDEO:
		return
	_open_video()


func _open_audio() -> void:
	_waveform_view.visible = true
	_transport_panel.visible = true
	if audio_media == null:
		NotLightL10n.bind_text(_status_label, "library.preview.backend_unavailable")
		return
	var waveform: Texture2D = audio_media.get_waveform(asset_id)
	if waveform != null:
		_waveform_view.texture = waveform
	var stream: AudioStream = audio_media.load_stream(asset_id)
	if stream != null:
		_set_audio_stream(stream, true)
	else:
		NotLightL10n.bind_text(_status_label, "library.preview.audio_preparing")
		set_process(false)


func _set_audio_stream(stream: AudioStream, autoplay: bool = false) -> void:
	_audio_player.stop()
	_audio_player.stream = stream
	_duration = maxf(0.0, stream.get_length())
	_seek.max_value = maxf(1.0, _duration)
	_seek.editable = _duration > 0.0
	_play_button.disabled = false
	NotLightL10n.bind_text(_status_label, "library.preview.ready")
	_update_time(0.0)
	if autoplay:
		_audio_player.play()
		_set_play_button_state(true)
	set_process(_audio_player.has_stream_playback() and not _audio_player.stream_paused)


func _process(_delta: float) -> void:
	if not visible or is_extract_editor_open():
		return
	if _kind == AssetKinds.VIDEO and _video_player.stream != null:
		if _duration <= 0.0:
			var length: float = _video_player.get_stream_length()
			if length > 0.0:
				_duration = length
				_seek.max_value = length
				_seek.editable = true
		var texture: Texture2D = _video_player.get_video_texture()
		if texture != null:
			var frame_size: Vector2 = texture.get_size()
			if frame_size.y > 0.0:
				_video_aspect.ratio = frame_size.x / frame_size.y
		if not _user_seeking:
			var position: float = maxf(0.0, _video_player.stream_position)
			_seek.set_value_no_signal(clampf(position, 0.0, maxf(1.0, _seek.max_value)))
			_update_time(position)
	elif _kind == AssetKinds.AUDIO and _audio_player.stream != null and not _user_seeking:
		var audio_position: float = _audio_player.get_playback_position() if _audio_player.has_stream_playback() else _seek.value
		_seek.set_value_no_signal(clampf(audio_position, 0.0, maxf(1.0, _seek.max_value)))
		_update_time(audio_position)


func _toggle_play() -> void:
	if _kind == AssetKinds.VIDEO:
		if _video_player.stream == null:
			return
		if _video_player.paused:
			_video_player.paused = false
			_cycle.clear_finished()
		elif _video_player.is_playing():
			_video_player.paused = true
		else:
			var resume_position: float = _cycle.resume_position(_seek.value, _duration)
			_video_player.play()
			_video_player.paused = true
			_video_player.stream_position = resume_position
			_video_player.paused = false
			_seek.set_value_no_signal(resume_position)
		_set_play_button_state(not _video_player.paused)
		set_process(not _video_player.paused)
	elif _kind == AssetKinds.AUDIO:
		if _audio_player.stream == null:
			var stream: AudioStream = audio_media.load_stream(asset_id) if audio_media != null else null
			if stream == null:
				return
			_set_audio_stream(stream)
		if _audio_player.stream_paused and _audio_player.has_stream_playback():
			_audio_player.stream_paused = false
			_cycle.clear_finished()
		elif _audio_player.has_stream_playback():
			_audio_player.stream_paused = true
		else:
			var audio_resume: float = _cycle.resume_position(_seek.value, _duration)
			_audio_player.play(audio_resume)
			_seek.set_value_no_signal(audio_resume)
		_set_play_button_state(not _audio_player.stream_paused)
		set_process(not _audio_player.stream_paused)


func _on_seek_started() -> void:
	_user_seeking = true
	if _kind == AssetKinds.VIDEO:
		_resume_after_seek = _video_player.stream != null and _video_player.is_playing() and not _video_player.paused
		if _video_scrub_assist != null:
			_video_scrub_assist.begin()
	elif _kind == AssetKinds.AUDIO:
		_resume_after_seek = _audio_player.has_stream_playback() and not _audio_player.stream_paused
		if _audio_player.has_stream_playback():
			_audio_player.stream_paused = true


func _on_seek_ended(_changed: bool) -> void:
	var target: float = clampf(_seek.value, 0.0, maxf(0.0, _duration))
	_user_seeking = false
	_cycle.clear_finished()
	if _kind == AssetKinds.VIDEO and _video_player.stream != null:
		if _video_scrub_assist != null:
			_video_scrub_assist.commit(target)
		else:
			_video_player.stream_position = target
	elif _kind == AssetKinds.AUDIO and _audio_player.stream != null:
		if _audio_player.has_stream_playback():
			_audio_player.seek(target)
			_audio_player.stream_paused = not _resume_after_seek
		elif _resume_after_seek:
			_audio_player.play(target)
	if _resume_after_seek:
		set_process(true)
	_resume_after_seek = false
	_update_time(target)


func _on_seek_changed(value: float) -> void:
	if _user_seeking:
		if _kind == AssetKinds.VIDEO and _video_scrub_assist != null:
			_video_scrub_assist.preview(value)
		_update_time(value)


func _on_volume_changed(value: float) -> void:
	_video_player.volume = value
	_audio_player.volume_linear = value


func _on_image_ready(ready_asset_id: String) -> void:
	if visible and _kind == AssetKinds.IMAGE and ready_asset_id == asset_id:
		_open_image()


func _on_image_failed(ready_asset_id: String, message: String) -> void:
	if visible and _kind == AssetKinds.IMAGE and ready_asset_id == asset_id:
		_status_label.text = message


func _on_pdf_page_ready(ready_asset_id: String, ready_page_index: int) -> void:
	if visible and _kind == AssetKinds.PDF and ready_asset_id == asset_id and ready_page_index == _page_index:
		var texture: Texture2D = pdf_media.request_page(asset_id, _page_index, PREVIEW_EXTENT, PDF_PRIORITY_CURRENT)
		if texture != null:
			_pdf_view.texture = texture
			NotLightL10n.bind_text(_status_label, "library.preview.ready")


func _on_pdf_document_ready(ready_asset_id: String, _metadata: Dictionary) -> void:
	if visible and _kind == AssetKinds.PDF and ready_asset_id == asset_id:
		_page_count = maxi(0, pdf_media.get_page_count(asset_id))
		_refresh_pdf_controls()
		_show_pdf_page(_page_index)


func _on_pdf_page_failed(ready_asset_id: String, ready_page_index: int, message: String) -> void:
	if visible and _kind == AssetKinds.PDF and ready_asset_id == asset_id and ready_page_index == _page_index:
		_status_label.text = message


func _on_pdf_preparation_failed(ready_asset_id: String, message: String) -> void:
	if visible and _kind == AssetKinds.PDF and ready_asset_id == asset_id:
		_status_label.text = message


func _on_audio_waveform_ready(ready_asset_id: String) -> void:
	if visible and _kind == AssetKinds.AUDIO and ready_asset_id == asset_id and audio_media != null:
		_waveform_view.texture = audio_media.get_waveform(asset_id, false)


func _on_audio_playback_ready(ready_asset_id: String, _path: String) -> void:
	if not visible or _kind != AssetKinds.AUDIO or ready_asset_id != asset_id or audio_media == null:
		return
	var stream: AudioStream = audio_media.load_stream(asset_id)
	if stream != null:
		_set_audio_stream(stream, true)


func _on_audio_metadata_ready(ready_asset_id: String, metadata: Dictionary) -> void:
	if visible and _kind == AssetKinds.AUDIO and ready_asset_id == asset_id:
		var metadata_duration: float = maxf(0.0, float(metadata.get("duration", 0.0)))
		if metadata_duration > 0.0:
			_duration = metadata_duration
			_seek.max_value = metadata_duration
			_seek.editable = true
			_update_time(_seek.value)


func _on_audio_preparation_failed(ready_asset_id: String, message: String) -> void:
	if visible and _kind == AssetKinds.AUDIO and ready_asset_id == asset_id:
		_status_label.text = message


func _on_media_finished() -> void:
	var should_repeat: bool = _cycle.mark_finished()
	if _seek != null:
		_seek.set_value_no_signal(0.0)
	_update_time(0.0)
	if should_repeat:
		_cycle.clear_finished()
		if _kind == AssetKinds.VIDEO and _video_player != null and _video_player.stream != null:
			_video_player.play()
			_video_player.paused = true
			_video_player.stream_position = 0.0
			_video_player.paused = false
			_set_play_button_state(true)
			set_process(true)
			return
		if _kind == AssetKinds.AUDIO and _audio_player != null and _audio_player.stream != null:
			_audio_player.play(0.0)
			_set_play_button_state(true)
			set_process(true)
			return
	_set_play_button_state(false)
	set_process(false)


func _set_play_button_state(playing: bool) -> void:
	if _play_button == null:
		return
	_play_button.text = ""
	_play_button.icon = ICON_MEDIA_PAUSE if playing else ICON_MEDIA_PLAY


func _set_repeat_enabled(enabled: bool) -> void:
	_cycle.set_repeat_enabled(enabled)
	if _repeat_button != null:
		_repeat_button.set_pressed_no_signal(enabled)
		NotLightL10n.bind_tooltip(_repeat_button, "media.repeat.disable" if enabled else "media.repeat.enable")
	if _video_player != null:
		_video_player.loop = enabled


func _stop_media() -> void:
	if _video_scrub_assist != null:
		_video_scrub_assist.cancel()
	if _video_player != null:
		_video_player.stop()
		_video_player.paused = false
		_video_player.loop = false
		_video_player.stream = null
	if _audio_player != null:
		_audio_player.stop()
		_audio_player.stream_paused = false
		_audio_player.stream = null
	set_process(false)


func _update_time(position: float) -> void:
	_time_label.text = NotLightL10n.text("ui.format.media_time_pair") % [_format_time(position), _format_time(_duration)]


func _format_time(seconds: float) -> String:
	var total: int = maxi(0, int(seconds))
	var hours: int = total / 3600
	var minutes: int = (total % 3600) / 60
	var secs: int = total % 60
	return NotLightL10n.text("ui.format.time_hms") % [hours, minutes, secs] if hours > 0 else NotLightL10n.text("ui.format.time_ms") % [minutes, secs]


func _build_extract_workspace() -> void:
	_extract_workspace = VideoExtractWorkspace.new()
	_extract_workspace.name = "ResourcePreviewVideoExtractWorkspace"
	_extract_workspace.configure(video_extract, video_media)
	_extract_workspace.closed.connect(_on_extract_workspace_closed)
	_extract_workspace.place_resource_requested.connect(_on_extract_workspace_place_requested)
	_extract_workspace.info_requested.connect(_on_extract_workspace_info_requested)
	_extract_workspace.error_requested.connect(_on_extract_workspace_error_requested)
	add_child(_extract_workspace)


func _open_extract_editor(
	mode: VideoExtractEditor.Mode,
	position_override: float = -1.0,
	close_preview_after: bool = false
) -> bool:
	if not visible or _kind != AssetKinds.VIDEO or asset_id.is_empty() or video_media == null or video_extract == null or _extract_workspace == null:
		return false
	if not video_extract.is_available():
		error_requested.emit(NotLightL10n.text("extract.error.unavailable"))
		return false
	var source_path: String = video_media.resolve_playback_path(asset_id)
	if source_path.is_empty() or not FileAccess.file_exists(source_path):
		error_requested.emit(NotLightL10n.text("extract.error.source"))
		return false
	var metadata: Dictionary = video_media.get_cached_metadata(asset_id)
	if metadata.is_empty():
		metadata = {"duration": _duration, "width": int(_video_aspect.ratio * 1000.0), "height": 1000}
	else:
		metadata["duration"] = _duration if _duration > 0.0 else float(metadata.get("duration", 0.0))
	var current_position: float = _video_player.stream_position if _video_player != null and _video_player.stream != null else float(_seek.value)
	var position: float = clampf(position_override if position_override >= 0.0 else current_position, 0.0, maxf(_duration, 0.0))
	_resume_video_after_extract = _video_player != null and _video_player.stream != null and _video_player.is_playing() and not _video_player.paused
	_extract_source_asset_id = asset_id
	_close_preview_after_extract = close_preview_after
	if _resume_video_after_extract:
		_video_player.paused = true
	var record: Dictionary = library.get_asset(asset_id) if library != null else {}
	var opened: bool = _extract_workspace.open_editor(
		mode,
		asset_id,
		str(record.get("display_name", NotLightL10n.text("asset.kind.video"))),
		source_path,
		metadata,
		position,
		_can_place_extracted_resource
	)
	if not opened:
		_close_preview_after_extract = false
		if _resume_video_after_extract and _video_player != null and _video_player.stream != null:
			_video_player.paused = false
		_resume_video_after_extract = false
	return opened


func _on_extract_workspace_closed() -> void:
	var close_parent: bool = _close_preview_after_extract
	_close_preview_after_extract = false
	if close_parent:
		# Direct Extract from Board/Notes uses Resource Preview only as the shared
		# workspace host. Return to the invoking surface instead of leaving an
		# intermediate preview the player never asked to open.
		_resume_video_after_extract = false
		_extract_source_asset_id = ""
		if visible:
			close_preview()
		return
	if visible and asset_id == _extract_source_asset_id and _resume_video_after_extract and _video_player != null and _video_player.stream != null:
		_video_player.paused = false
		set_process(true)
	_resume_video_after_extract = false
	_extract_source_asset_id = ""


func _on_extract_workspace_place_requested(resource_id: String) -> void:
	place_resource_requested.emit(resource_id)


func _on_extract_workspace_info_requested(message: String) -> void:
	info_requested.emit(message)


func _on_extract_workspace_error_requested(message: String) -> void:
	error_requested.emit(message)


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or is_extract_editor_open() or event is not InputEventKey:
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	if key_event.alt_pressed and key_event.keycode == KEY_LEFT:
		if action_resource_previous():
			get_viewport().set_input_as_handled()
		return
	if key_event.alt_pressed and key_event.keycode == KEY_RIGHT:
		if action_resource_next():
			get_viewport().set_input_as_handled()
		return
	if key_event.keycode == KEY_ESCAPE:
		close_preview()
		get_viewport().set_input_as_handled()
	elif key_event.keycode == KEY_SPACE and (_kind == AssetKinds.VIDEO or _kind == AssetKinds.AUDIO):
		_toggle_play()
		get_viewport().set_input_as_handled()


func _on_backdrop_input(event: InputEvent) -> void:
	if is_extract_editor_open():
		return
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		if mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_LEFT:
			close_preview()
