# SPDX-License-Identifier: GPL-3.0-or-later
class_name VideoExtractEditor
extends Control

signal closed
signal frame_extract_requested(asset_id: String, timestamp_seconds: float)
signal clip_extract_requested(asset_id: String, start_seconds: float, end_seconds: float)
signal save_requested(artifact: TransientArtifact, display_name: String)
signal place_requested(artifact: TransientArtifact, display_name: String)
signal motor_value_requested(target: int)
signal artifact_discard_requested(artifact: TransientArtifact)
signal source_preview_requested(timestamp_seconds: float)

const MIN_CLIP_SECONDS: float = 0.10
const PREVIEW_MIN_HEIGHT: float = 300.0
const NATIVE_SCRUB_PULSE_MSEC: int = 90
const NATIVE_SCRUB_MUTE_DB: float = -80.0

enum Mode {
	FRAME,
	CLIP,
}

enum MotorTarget {
	FRAME_POSITION,
	CLIP_START,
	CLIP_END,
}

var media: VideoMediaService
var _mode: Mode = Mode.FRAME
var _asset_id: String = ""
var _display_name: String = ""
var _source_path: String = ""
var _duration: float = 0.0
var _position: float = 0.0
var _clip_start: float = 0.0
var _clip_end: float = 0.0
var _artifact: TransientArtifact
var _busy: bool = false
var _can_place: bool = false
var _previous_focus: Control
var _previewing_selection: bool = false
var _range_warning_until_msec: int = 0
var _result_duration: float = 0.0
var _native_scrub_pulse_active: bool = false
var _native_scrub_pulse_until_msec: int = 0
var _native_scrub_restore_volume_db: float = 0.0
var _source_metadata: Dictionary = {}
var _native_source_available: bool = false

var _panel: PanelContainer
var _title: Label
var _subtitle: Label
var _phase_label: Label
var _preview_aspect: AspectRatioContainer
var _source_video: VideoStreamPlayer
var _source_scrub_image: TextureRect
var _result_image: TextureRect
var _result_video: VideoStreamPlayer
var _scrub_badge_panel: PanelContainer
var _scrub_badge_label: Label
var _transport_panel: PanelContainer
var _transport: HBoxContainer
var _seek: HSlider
var _time_label: Label
var _range_control: VideoExtractRangeControl
var _selection_controls: HBoxContainer
var _range_labels: Label
var _validation_label: Label
var _status_label: Label
var _progress: ProgressBar
var _extract_button: Button
var _save_button: Button
var _place_button: Button
var _reset_button: Button
var _play_button: Button
var _set_start_button: Button
var _set_end_button: Button
var _motor_position_button: Button
var _motor_start_button: Button
var _motor_end_button: Button


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_as_relative = false
	z_index = 2550
	_build_ui()
	set_process(false)
	NotLightL10n.connect_locale_changed(_on_locale_changed)


func configure(video_media: VideoMediaService) -> void:
	if media != null:
		if media.playback_variant_changed.is_connected(_on_playback_variant_changed):
			media.playback_variant_changed.disconnect(_on_playback_variant_changed)
		if media.metadata_ready.is_connected(_on_source_metadata_ready):
			media.metadata_ready.disconnect(_on_source_metadata_ready)
	media = video_media
	if media != null:
		if not media.playback_variant_changed.is_connected(_on_playback_variant_changed):
			media.playback_variant_changed.connect(_on_playback_variant_changed)
		if not media.metadata_ready.is_connected(_on_source_metadata_ready):
			media.metadata_ready.connect(_on_source_metadata_ready)


func open_editor(
	mode: Mode,
	asset_id: String,
	display_name: String,
	source_path: String,
	metadata: Dictionary,
	position_seconds: float,
	can_place: bool
) -> bool:
	if media == null or asset_id.is_empty() or source_path.is_empty() or not FileAccess.file_exists(source_path):
		return false
	_mode = mode
	_asset_id = asset_id
	_display_name = display_name.strip_edges()
	_source_path = source_path
	_source_metadata = metadata.duplicate(true)
	_duration = maxf(0.0, float(metadata.get("duration", 0.0)))
	_position = clampf(position_seconds, 0.0, _duration if _duration > 0.0 else maxf(position_seconds, 1.0))
	_clip_start = maxf(0.0, _position - 2.5)
	_clip_end = minf(_duration, _position + 2.5) if _duration > 0.0 else _position + 5.0
	if _clip_end - _clip_start < MIN_CLIP_SECONDS:
		_clip_start = 0.0
		_clip_end = _duration if _duration > MIN_CLIP_SECONDS else 1.0
	_can_place = can_place
	_artifact = null
	_result_duration = 0.0
	_busy = false
	_previewing_selection = false
	_range_warning_until_msec = 0
	_previous_focus = get_viewport().gui_get_focus_owner()
	_prepare_source_preview(_source_metadata)
	_refresh_mode_ui()
	visible = true
	move_to_front()
	set_process(true)
	grab_focus()
	return true


func close_editor() -> void:
	if not visible:
		return
	_stop_preview_players()
	visible = false
	set_process(false)
	if _previous_focus != null and is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree():
		_previous_focus.grab_focus()
	_previous_focus = null
	closed.emit()


func is_open() -> bool:
	return visible


func get_mode() -> Mode:
	return _mode


func get_source_asset_id() -> String:
	return _asset_id


func get_current_position() -> float:
	return _position


func get_clip_start() -> float:
	return _clip_start


func get_clip_end() -> float:
	return _clip_end


func get_duration() -> float:
	return _duration


func is_preview_playing() -> bool:
	var player: VideoStreamPlayer = _active_video()
	return player != null and player.is_playing() and not player.paused and not (player == _source_video and _native_scrub_pulse_active)


func has_result() -> bool:
	return _artifact != null and _artifact.is_valid()


func get_artifact() -> TransientArtifact:
	return _artifact


func is_busy() -> bool:
	return _busy


func can_execute() -> bool:
	if _busy or has_result() or _duration <= 0.0:
		return false
	return _mode == Mode.FRAME or _clip_end - _clip_start >= MIN_CLIP_SECONDS


func set_busy(busy: bool, status_key: String = "") -> void:
	_busy = busy
	_progress.visible = busy
	_progress.value = 0.0 if busy else _progress.value
	if not status_key.is_empty():
		_status_label.text = NotLightL10n.text(status_key)
	_refresh_action_states()


func set_progress(progress: float) -> void:
	_progress.visible = true
	_progress.value = clampf(progress, 0.0, 1.0) * 100.0


func show_error(message: String) -> void:
	_busy = false
	_progress.visible = false
	_status_label.text = message
	_validation_label.text = message
	_validation_label.visible = true
	_refresh_action_states()


func show_artifact(artifact: TransientArtifact) -> void:
	_busy = false
	_progress.visible = false
	_artifact = artifact
	_previewing_selection = false
	_source_video.stop()
	_source_video.visible = false
	_source_scrub_image.visible = false
	_result_image.visible = false
	_result_video.stop()
	_result_video.stream = null
	_result_video.visible = false
	_scrub_badge_panel.visible = false
	_result_duration = 0.0
	if artifact != null and artifact.kind == AssetKinds.IMAGE:
		var image: Image = Image.new()
		if image.load(artifact.file_path) == OK and not image.is_empty():
			_result_image.texture = ImageTexture.create_from_image(image)
			_result_image.visible = true
	elif artifact != null and artifact.kind == AssetKinds.VIDEO:
		_result_duration = maxf(0.0, float(artifact.metadata.get("duration", 0.0)))
		var stream: VideoStream = media.create_playback_stream(artifact.file_path)
		if stream != null:
			_result_video.stream = stream
			_result_video.visible = true
			_result_video.play()
			_result_video.paused = false
			if _result_duration <= 0.0:
				_result_duration = maxf(0.0, _result_video.get_stream_length())
	var width: int = int(artifact.metadata.get("width", 0)) if artifact != null else 0
	var height: int = int(artifact.metadata.get("height", 0)) if artifact != null else 0
	if width > 0 and height > 0:
		_preview_aspect.ratio = float(width) / float(height)
	_phase_label.text = NotLightL10n.text("extract.phase.result")
	_status_label.text = NotLightL10n.text("extract.status.preview_result")
	_refresh_result_ui()
	_refresh_action_states()


func clear_result() -> void:
	if _artifact != null:
		artifact_discard_requested.emit(_artifact)
	_artifact = null
	_result_duration = 0.0
	_result_image.texture = null
	_result_image.visible = false
	_result_video.stop()
	_result_video.stream = null
	_result_video.visible = false
	_scrub_badge_panel.visible = true
	_scrub_badge_label.text = _format_time(_position)
	_source_video.visible = true
	_prepare_source_stream(_source_metadata)
	_refresh_mode_ui()
	_seek_to(_position)
	_status_label.text = NotLightL10n.text("extract.status.choose_frame" if _mode == Mode.FRAME else "extract.status.choose_clip")
	_refresh_action_states()


func save_result() -> bool:
	if not has_result() or _busy:
		return false
	_save_result()
	return true


func place_result() -> bool:
	if not has_result() or _busy or not _can_place:
		return false
	_place_result()
	return true


func edit_result_again() -> bool:
	if not has_result() or _busy:
		return false
	clear_result()
	return true


func can_place_result() -> bool:
	return has_result() and _can_place and not _busy


func show_source_preview(image: Image, timestamp_seconds: float) -> void:
	if image == null or image.is_empty() or has_result() or not visible:
		return
	# Never let a late paused-scrub sidecar frame cover live playback. The
	# VideoStreamPlayer owns the surface while it is actively decoding.
	if _source_video != null and _source_video.is_playing() and not _source_video.paused and not _native_scrub_pulse_active:
		return
	if absf(timestamp_seconds - _position) > 0.18:
		return
	_source_scrub_image.texture = ImageTexture.create_from_image(image)
	_source_scrub_image.visible = true
	_scrub_badge_panel.visible = true
	_scrub_badge_label.text = _format_time(timestamp_seconds)


func clear_source_preview() -> void:
	if _source_scrub_image != null:
		_source_scrub_image.visible = false


func execute_current() -> bool:
	if not can_execute():
		_show_range_error_if_needed()
		return false
	if _mode == Mode.FRAME:
		frame_extract_requested.emit(_asset_id, _position)
	else:
		clip_extract_requested.emit(_asset_id, _clip_start, _clip_end)
	return true


func toggle_preview_playback() -> bool:
	_cancel_native_scrub_pulse()
	var player: VideoStreamPlayer = _active_video()
	if player == null or player.stream == null:
		return false
	var will_play: bool = player.paused or not player.is_playing()
	if player == _source_video and _mode == Mode.CLIP and will_play:
		if _position < _clip_start or _position >= _clip_end:
			_seek_to(_clip_start)
	if player.paused:
		player.paused = false
	elif player.is_playing():
		player.paused = true
	else:
		player.play()
	if player == _source_video and _mode == Mode.CLIP:
		_previewing_selection = player.is_playing() and not player.paused
	if player == _source_video:
		if player.is_playing() and not player.paused:
			_source_scrub_image.visible = false
			_scrub_badge_panel.visible = false
		else:
			_scrub_badge_panel.visible = true
			_scrub_badge_label.text = _format_time(_position)
			_request_source_preview()
	_refresh_play_button()
	return true


func set_motor_value(target: MotorTarget, value: float, show_error_on_invalid: bool = true) -> bool:
	match target:
		MotorTarget.FRAME_POSITION:
			_seek_to(value)
			return true
		MotorTarget.CLIP_START:
			if _clip_end - value < MIN_CLIP_SECONDS:
				if show_error_on_invalid:
					_show_range_error()
				return false
			_clip_start = clampf(value, 0.0, _duration)
			_range_control.set_start_time(_clip_start)
			_seek_to(_clip_start)
			_refresh_range_text()
			return true
		MotorTarget.CLIP_END:
			if value - _clip_start < MIN_CLIP_SECONDS:
				if show_error_on_invalid:
					_show_range_error()
				return false
			_clip_end = clampf(value, 0.0, _duration)
			_range_control.set_end_time(_clip_end)
			_seek_to(_clip_end)
			_refresh_range_text()
			return true
	return false


func _build_ui() -> void:
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = NotLightTheme.semantic_color("background")
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	_panel = PanelContainer.new()
	_panel.anchor_left = 0.07
	_panel.anchor_top = 0.055
	_panel.anchor_right = 0.93
	_panel.anchor_bottom = 0.945
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(NotLightTheme.semantic_color("surface"), 0.985)
	style.border_color = Color(NotLightTheme.semantic_color("border_strong"), 0.92)
	style.set_border_width_all(1)
	style.corner_radius_top_left = 20
	style.corner_radius_top_right = 20
	style.corner_radius_bottom_left = 20
	style.corner_radius_bottom_right = 20
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.46)
	style.shadow_size = 28
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_bottom", 20)
	_panel.add_child(margin)

	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root.add_child(header)
	var titles: VBoxContainer = VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(titles)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 24)
	titles.add_child(_title)
	_subtitle = Label.new()
	_subtitle.add_theme_color_override("font_color", NotLightTheme.semantic_color("text_muted"))
	_subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	titles.add_child(_subtitle)
	_phase_label = Label.new()
	_phase_label.theme_type_variation = "CaptionStrongLabel"
	_phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phase_label.custom_minimum_size = Vector2(170.0, 32.0)
	header.add_child(_phase_label)
	var close_button: Button = Button.new()
	close_button.icon = preload("res://assets/icons/close.svg")
	NotLightL10n.bind_tooltip(close_button, "common.close")
	close_button.theme_type_variation = "IconButton"
	close_button.custom_minimum_size = Vector2(42.0, 42.0)
	close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_button.pressed.connect(close_editor)
	header.add_child(close_button)

	var preview_frame: PanelContainer = PanelContainer.new()
	preview_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_frame.custom_minimum_size = Vector2(0.0, PREVIEW_MIN_HEIGHT)
	var preview_style: StyleBoxFlat = StyleBoxFlat.new()
	preview_style.bg_color = Color(0.006, 0.007, 0.009, 1.0)
	preview_style.corner_radius_top_left = 14
	preview_style.corner_radius_top_right = 14
	preview_style.corner_radius_bottom_left = 14
	preview_style.corner_radius_bottom_right = 14
	preview_frame.add_theme_stylebox_override("panel", preview_style)
	root.add_child(preview_frame)
	_preview_aspect = AspectRatioContainer.new()
	_preview_aspect.ratio = 16.0 / 9.0
	_preview_aspect.stretch_mode = AspectRatioContainer.STRETCH_FIT
	_preview_aspect.alignment_horizontal = AspectRatioContainer.ALIGNMENT_CENTER
	_preview_aspect.alignment_vertical = AspectRatioContainer.ALIGNMENT_CENTER
	preview_frame.add_child(_preview_aspect)
	var preview_surface: Control = Control.new()
	_preview_aspect.add_child(preview_surface)
	_source_video = VideoStreamPlayer.new()
	_source_video.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_source_video.expand = true
	_source_video.loop = true
	_source_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_surface.add_child(_source_video)
	_source_video.add_to_group(AppAudioService.FOREGROUND_MEDIA_GROUP)
	_source_scrub_image = TextureRect.new()
	_source_scrub_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_source_scrub_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_source_scrub_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_source_scrub_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_source_scrub_image.visible = false
	preview_surface.add_child(_source_scrub_image)
	_result_image = TextureRect.new()
	_result_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_result_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_result_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result_image.visible = false
	preview_surface.add_child(_result_image)
	_result_video = VideoStreamPlayer.new()
	_result_video.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result_video.expand = true
	_result_video.loop = true
	_result_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result_video.visible = false
	preview_surface.add_child(_result_video)
	_result_video.add_to_group(AppAudioService.FOREGROUND_MEDIA_GROUP)

	_scrub_badge_panel = PanelContainer.new()
	_scrub_badge_panel.theme_type_variation = "MediaScrubPill"
	_scrub_badge_panel.anchor_left = 0.5
	_scrub_badge_panel.anchor_top = 1.0
	_scrub_badge_panel.anchor_right = 0.5
	_scrub_badge_panel.anchor_bottom = 1.0
	_scrub_badge_panel.offset_left = -58.0
	_scrub_badge_panel.offset_top = -48.0
	_scrub_badge_panel.offset_right = 58.0
	_scrub_badge_panel.offset_bottom = -16.0
	_scrub_badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scrub_badge_panel.visible = false
	preview_surface.add_child(_scrub_badge_panel)
	_scrub_badge_label = Label.new()
	_scrub_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_scrub_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_scrub_badge_label.add_theme_color_override("font_color", Color.WHITE)
	_scrub_badge_label.add_theme_font_size_override("font_size", 13)
	_scrub_badge_panel.add_child(_scrub_badge_label)

	_transport_panel = PanelContainer.new()
	_transport_panel.theme_type_variation = "MediaTransportPanel"
	_transport_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	root.add_child(_transport_panel)
	_transport = HBoxContainer.new()
	_transport.add_theme_constant_override("separation", 10)
	_transport.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_transport_panel.add_child(_transport)
	_play_button = Button.new()
	_play_button.icon = preload("res://assets/icons/feed_play.svg")
	NotLightL10n.bind_tooltip(_play_button, "feed.play_pause")
	_play_button.theme_type_variation = "MediaPrimaryIconButton"
	_play_button.custom_minimum_size = Vector2(40.0, 38.0)
	_play_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_play_button.pressed.connect(toggle_preview_playback)
	_transport.add_child(_play_button)
	_seek = HSlider.new()
	_seek.min_value = 0.0
	_seek.max_value = 1.0
	_seek.step = 0.01
	_seek.scrollable = false
	_seek.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seek.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_seek.custom_minimum_size = Vector2(120.0, 28.0)
	_seek.value_changed.connect(_on_seek_changed)
	_transport.add_child(_seek)
	_time_label = Label.new()
	_time_label.custom_minimum_size = Vector2(140.0, 0.0)
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_time_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_time_label.theme_type_variation = "CaptionStrongLabel"
	_time_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_transport.add_child(_time_label)
	_motor_position_button = Button.new()
	_motor_position_button.icon = preload("res://assets/icons/seek.svg")
	NotLightL10n.bind_tooltip(_motor_position_button, "extract.motor.position")
	_motor_position_button.theme_type_variation = "MediaIconButton"
	_motor_position_button.custom_minimum_size = Vector2(40.0, 38.0)
	_motor_position_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_motor_position_button.pressed.connect(_request_motor.bind(MotorTarget.FRAME_POSITION))
	_transport.add_child(_motor_position_button)

	_range_control = VideoExtractRangeControl.new()
	_range_control.range_changed.connect(_on_range_changed)
	_range_control.invalid_range_requested.connect(_show_range_error)
	_range_control.handle_previewed.connect(_on_range_handle_previewed)
	_range_control.playhead_requested.connect(_on_range_playhead_requested)
	NotLightL10n.bind_tooltip(_range_control, "extract.clip.range_hint")
	root.add_child(_range_control)
	_selection_controls = HBoxContainer.new()
	_selection_controls.add_theme_constant_override("separation", 8)
	_selection_controls.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	root.add_child(_selection_controls)
	_range_labels = Label.new()
	_range_labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_range_labels.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_range_labels.theme_type_variation = "CaptionStrongLabel"
	_selection_controls.add_child(_range_labels)
	_set_start_button = Button.new()
	NotLightL10n.bind_text(_set_start_button, "extract.clip.set_start")
	NotLightL10n.bind_tooltip(_set_start_button, "extract.clip.set_start_tip")
	_set_start_button.theme_type_variation = "GhostButton"
	_set_start_button.custom_minimum_size = Vector2(0.0, 36.0)
	_set_start_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_set_start_button.pressed.connect(_set_start_from_playhead)
	_selection_controls.add_child(_set_start_button)
	_motor_start_button = Button.new()
	_motor_start_button.icon = preload("res://assets/icons/seek.svg")
	NotLightL10n.bind_tooltip(_motor_start_button, "extract.motor.start")
	_motor_start_button.theme_type_variation = "MediaIconButton"
	_motor_start_button.custom_minimum_size = Vector2(38.0, 36.0)
	_motor_start_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_motor_start_button.pressed.connect(_request_motor.bind(MotorTarget.CLIP_START))
	_selection_controls.add_child(_motor_start_button)
	_set_end_button = Button.new()
	NotLightL10n.bind_text(_set_end_button, "extract.clip.set_end")
	NotLightL10n.bind_tooltip(_set_end_button, "extract.clip.set_end_tip")
	_set_end_button.theme_type_variation = "GhostButton"
	_set_end_button.custom_minimum_size = Vector2(0.0, 36.0)
	_set_end_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_set_end_button.pressed.connect(_set_end_from_playhead)
	_selection_controls.add_child(_set_end_button)
	_motor_end_button = Button.new()
	_motor_end_button.icon = preload("res://assets/icons/seek.svg")
	NotLightL10n.bind_tooltip(_motor_end_button, "extract.motor.end")
	_motor_end_button.theme_type_variation = "MediaIconButton"
	_motor_end_button.custom_minimum_size = Vector2(38.0, 36.0)
	_motor_end_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_motor_end_button.pressed.connect(_request_motor.bind(MotorTarget.CLIP_END))
	_selection_controls.add_child(_motor_end_button)

	_validation_label = Label.new()
	_validation_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_validation_label.add_theme_color_override("font_color", Color("#ff6b75"))
	_validation_label.visible = false
	root.add_child(_validation_label)

	var footer: HBoxContainer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	root.add_child(footer)
	_status_label = Label.new()
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.add_theme_color_override("font_color", NotLightTheme.semantic_color("text_muted"))
	_status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	footer.add_child(_status_label)
	_progress = ProgressBar.new()
	_progress.min_value = 0.0
	_progress.max_value = 100.0
	_progress.show_percentage = false
	_progress.custom_minimum_size = Vector2(150.0, 12.0)
	_progress.visible = false
	footer.add_child(_progress)
	_reset_button = Button.new()
	NotLightL10n.bind_text(_reset_button, "extract.result.discard")
	_reset_button.theme_type_variation = "GhostButton"
	_reset_button.pressed.connect(clear_result)
	footer.add_child(_reset_button)
	_save_button = Button.new()
	NotLightL10n.bind_text(_save_button, "extract.result.save")
	_save_button.theme_type_variation = "PrimaryButton"
	_save_button.pressed.connect(_save_result)
	footer.add_child(_save_button)
	_place_button = Button.new()
	NotLightL10n.bind_text(_place_button, "extract.result.place")
	_place_button.theme_type_variation = "GhostButton"
	_place_button.pressed.connect(_place_result)
	footer.add_child(_place_button)
	_extract_button = Button.new()
	_extract_button.theme_type_variation = "PrimaryButton"
	_extract_button.pressed.connect(execute_current)
	footer.add_child(_extract_button)


func _prepare_source_preview(metadata: Dictionary) -> void:
	var width: int = int(metadata.get("width", 0))
	var height: int = int(metadata.get("height", 0))
	if width > 0 and height > 0:
		_preview_aspect.ratio = float(width) / float(height)
	_seek.min_value = 0.0
	_seek.max_value = maxf(_duration, 1.0)
	_seek.set_value_no_signal(_position)
	_prepare_source_stream(metadata)
	_seek_to(_position)


func _prepare_source_stream(metadata: Dictionary = {}) -> void:
	_source_video.stop()
	_source_video.stream = null
	_native_source_available = false
	_source_video.visible = false
	_source_scrub_image.visible = false
	if media == null:
		return

	# Synthetic UI metadata (duration/aspect inferred from an existing surface) is
	# sufficient for the editor layout but not for decoder policy. Never attempt a
	# realtime stream until the shared VideoMediaService has an ffprobe-backed
	# record; otherwise an unsupported original can make the GDExtension print
	# "Decoder not found / null playback" before the compatibility lane is known.
	var effective_metadata: Dictionary = metadata.duplicate(true)
	if not bool(effective_metadata.get("ok", false)):
		var cached_metadata: Dictionary = media.get_cached_metadata(_asset_id)
		if not cached_metadata.is_empty():
			effective_metadata = cached_metadata
	if not bool(effective_metadata.get("ok", false)):
		media.request_metadata(_asset_id)
		return

	var plan: Dictionary = media.playback_plan(_asset_id, effective_metadata)
	if not bool(plan.get("ready", false)):
		return
	# playback_plan deliberately permits the original as a last-resort fallback
	# after a failed compatibility transcode. Extract has a deterministic FFmpeg
	# frame-preview path, so it can be stricter and avoid knowingly invoking a
	# decoder-risky original while still keeping the editor fully usable.
	if media.needs_playback_compatibility_variant(effective_metadata) and str(plan.get("reason", "")) == "original":
		return
	var playback_path: String = str(plan.get("path", ""))
	if playback_path.is_empty() or not FileAccess.file_exists(playback_path):
		return
	var stream: VideoStream = media.create_playback_stream(playback_path)
	if stream == null:
		return
	_source_video.stream = stream
	_source_video.visible = true
	_source_video.play()
	_source_video.paused = true
	_native_source_available = true


func _refresh_mode_ui() -> void:
	_title.text = NotLightL10n.text("extract.frame.title" if _mode == Mode.FRAME else "extract.clip.title")
	_phase_label.text = NotLightL10n.text("extract.phase.selection")
	_transport_panel.visible = true
	# Clip selection uses one trim timeline: Start, End and playhead share one track.
	# A second seek slider made the editing model unnecessarily ambiguous.
	_seek.visible = _mode == Mode.FRAME or has_result()
	_selection_controls.visible = _mode == Mode.CLIP and not has_result()
	_subtitle.text = _display_name
	_range_control.visible = _mode == Mode.CLIP and not has_result()
	_range_labels.visible = _mode == Mode.CLIP and not has_result()
	_set_start_button.visible = _mode == Mode.CLIP and not has_result()
	_set_end_button.visible = _mode == Mode.CLIP and not has_result()
	_motor_start_button.visible = _mode == Mode.CLIP and not has_result()
	_motor_end_button.visible = _mode == Mode.CLIP and not has_result()
	_motor_position_button.visible = _mode == Mode.FRAME and not has_result()
	_extract_button.text = NotLightL10n.text("extract.frame.execute" if _mode == Mode.FRAME else "extract.clip.execute")
	if _mode == Mode.CLIP:
		_range_control.configure(maxf(_duration, 1.0), _clip_start, _clip_end)
	_status_label.text = NotLightL10n.text("extract.status.choose_frame" if _mode == Mode.FRAME else "extract.status.choose_clip")
	_validation_label.visible = false
	_refresh_range_text()
	_refresh_time_label()
	_refresh_action_states()


func _refresh_action_states() -> void:
	_extract_button.visible = not has_result()
	_extract_button.disabled = not can_execute()
	_save_button.visible = has_result()
	_save_button.disabled = _busy
	_place_button.visible = has_result() and _can_place
	_place_button.disabled = _busy
	_reset_button.visible = has_result()
	_reset_button.disabled = _busy
	_seek.editable = not _busy and (not has_result() or (_artifact != null and _artifact.kind == AssetKinds.VIDEO))
	_range_control.mouse_filter = Control.MOUSE_FILTER_IGNORE if _busy or has_result() else Control.MOUSE_FILTER_STOP
	_set_start_button.disabled = _busy or has_result()
	_set_end_button.disabled = _busy or has_result()
	_motor_start_button.disabled = _busy or has_result()
	_motor_end_button.disabled = _busy or has_result()
	_motor_position_button.disabled = _busy or has_result()
	_play_button.disabled = _busy or (not has_result() and not _native_source_available)


func _process(_delta: float) -> void:
	_poll_native_scrub_pulse()
	var player: VideoStreamPlayer = _active_video()
	if player != null and player.stream != null:
		if player == _source_video and not _source_video.paused and not _native_scrub_pulse_active:
			_source_scrub_image.visible = false
			_scrub_badge_panel.visible = false
			_position = clampf(_source_video.stream_position, 0.0, _duration if _duration > 0.0 else _source_video.stream_position)
			if _mode == Mode.CLIP and _previewing_selection and _position >= _clip_end:
				_source_video.stream_position = _clip_start
				_position = _clip_start
			_seek.set_value_no_signal(_position)
			_range_control.set_playhead(_position)
			_refresh_time_label()
		elif player == _result_video and _result_video.visible and not _result_video.paused:
			var result_position: float = maxf(0.0, _result_video.stream_position)
			_seek.set_value_no_signal(minf(result_position, maxf(_result_duration, 1.0)))
			_refresh_time_label()
		_refresh_play_button()
	if _validation_label.visible and _range_warning_until_msec > 0 and Time.get_ticks_msec() >= _range_warning_until_msec:
		_validation_label.visible = false
		_range_warning_until_msec = 0


func _active_video() -> VideoStreamPlayer:
	if _result_video != null and _result_video.visible and _result_video.stream != null:
		return _result_video
	if _source_video != null and _source_video.visible and _source_video.stream != null:
		return _source_video
	return null


func _seek_to(seconds: float) -> void:
	_position = clampf(seconds, 0.0, _duration if _duration > 0.0 else maxf(seconds, 1.0))
	_seek.set_value_no_signal(_position)
	_range_control.set_playhead(_position)
	# Never leave a stale sidecar frame on screen while a newer timestamp is being
	# requested. The underlying VideoStreamPlayer gets the seek immediately; the
	# deterministic FFmpeg frame then replaces it as soon as it arrives.
	_source_scrub_image.visible = false
	_scrub_badge_panel.visible = true
	_scrub_badge_label.text = _format_time(_position) + "  ·  …"
	if _source_video.stream != null:
		# Some GDExtension video backends (including the current FFmpeg decoder) do
		# not decode a newly-seeked frame while VideoStreamPlayer is paused. Keep the
		# player briefly active and muted while the pointer/handle moves so the native
		# surface follows scrubbing immediately. The sidecar preview remains the exact
		# deterministic correction layer and wins when its requested frame arrives.
		_previewing_selection = false
		_source_video.stream_position = _position
		_start_native_scrub_pulse()
	_refresh_time_label()
	_refresh_play_button()
	_request_source_preview()


func _start_native_scrub_pulse() -> void:
	if _source_video == null or _source_video.stream == null:
		return
	if not _native_scrub_pulse_active:
		_native_scrub_restore_volume_db = _source_video.volume_db
	_native_scrub_pulse_active = true
	_native_scrub_pulse_until_msec = Time.get_ticks_msec() + NATIVE_SCRUB_PULSE_MSEC
	_source_video.volume_db = NATIVE_SCRUB_MUTE_DB
	_source_video.paused = false
	set_process(true)


func _poll_native_scrub_pulse() -> void:
	if not _native_scrub_pulse_active:
		return
	if _source_video == null or _source_video.stream == null or Time.get_ticks_msec() >= _native_scrub_pulse_until_msec:
		_cancel_native_scrub_pulse()


func _cancel_native_scrub_pulse() -> void:
	if not _native_scrub_pulse_active:
		return
	_native_scrub_pulse_active = false
	_native_scrub_pulse_until_msec = 0
	if _source_video != null:
		_source_video.paused = true
		_source_video.volume_db = _native_scrub_restore_volume_db
	_refresh_play_button()


func _on_seek_changed(value: float) -> void:
	if _busy:
		return
	if has_result():
		if _artifact != null and _artifact.kind == AssetKinds.VIDEO and _result_video.stream != null:
			_result_video.stream_position = clampf(value, 0.0, maxf(_result_duration, value))
			_refresh_time_label()
		return
	_seek_to(value)


func _on_range_changed(start_seconds: float, end_seconds: float) -> void:
	_clip_start = start_seconds
	_clip_end = end_seconds
	if _clip_end - _clip_start >= MIN_CLIP_SECONDS and _range_warning_until_msec > 0:
		_validation_label.visible = false
		_range_warning_until_msec = 0
	_refresh_range_text()
	_refresh_action_states()


func _on_range_handle_previewed(_handle: int, seconds: float) -> void:
	if not _busy and not has_result():
		_seek_to(seconds)


func _on_range_playhead_requested(seconds: float) -> void:
	if not _busy and not has_result():
		_seek_to(seconds)


func _set_start_from_playhead() -> void:
	if _clip_end - _position < MIN_CLIP_SECONDS:
		_show_range_error()
		return
	_clip_start = _position
	_range_control.set_start_time(_clip_start)
	_refresh_range_text()
	_refresh_action_states()


func _set_end_from_playhead() -> void:
	if _position - _clip_start < MIN_CLIP_SECONDS:
		_show_range_error()
		return
	_clip_end = _position
	_range_control.set_end_time(_clip_end)
	_refresh_range_text()
	_refresh_action_states()


func _show_range_error_if_needed() -> void:
	if _mode == Mode.CLIP and _clip_end - _clip_start < MIN_CLIP_SECONDS:
		_show_range_error()


func _show_range_error() -> void:
	_validation_label.text = NotLightL10n.text("extract.error.range")
	_validation_label.visible = true
	_range_warning_until_msec = Time.get_ticks_msec() + 2600


func _refresh_range_text() -> void:
	if _range_labels == null:
		return
	_range_labels.text = NotLightL10n.text("extract.clip.range", {
		"start": _format_time(_clip_start),
		"end": _format_time(_clip_end),
		"duration": _format_time(maxf(0.0, _clip_end - _clip_start)),
	})


func _refresh_time_label() -> void:
	if has_result() and _artifact != null and _artifact.kind == AssetKinds.VIDEO and _result_video != null:
		_time_label.text = NotLightL10n.text("ui.format.media_time_pair") % [_format_time(maxf(0.0, _result_video.stream_position)), _format_time(_result_duration)]
	else:
		_time_label.text = NotLightL10n.text("ui.format.media_time_pair") % [_format_time(_position), _format_time(_duration)]


func _refresh_play_button() -> void:
	var player: VideoStreamPlayer = _active_video()
	var playing: bool = player != null and player.is_playing() and not player.paused and not (player == _source_video and _native_scrub_pulse_active)
	_play_button.icon = preload("res://assets/icons/feed_pause.svg") if playing else preload("res://assets/icons/feed_play.svg")


func _refresh_result_ui() -> void:
	var is_video_result: bool = has_result() and _artifact != null and _artifact.kind == AssetKinds.VIDEO
	_transport_panel.visible = is_video_result
	_seek.visible = is_video_result
	_range_control.visible = false
	_selection_controls.visible = false
	_motor_position_button.visible = false
	if is_video_result:
		_seek.min_value = 0.0
		_seek.max_value = maxf(_result_duration, 1.0)
		_seek.set_value_no_signal(0.0)
		_refresh_time_label()


func _request_source_preview() -> void:
	if has_result() or _busy or _source_video == null or not _source_video.visible:
		return
	if _source_video.is_playing() and not _source_video.paused and not _native_scrub_pulse_active:
		return
	source_preview_requested.emit(_position)


func _request_motor(target: MotorTarget) -> void:
	motor_value_requested.emit(int(target))


func _save_result() -> void:
	if not has_result():
		return
	save_requested.emit(_artifact, _suggested_name())


func _place_result() -> void:
	if not has_result() or not _can_place:
		return
	place_requested.emit(_artifact, _suggested_name())


func _suggested_name() -> String:
	var base: String = _display_name.get_basename().strip_edges()
	if base.is_empty():
		base = NotLightL10n.text("asset.kind.video")
	if _mode == Mode.FRAME:
		return NotLightL10n.text("extract.name.frame", {"name": base, "time": _format_time(_position)})
	return NotLightL10n.text("extract.name.clip", {"name": base, "start": _format_time(_clip_start), "end": _format_time(_clip_end)})


func _stop_preview_players() -> void:
	_cancel_native_scrub_pulse()
	if _source_video != null:
		_source_video.stop()
		_source_video.stream = null
	_native_source_available = false
	if _result_video != null:
		_result_video.stop()
		_result_video.stream = null


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or event is not InputEventKey:
		return
	var key: InputEventKey = event as InputEventKey
	if not key.pressed or key.echo:
		return
	var handled: bool = true
	match key.keycode:
		KEY_ESCAPE:
			close_editor()
		KEY_I:
			if _mode == Mode.CLIP and not _busy and not has_result():
				_set_start_from_playhead()
			else:
				handled = false
		KEY_O:
			if _mode == Mode.CLIP and not _busy and not has_result():
				_set_end_from_playhead()
			else:
				handled = false
		KEY_LEFT:
			if not _busy and not has_result():
				_seek_to(_position - (0.5 if key.shift_pressed else 0.05))
			else:
				handled = false
		KEY_RIGHT:
			if not _busy and not has_result():
				_seek_to(_position + (0.5 if key.shift_pressed else 0.05))
			else:
				handled = false
		_:
			handled = false
	if handled:
		get_viewport().set_input_as_handled()


func _on_source_metadata_ready(changed_asset_id: String, metadata: Dictionary) -> void:
	if not visible or has_result() or changed_asset_id != _asset_id:
		return
	_source_metadata = metadata.duplicate(true)
	_prepare_source_stream(_source_metadata)
	if _native_source_available:
		_source_video.stream_position = _position
		_source_video.paused = true
	_refresh_action_states()


func _on_playback_variant_changed(changed_asset_id: String, _playback_path: String, _variant_name: String) -> void:
	if not visible or has_result() or changed_asset_id != _asset_id or _native_source_available:
		return
	_prepare_source_stream(_source_metadata)
	if _native_source_available:
		_source_video.stream_position = _position
		_source_video.paused = true
	_refresh_action_states()


func _on_locale_changed(_locale: String) -> void:
	NotLightL10n.refresh_tree(self)
	if visible:
		_refresh_mode_ui()


func _format_time(seconds: float) -> String:
	var total_msec: int = maxi(0, int(round(seconds * 1000.0)))
	var total_seconds: int = total_msec / 1000
	var millis: int = total_msec % 1000
	var hours: int = total_seconds / 3600
	var minutes: int = (total_seconds % 3600) / 60
	var secs: int = total_seconds % 60
	if hours > 0:
		return "%d:%02d:%02d.%03d" % [hours, minutes, secs, millis]
	return "%02d:%02d.%03d" % [minutes, secs, millis]
