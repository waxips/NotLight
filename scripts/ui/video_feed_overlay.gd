# SPDX-License-Identifier: GPL-3.0-or-later
class_name VideoFeedOverlay
extends Control

signal closed
signal info_requested(message: String)
signal error_requested(message: String)
signal place_resource_requested(asset_id: String)

const NAVIGATION_COOLDOWN_MS: int = 170
const PAN_THRESHOLD: float = 26.0
const DOUBLE_CLICK_DELAY_SECONDS: float = 0.22
const LIKE_COLOR: Color = Color("#ff3158")
const FEED_ICON_COLOR: Color = Color("#ffffff")
const FEED_ICON_DISABLED_COLOR: Color = Color(1.0, 1.0, 1.0, 0.36)
const BOTTOM_CHROME_HEIGHT: float = 112.0
const CHROME_IDLE_SECONDS: float = 2.35
const CHROME_HIDE_OFFSET: float = 18.0
const SIDE_ACTION_HIT_SIZE: float = 44.0
const SIDE_ACTION_ICON_SIZE: float = 25.0
const SIDE_ACTION_RIGHT_INSET: float = 22.0
const SIDE_ACTION_SEPARATION: float = 7.0
const AMBIENT_SAMPLE_INTERVAL_SECONDS: float = 0.72
const AMBIENT_BLEND_SPEED: float = 3.4
const ICON_HEART: Texture2D = preload("res://assets/icons/heart.svg")
const ICON_HEART_FILLED: Texture2D = preload("res://assets/icons/heart_filled.svg")
const ICON_SHARE: Texture2D = preload("res://assets/icons/share.svg")
const ICON_BACK: Texture2D = preload("res://assets/icons/feed_back.svg")
const ICON_PLAY: Texture2D = preload("res://assets/icons/feed_play.svg")
const ICON_PAUSE: Texture2D = preload("res://assets/icons/feed_pause.svg")
const ICON_VOLUME: Texture2D = preload("res://assets/icons/feed_volume.svg")
const ICON_MUTED: Texture2D = preload("res://assets/icons/feed_muted.svg")
const ICON_COPY: Texture2D = preload("res://assets/icons/copy.svg")
const ICON_EXTRACT: Texture2D = preload("res://assets/icons/extract.svg")

var library: AssetLibraryService
var media: VideoMediaService
var extract_service: VideoExtractService

var _queue: ResourceShuffleQueue = ResourceShuffleQueue.new()
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _previous_focus: Control
var _current_asset_id: String = ""
var _current_record: Dictionary = {}
var _duration: float = 0.0
var _remembered_volume: float = 0.82
var _user_seeking: bool = false
var _resume_after_seek: bool = false
var _scrub_assist: VideoScrubAssist
var _playback_generation: int = 0
var _last_navigation_ms: int = 0
var _pan_accumulator: float = 0.0
var _transitioning: bool = false
var _first_video_frame_visible: bool = false
var _pending_single_click: bool = false
var _open_serial: int = 0
var _last_open_order: PackedStringArray = PackedStringArray()

var _ambient: ColorRect
var _ambient_material: ShaderMaterial
var _media_layer: Control
var _aspect: AspectRatioContainer
var _media_surface: Control
var _thumbnail: TextureRect
var _video: VideoStreamPlayer
var _gesture_surface: Control
var _status_label: Label
var _title_label: Label
var _counter_label: Label
var _seek: HSlider
var _time_label: Label
var _play_button: Button
var _mute_button: Button
var _volume_slider: HSlider
var _side_actions: VBoxContainer
var _like_button: Button
var _like_icon: TextureRect
var _share_button: Button
var _share_panel: PanelContainer
var _bottom_chrome: PanelContainer
var _chrome_hide_timer: Timer
var _chrome_tween: Tween
var _ambient_sample_accumulator: float = 0.0
var _ambient_current_palette: Array[Color] = []
var _ambient_target_palette: Array[Color] = []
var _empty_state: CenterContainer
var _click_timer: Timer
var _heart_burst: TextureRect
var _extract_button: Button
var _extract_panel: PanelContainer
var _extract_workspace: VideoExtractWorkspace
var _motor_value_overlay: GestureValueOverlay
var _motor_value_target: int = 0
var _motor_original_value: float = 0.0
var _resume_feed_after_editor: bool = false
var _can_place_extracted_resource: bool = false

enum MotorValueTarget {
	NONE,
	FEED_SEEK,
}


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_as_relative = false
	z_index = 2400
	_random.randomize()
	_build_ui()
	_scrub_assist = VideoScrubAssist.new()
	_scrub_assist.name = "VideoScrubAssist"
	add_child(_scrub_assist)
	_scrub_assist.bind_player(_video)
	set_process(false)
	set_process_input(false)
	set_process_unhandled_key_input(false)
	NotLightL10n.connect_locale_changed(_on_locale_changed)


func configure(
	asset_library: AssetLibraryService,
	video_media: VideoMediaService,
	video_extract: VideoExtractService = null,
	can_place_extracted_resource: bool = false
) -> void:
	if library != null and library.asset_like_changed.is_connected(_on_asset_like_changed):
		library.asset_like_changed.disconnect(_on_asset_like_changed)
	if media != null:
		if media.metadata_ready.is_connected(_on_metadata_ready):
			media.metadata_ready.disconnect(_on_metadata_ready)
		if media.thumbnail_ready.is_connected(_on_thumbnail_ready):
			media.thumbnail_ready.disconnect(_on_thumbnail_ready)
		if media.playback_variant_changed.is_connected(_on_playback_variant_changed):
			media.playback_variant_changed.disconnect(_on_playback_variant_changed)
		if media.optimization_failed.is_connected(_on_optimization_failed):
			media.optimization_failed.disconnect(_on_optimization_failed)
	library = asset_library
	media = video_media
	extract_service = video_extract
	_can_place_extracted_resource = can_place_extracted_resource
	if library != null and not library.asset_like_changed.is_connected(_on_asset_like_changed):
		library.asset_like_changed.connect(_on_asset_like_changed)
	if media != null:
		if not media.metadata_ready.is_connected(_on_metadata_ready):
			media.metadata_ready.connect(_on_metadata_ready)
		if not media.thumbnail_ready.is_connected(_on_thumbnail_ready):
			media.thumbnail_ready.connect(_on_thumbnail_ready)
		if not media.playback_variant_changed.is_connected(_on_playback_variant_changed):
			media.playback_variant_changed.connect(_on_playback_variant_changed)
		if not media.optimization_failed.is_connected(_on_optimization_failed):
			media.optimization_failed.connect(_on_optimization_failed)
	if _extract_workspace != null:
		_extract_workspace.configure(extract_service, media)


func open_feed() -> bool:
	if library == null or not library.is_available() or media == null:
		error_requested.emit(NotLightL10n.text("feed.error.unavailable"))
		return false
	_previous_focus = get_viewport().gui_get_focus_owner()
	_rebuild_queue()
	visible = true
	move_to_front()
	set_process(true)
	set_process_input(true)
	set_process_unhandled_key_input(true)
	grab_focus()
	_pan_accumulator = 0.0
	_last_navigation_ms = 0
	_transitioning = false
	_media_layer.modulate = Color.WHITE
	_show_bottom_chrome(false)
	_note_chrome_activity()
	_media_layer.position = Vector2.ZERO
	if _queue.is_empty():
		_show_empty_state()
	else:
		_show_current_asset()
	return true


func close_feed() -> void:
	if not visible:
		return
	_playback_generation += 1
	if _scrub_assist != null:
		_scrub_assist.cancel()
	_pending_single_click = false
	if _click_timer != null:
		_click_timer.stop()
	if _video != null:
		_video.stop()
		_video.stream = null
	_current_asset_id = ""
	_current_record = {}
	_duration = 0.0
	_queue.clear()
	visible = false
	set_process(false)
	set_process_input(false)
	set_process_unhandled_key_input(false)
	if _chrome_hide_timer != null:
		_chrome_hide_timer.stop()
	_cancel_chrome_tween()
	if _share_panel != null:
		_share_panel.visible = false
	if _extract_panel != null:
		_extract_panel.visible = false
	if _extract_workspace != null and _extract_workspace.is_open():
		_extract_workspace.close_editor()
	if _motor_value_overlay != null and _motor_value_overlay.is_open():
		_motor_value_overlay.close_without_signal()
	if _previous_focus != null and is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree():
		_previous_focus.grab_focus()
	_previous_focus = null
	closed.emit()


func is_open() -> bool:
	return visible


func get_current_asset_id() -> String:
	return _current_asset_id


func is_current_liked() -> bool:
	return bool(_current_record.get("liked", false))


func is_current_playing() -> bool:
	return _video != null and _video.stream != null and _video.is_playing() and not _video.paused


func can_navigate() -> bool:
	return _queue.size() > 1


func action_close() -> bool:
	if not visible:
		return false
	close_feed()
	return true


func action_next() -> bool:
	return _request_navigation(1)


func action_previous() -> bool:
	return _request_navigation(-1)


func action_toggle_playback() -> bool:
	if not visible or _video == null or _video.stream == null:
		return false
	_toggle_playback()
	return true


func action_toggle_like() -> bool:
	if not visible or _current_asset_id.is_empty():
		return false
	return _set_current_liked(not is_current_liked(), true)


func can_use_global_pie() -> bool:
	if not visible or (_motor_value_overlay != null and _motor_value_overlay.is_open()):
		return false
	return not is_extract_editor_open() or (_extract_workspace != null and _extract_workspace.can_use_global_pie())


func apply_interaction_context(context: InteractionContext) -> void:
	if context == null:
		return
	context.selected_resource_id = _current_asset_id
	context.selected_resource_kind = AssetKinds.VIDEO if not _current_asset_id.is_empty() else AssetKinds.OTHER
	context.feed_resource_liked = is_current_liked()
	context.feed_playing = is_current_playing()
	context.feed_can_navigate = can_navigate()
	context.feed_duration = _duration
	context.feed_position = _current_playback_position()
	context.video_extract_available = extract_service != null and extract_service.is_available()
	if is_extract_editor_open():
		_extract_workspace.apply_interaction_context(context)
	else:
		context.surface = InteractionContext.Surface.FEED


func is_extract_editor_open() -> bool:
	return _extract_workspace != null and _extract_workspace.is_open()


func action_adjust_seek() -> bool:
	if not visible or is_extract_editor_open() or _duration <= 0.0 or _motor_value_overlay == null:
		return false
	_motor_value_target = MotorValueTarget.FEED_SEEK
	_motor_original_value = _current_playback_position()
	if _scrub_assist != null:
		_scrub_assist.begin()
	_motor_value_overlay.open_media_time("feed.seek", _duration, _motor_original_value, 0.05)
	return true


func action_open_extract_frame() -> bool:
	return _open_extract_editor(VideoExtractEditor.Mode.FRAME)


func action_open_extract_clip() -> bool:
	return _open_extract_editor(VideoExtractEditor.Mode.CLIP)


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


func _build_ui() -> void:
	_ambient = ColorRect.new()
	_ambient.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ambient.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader: Shader = load("res://assets/shaders/feed_ambient_gradient.gdshader") as Shader
	_ambient_material = ShaderMaterial.new()
	_ambient_material.shader = shader
	_ambient.material = _ambient_material
	add_child(_ambient)
	_apply_palette(VideoPaletteExtractor.default_palette())

	_media_layer = Control.new()
	_media_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_media_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_media_layer)

	_aspect = AspectRatioContainer.new()
	_aspect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_aspect.ratio = 16.0 / 9.0
	_aspect.stretch_mode = AspectRatioContainer.STRETCH_FIT
	_aspect.alignment_horizontal = AspectRatioContainer.ALIGNMENT_CENTER
	_aspect.alignment_vertical = AspectRatioContainer.ALIGNMENT_CENTER
	_aspect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_media_layer.add_child(_aspect)

	_media_surface = Control.new()
	_media_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aspect.add_child(_media_surface)

	_thumbnail = TextureRect.new()
	_thumbnail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_thumbnail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_thumbnail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_thumbnail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_media_surface.add_child(_thumbnail)

	_video = VideoStreamPlayer.new()
	_video.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_video.expand = true
	_video.loop = true
	_video.volume = _remembered_volume
	_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_video.finished.connect(_on_video_finished)
	_media_surface.add_child(_video)
	_video.add_to_group(AppAudioService.FOREGROUND_MEDIA_GROUP)

	_gesture_surface = Control.new()
	_gesture_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gesture_surface.mouse_filter = Control.MOUSE_FILTER_STOP
	_gesture_surface.gui_input.connect(_on_gesture_surface_input)
	add_child(_gesture_surface)

	_build_bottom_controls()
	_build_side_actions()
	_build_empty_state()
	_build_heart_burst()
	_build_extract_workspace()
	_build_motor_value_overlay()

	_click_timer = Timer.new()
	_click_timer.one_shot = true
	_click_timer.wait_time = DOUBLE_CLICK_DELAY_SECONDS
	_click_timer.timeout.connect(_commit_single_click)
	add_child(_click_timer)


func _build_bottom_controls() -> void:
	_bottom_chrome = PanelContainer.new()
	_bottom_chrome.anchor_left = 0.0
	_bottom_chrome.anchor_top = 1.0
	_bottom_chrome.anchor_right = 1.0
	_bottom_chrome.anchor_bottom = 1.0
	_bottom_chrome.offset_top = -BOTTOM_CHROME_HEIGHT
	_bottom_chrome.offset_bottom = 0.0
	_bottom_chrome.mouse_filter = Control.MOUSE_FILTER_STOP
	var bottom_style: StyleBoxFlat = StyleBoxFlat.new()
	bottom_style.bg_color = Color(0.004, 0.006, 0.007, 0.90)
	bottom_style.border_width_top = 1
	bottom_style.border_color = Color(1.0, 1.0, 1.0, 0.16)
	bottom_style.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	bottom_style.shadow_size = 16
	bottom_style.shadow_offset = Vector2(0.0, -4.0)
	_bottom_chrome.add_theme_stylebox_override("panel", bottom_style)
	add_child(_bottom_chrome)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_top", 7)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_bottom", 10)
	_bottom_chrome.add_child(margin)

	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 5)
	margin.add_child(root)

	_seek = HSlider.new()
	_seek.min_value = 0.0
	_seek.max_value = 1.0
	_seek.step = 0.01
	_seek.scrollable = false
	_seek.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seek.custom_minimum_size = Vector2(0.0, 18.0)
	_seek.drag_started.connect(_on_seek_drag_started)
	_seek.drag_ended.connect(_on_seek_drag_ended)
	_seek.value_changed.connect(_on_seek_value_changed)
	_style_feed_slider(_seek)
	root.add_child(_seek)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	root.add_child(row)

	var exit_button: Button = Button.new()
	exit_button.icon = ICON_BACK
	NotLightL10n.bind_text(exit_button, "feed.exit")
	NotLightL10n.bind_tooltip(exit_button, "feed.exit_help")
	exit_button.theme_type_variation = "VideoOverlayButton"
	exit_button.custom_minimum_size = Vector2(108.0, 40.0)
	_style_feed_chrome_button(exit_button, 20)
	exit_button.pressed.connect(close_feed)
	row.add_child(exit_button)

	_play_button = Button.new()
	_play_button.icon = ICON_PLAY
	NotLightL10n.bind_tooltip(_play_button, "feed.play_pause")
	_play_button.theme_type_variation = "VideoOverlayPrimaryButton"
	_play_button.custom_minimum_size = Vector2(44.0, 40.0)
	_style_feed_chrome_button(_play_button, 22)
	_play_button.pressed.connect(_toggle_playback)
	row.add_child(_play_button)

	_mute_button = Button.new()
	_mute_button.icon = ICON_VOLUME
	NotLightL10n.bind_tooltip(_mute_button, "audio.player.sound")
	_mute_button.theme_type_variation = "VideoOverlayButton"
	_mute_button.custom_minimum_size = Vector2(44.0, 40.0)
	_style_feed_chrome_button(_mute_button, 22)
	_mute_button.pressed.connect(_toggle_mute)
	row.add_child(_mute_button)

	_volume_slider = HSlider.new()
	_volume_slider.min_value = 0.0
	_volume_slider.max_value = 1.0
	_volume_slider.step = 0.01
	_volume_slider.value = _remembered_volume
	_volume_slider.scrollable = false
	_volume_slider.custom_minimum_size = Vector2(118.0, 22.0)
	_volume_slider.value_changed.connect(_on_volume_changed)
	_style_feed_slider(_volume_slider)
	row.add_child(_volume_slider)

	var text_box: VBoxContainer = VBoxContainer.new()
	text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_box.add_theme_constant_override("separation", 0)
	row.add_child(text_box)

	_title_label = Label.new()
	_title_label.theme_type_variation = "VideoOverlayLabel"
	_title_label.add_theme_font_size_override("font_size", 15)
	_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_box.add_child(_title_label)

	_status_label = Label.new()
	_status_label.theme_type_variation = "VideoOverlayMutedLabel"
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_box.add_child(_status_label)

	_time_label = Label.new()
	_time_label.text = NotLightL10n.text("ui.format.media_time_pair") % [NotLightL10n.text("ui.format.time_zero"), NotLightL10n.text("ui.format.time_zero")]
	_time_label.theme_type_variation = "VideoOverlayLabel"
	_time_label.custom_minimum_size = Vector2(126.0, 0.0)
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_time_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_time_label)

	_counter_label = Label.new()
	_counter_label.theme_type_variation = "VideoOverlayMutedLabel"
	_counter_label.custom_minimum_size = Vector2(72.0, 0.0)
	_counter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_counter_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_counter_label)

	_chrome_hide_timer = Timer.new()
	_chrome_hide_timer.one_shot = true
	_chrome_hide_timer.wait_time = CHROME_IDLE_SECONDS
	_chrome_hide_timer.timeout.connect(_on_chrome_hide_timeout)
	add_child(_chrome_hide_timer)


func _build_side_actions() -> void:
	_side_actions = VBoxContainer.new()
	var actions: VBoxContainer = _side_actions
	actions.anchor_left = 1.0
	actions.anchor_top = 0.50
	actions.anchor_right = 1.0
	actions.anchor_bottom = 0.50
	actions.add_theme_constant_override("separation", int(SIDE_ACTION_SEPARATION))
	actions.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(actions)
	_layout_side_actions()
	if not resized.is_connected(_layout_side_actions):
		resized.connect(_layout_side_actions)

	_like_button = _make_floating_icon_button("feed.like")
	_like_icon = _attach_floating_icon(_like_button, ICON_HEART)
	_like_button.pressed.connect(action_toggle_like)
	actions.add_child(_like_button)

	_share_button = _make_floating_icon_button("feed.share")
	_attach_floating_icon(_share_button, ICON_SHARE)
	_share_button.pressed.connect(_toggle_share_panel)
	actions.add_child(_share_button)

	_extract_button = _make_floating_icon_button("extract.open")
	_attach_floating_icon(_extract_button, ICON_EXTRACT)
	_extract_button.pressed.connect(_toggle_extract_panel)
	actions.add_child(_extract_button)

	_build_share_panel()
	_build_extract_panel()


func _build_share_panel() -> void:
	_share_panel = PanelContainer.new()
	_share_panel.anchor_left = 1.0
	_share_panel.anchor_top = 0.5
	_share_panel.anchor_right = 1.0
	_share_panel.anchor_bottom = 0.5
	_share_panel.offset_left = -390.0
	_share_panel.offset_top = -2.0
	_share_panel.offset_right = -82.0
	_share_panel.offset_bottom = 112.0
	_share_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_share_panel.visible = false
	var panel_style: StyleBoxFlat = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.015, 0.018, 0.022, 0.94)
	panel_style.corner_radius_top_left = 14
	panel_style.corner_radius_top_right = 14
	panel_style.corner_radius_bottom_left = 14
	panel_style.corner_radius_bottom_right = 14
	panel_style.border_width_left = 1
	panel_style.border_width_top = 1
	panel_style.border_width_right = 1
	panel_style.border_width_bottom = 1
	panel_style.border_color = Color(1.0, 1.0, 1.0, 0.18)
	panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.46)
	panel_style.shadow_size = 14
	panel_style.shadow_offset = Vector2(0.0, 5.0)
	_share_panel.add_theme_stylebox_override("panel", panel_style)
	add_child(_share_panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	_share_panel.add_child(margin)
	var content: VBoxContainer = VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	margin.add_child(content)

	var copy_sha: Button = Button.new()
	copy_sha.icon = ICON_COPY
	NotLightL10n.bind_text(copy_sha, "pie.action.copy_sha")
	copy_sha.theme_type_variation = "VideoOverlayButton"
	copy_sha.alignment = HORIZONTAL_ALIGNMENT_LEFT
	copy_sha.custom_minimum_size = Vector2(0.0, 42.0)
	_style_feed_chrome_button(copy_sha, 19)
	copy_sha.pressed.connect(_copy_current_sha)
	content.add_child(copy_sha)

	var copy_reference: Button = Button.new()
	copy_reference.icon = ICON_COPY
	NotLightL10n.bind_text(copy_reference, "pie.action.copy_markdown_reference")
	copy_reference.theme_type_variation = "VideoOverlayButton"
	copy_reference.alignment = HORIZONTAL_ALIGNMENT_LEFT
	copy_reference.custom_minimum_size = Vector2(0.0, 42.0)
	_style_feed_chrome_button(copy_reference, 19)
	copy_reference.pressed.connect(_copy_current_reference)
	content.add_child(copy_reference)


func _build_empty_state() -> void:
	_empty_state = CenterContainer.new()
	_empty_state.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_empty_state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_empty_state.visible = false
	add_child(_empty_state)
	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = "FloatingPanel"
	panel.custom_minimum_size = Vector2(480.0, 220.0)
	_empty_state.add_child(panel)
	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_bottom", 24)
	panel.add_child(margin)
	var content: VBoxContainer = VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	margin.add_child(content)
	var icon: TextureRect = TextureRect.new()
	icon.texture = load("res://assets/icons/feed.svg") as Texture2D
	icon.custom_minimum_size = Vector2(54.0, 54.0)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.modulate = NotLightTheme.semantic_color("accent")
	content.add_child(icon)
	var title: Label = Label.new()
	NotLightL10n.bind_text(title, "feed.empty_title")
	title.theme_type_variation = "TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)
	var description: Label = Label.new()
	NotLightL10n.bind_text(description, "feed.empty_description")
	description.theme_type_variation = "BodyMutedLabel"
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(description)
	var exit_button: Button = Button.new()
	NotLightL10n.bind_text(exit_button, "feed.exit")
	exit_button.theme_type_variation = "PrimaryButton"
	exit_button.custom_minimum_size = Vector2(160.0, 42.0)
	exit_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	exit_button.pressed.connect(close_feed)
	content.add_child(exit_button)


func _build_heart_burst() -> void:
	_heart_burst = TextureRect.new()
	_heart_burst.texture = ICON_HEART_FILLED
	_heart_burst.custom_minimum_size = Vector2(112.0, 112.0)
	_heart_burst.size = Vector2(112.0, 112.0)
	_heart_burst.pivot_offset = _heart_burst.size * 0.5
	_heart_burst.set_anchors_preset(Control.PRESET_CENTER)
	_heart_burst.position = Vector2(-56.0, -56.0)
	_heart_burst.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_heart_burst.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_heart_burst.modulate = Color(LIKE_COLOR, 0.0)
	_heart_burst.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_heart_burst)


func _make_floating_icon_button(tooltip_key: String) -> Button:
	var button: Button = Button.new()
	button.custom_minimum_size = Vector2(SIDE_ACTION_HIT_SIZE, SIDE_ACTION_HIT_SIZE)
	# The SVGs keep a high intrinsic resolution, while the viewport-facing hit target
	# is intentionally compact. Clipping guarantees hover animation can never leak
	# outside the safe action column on narrow windows or high DPI scaling.
	button.clip_contents = true
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	NotLightL10n.bind_tooltip(button, tooltip_key)
	var empty_style: StyleBoxEmpty = StyleBoxEmpty.new()
	button.add_theme_stylebox_override("normal", empty_style)
	button.add_theme_stylebox_override("hover", empty_style)
	button.add_theme_stylebox_override("pressed", empty_style)
	button.add_theme_stylebox_override("focus", empty_style)
	button.add_theme_stylebox_override("disabled", empty_style)
	button.mouse_entered.connect(_on_floating_button_hover.bind(button, true))
	button.mouse_exited.connect(_on_floating_button_hover.bind(button, false))
	return button


func _attach_floating_icon(button: Button, texture: Texture2D) -> TextureRect:
	# Keep both icon layers strictly inside the hit target. The previous center-anchor
	# + absolute-position combination could be resolved differently after DPI/layout
	# changes and let a 96 px SVG's visual layer escape the right edge of the Feed.
	var inset: float = (SIDE_ACTION_HIT_SIZE - SIDE_ACTION_ICON_SIZE) * 0.5
	var shadow: TextureRect = TextureRect.new()
	shadow.texture = texture
	shadow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shadow.offset_left = inset + 1.5
	shadow.offset_top = inset + 2.0
	shadow.offset_right = -inset + 1.5
	shadow.offset_bottom = -inset + 2.0
	shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shadow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	shadow.modulate = Color(0.0, 0.0, 0.0, 0.54)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.name = "IconShadow"
	button.add_child(shadow)

	var icon_view: TextureRect = TextureRect.new()
	icon_view.texture = texture
	icon_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon_view.offset_left = inset
	icon_view.offset_top = inset
	icon_view.offset_right = -inset
	icon_view.offset_bottom = -inset
	icon_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_view.modulate = FEED_ICON_COLOR
	icon_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_view.name = "Icon"
	button.add_child(icon_view)
	# Scaling around the centre keeps hover affordance symmetric instead of pushing
	# the icon towards the viewport edge. The rect is deterministic from the inset.
	var icon_extent: float = SIDE_ACTION_ICON_SIZE * 0.5
	icon_view.pivot_offset = Vector2(icon_extent, icon_extent)
	shadow.pivot_offset = Vector2(icon_extent, icon_extent)
	return icon_view


func _layout_side_actions() -> void:
	if _side_actions == null:
		return
	var safe_right: float = SIDE_ACTION_RIGHT_INSET if size.x >= 360.0 else 12.0
	var stack_height: float = SIDE_ACTION_HIT_SIZE * 3.0 + SIDE_ACTION_SEPARATION * 2.0
	_side_actions.offset_right = -safe_right
	_side_actions.offset_left = _side_actions.offset_right - SIDE_ACTION_HIT_SIZE
	_side_actions.offset_top = -stack_height * 0.5
	_side_actions.offset_bottom = stack_height * 0.5


func _on_floating_button_hover(button: Button, hovered: bool) -> void:
	var target_scale: Vector2 = Vector2(1.08, 1.08) if hovered else Vector2.ONE
	var icon_view: TextureRect = button.get_node_or_null("Icon") as TextureRect
	var shadow: TextureRect = button.get_node_or_null("IconShadow") as TextureRect
	if icon_view != null:
		icon_view.scale = target_scale
	if shadow != null:
		shadow.scale = target_scale


func _build_extract_panel() -> void:
	_extract_panel = PanelContainer.new()
	_extract_panel.anchor_left = 1.0
	_extract_panel.anchor_top = 0.5
	_extract_panel.anchor_right = 1.0
	_extract_panel.anchor_bottom = 0.5
	_extract_panel.offset_left = -390.0
	_extract_panel.offset_top = 98.0
	_extract_panel.offset_right = -82.0
	_extract_panel.offset_bottom = 226.0
	_extract_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_extract_panel.visible = false
	var panel_style: StyleBoxFlat = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.015, 0.018, 0.022, 0.95)
	panel_style.corner_radius_top_left = 14
	panel_style.corner_radius_top_right = 14
	panel_style.corner_radius_bottom_left = 14
	panel_style.corner_radius_bottom_right = 14
	panel_style.border_color = Color(1.0, 1.0, 1.0, 0.14)
	panel_style.set_border_width_all(1)
	_extract_panel.add_theme_stylebox_override("panel", panel_style)
	add_child(_extract_panel)
	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 10)
	_extract_panel.add_child(margin)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	margin.add_child(column)
	var frame_button: Button = Button.new()
	frame_button.icon = preload("res://assets/icons/image.svg")
	NotLightL10n.bind_text(frame_button, "extract.frame.action")
	frame_button.pressed.connect(action_open_extract_frame)
	column.add_child(frame_button)
	var clip_button: Button = Button.new()
	clip_button.icon = preload("res://assets/icons/video.svg")
	NotLightL10n.bind_text(clip_button, "extract.clip.action")
	clip_button.pressed.connect(action_open_extract_clip)
	column.add_child(clip_button)


func _build_extract_workspace() -> void:
	_extract_workspace = VideoExtractWorkspace.new()
	_extract_workspace.name = "FeedVideoExtractWorkspace"
	_extract_workspace.configure(extract_service, media)
	_extract_workspace.closed.connect(_on_extract_workspace_closed)
	_extract_workspace.place_resource_requested.connect(_on_extract_workspace_place_requested)
	_extract_workspace.info_requested.connect(_on_extract_workspace_info_requested)
	_extract_workspace.error_requested.connect(_on_extract_workspace_error_requested)
	add_child(_extract_workspace)


func _build_motor_value_overlay() -> void:
	_motor_value_overlay = GestureValueOverlay.new()
	_motor_value_overlay.name = "FeedMotorGestureValueOverlay"
	_motor_value_overlay.z_index = 2700
	_motor_value_overlay.value_previewed.connect(_on_motor_value_previewed)
	_motor_value_overlay.value_committed.connect(_on_motor_value_committed)
	_motor_value_overlay.value_cancelled.connect(_on_motor_value_cancelled)
	add_child(_motor_value_overlay)


func _style_feed_chrome_button(button: Button, icon_width: int) -> void:
	button.add_theme_constant_override("icon_max_width", icon_width)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_color_override("font_focus_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", FEED_ICON_DISABLED_COLOR)
	_set_button_icon_tint(button, FEED_ICON_COLOR)


func _set_button_icon_tint(button: Button, color: Color) -> void:
	button.add_theme_color_override("icon_normal_color", color)
	button.add_theme_color_override("icon_hover_color", color)
	button.add_theme_color_override("icon_hover_pressed_color", color)
	button.add_theme_color_override("icon_pressed_color", color)
	button.add_theme_color_override("icon_focus_color", color)
	button.add_theme_color_override("icon_disabled_color", Color(color, 0.36))


func _style_feed_slider(slider: HSlider) -> void:
	var track: StyleBoxFlat = StyleBoxFlat.new()
	track.bg_color = Color(1.0, 1.0, 1.0, 0.24)
	track.corner_radius_top_left = 3
	track.corner_radius_top_right = 3
	track.corner_radius_bottom_left = 3
	track.corner_radius_bottom_right = 3
	track.content_margin_top = 2.0
	track.content_margin_bottom = 2.0
	var fill: StyleBoxFlat = track.duplicate() as StyleBoxFlat
	fill.bg_color = Color(NotLightTheme.semantic_color("accent"), 0.98)
	var fill_hover: StyleBoxFlat = fill.duplicate() as StyleBoxFlat
	fill_hover.bg_color = NotLightTheme.semantic_color("accent").lightened(0.10)
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill_hover)


func _set_playback_button_state(playing: bool) -> void:
	if _play_button == null:
		return
	_play_button.icon = ICON_PAUSE if playing else ICON_PLAY


func _refresh_mute_button() -> void:
	if _mute_button == null or _volume_slider == null:
		return
	var muted: bool = float(_volume_slider.value) <= 0.001
	_mute_button.icon = ICON_MUTED if muted else ICON_VOLUME


func _orders_match(first: PackedStringArray, second: PackedStringArray) -> bool:
	if first.size() != second.size():
		return false
	for index: int in range(first.size()):
		if first[index] != second[index]:
			return false
	return true


func _seed_queue_for_open() -> void:
	_open_serial += 1
	var wall_clock_usec: int = int(Time.get_unix_time_from_system() * 1000000.0)
	var monotonic_usec: int = Time.get_ticks_usec()
	var instance_entropy: int = int(get_instance_id())
	_random.seed = wall_clock_usec ^ monotonic_usec ^ instance_entropy ^ (_open_serial << 17)


func _rebuild_queue() -> void:
	var ids: PackedStringArray = PackedStringArray()
	for record: Dictionary in library.list_assets("", AssetKinds.VIDEO, AssetLibraryService.FOLDER_ANY, AssetLibraryService.USAGE_ALL):
		var asset_id: String = str(record.get("id", "")).strip_edges()
		if not asset_id.is_empty():
			ids.append(asset_id)
	_seed_queue_for_open()
	_queue.rebuild(ids, _random)
	if _queue.size() > 1 and _orders_match(_queue.snapshot(), _last_open_order):
		_queue.rotate_order(_random.randi_range(1, _queue.size() - 1))
	_last_open_order = _queue.snapshot()


func _show_empty_state() -> void:
	_current_asset_id = ""
	_current_record = {}
	_duration = 0.0
	if _video != null:
		_video.stop()
		_video.stream = null
	if _thumbnail != null:
		_thumbnail.texture = null
	_empty_state.visible = true
	_media_layer.visible = false
	if _side_actions != null:
		_side_actions.visible = false
	_title_label.text = NotLightL10n.text("feed.title")
	NotLightL10n.bind_text(_status_label, "feed.empty_status")
	_counter_label.text = "0 / 0"
	_seek.set_value_no_signal(0.0)
	_seek.max_value = 1.0
	_set_video_controls_enabled(false)
	_refresh_like_ui()
	_apply_palette(VideoPaletteExtractor.default_palette())


func _show_current_asset() -> void:
	var asset_id: String = _queue.current()
	if asset_id.is_empty():
		_show_empty_state()
		return
	var record: Dictionary = library.get_asset(asset_id)
	if record.is_empty() or int(record.get("kind", AssetKinds.OTHER)) != AssetKinds.VIDEO:
		_remove_unavailable_current_and_continue()
		return
	_current_asset_id = asset_id
	_current_record = record
	_duration = 0.0
	_first_video_frame_visible = false
	_empty_state.visible = false
	_media_layer.visible = true
	if _side_actions != null:
		_side_actions.visible = true
		_side_actions.modulate.a = 1.0
		_side_actions.mouse_filter = Control.MOUSE_FILTER_PASS
	_title_label.text = str(record.get("display_name", NotLightL10n.text("asset.kind.video")))
	_counter_label.text = "%d / %d" % [_queue.index() + 1, _queue.size()]
	_set_video_controls_enabled(true)
	_seek.set_value_no_signal(0.0)
	_seek.max_value = 1.0
	_time_label.text = NotLightL10n.text("ui.format.media_time_pair") % [NotLightL10n.text("ui.format.time_zero"), NotLightL10n.text("ui.format.time_zero")]
	_refresh_like_ui()
	_refresh_thumbnail_and_palette()
	_apply_metadata(media.get_cached_metadata(asset_id))
	_apply_playback_plan(media.get_cached_metadata(asset_id))
	_prewarm_neighbors()


func _remove_unavailable_current_and_continue() -> void:
	# Catalog mutation can race with an already-open Feed. Rebuild from the current
	# durable Library rather than keeping a dead ID in the closed loop.
	_rebuild_queue()
	if _queue.is_empty():
		_show_empty_state()
	else:
		_show_current_asset()


func _refresh_thumbnail_and_palette() -> void:
	if media == null or _current_asset_id.is_empty():
		_thumbnail.texture = null
		_apply_palette(VideoPaletteExtractor.default_palette())
		return
	var texture: Texture2D = media.get_thumbnail(_current_asset_id)
	_thumbnail.texture = texture
	_thumbnail.visible = texture != null
	if texture != null:
		var texture_size: Vector2 = texture.get_size()
		if texture_size.y > 0.0:
			_aspect.ratio = clampf(texture_size.x / texture_size.y, 0.20, 5.0)
		_apply_palette(VideoPaletteExtractor.from_texture(texture))
	else:
		_apply_palette(VideoPaletteExtractor.default_palette())
		media.request_thumbnail(_current_asset_id)


func _apply_palette(palette: Array[Color]) -> void:
	var safe: Array[Color] = palette
	if safe.size() < 3:
		safe = VideoPaletteExtractor.default_palette()
	_ambient_current_palette = [safe[0], safe[1], safe[2]]
	_ambient_target_palette = [safe[0], safe[1], safe[2]]
	_ambient_sample_accumulator = 0.0
	_apply_ambient_shader_palette(_ambient_current_palette)


func _set_ambient_target(palette: Array[Color]) -> void:
	if palette.size() < 3:
		return
	_ambient_target_palette = [palette[0], palette[1], palette[2]]
	if _ambient_current_palette.size() < 3:
		_ambient_current_palette = [palette[0], palette[1], palette[2]]


func _update_dynamic_ambient(delta: float, texture: Texture2D) -> void:
	if texture == null or _ambient_material == null:
		return
	_ambient_sample_accumulator += maxf(0.0, delta)
	if _ambient_sample_accumulator >= AMBIENT_SAMPLE_INTERVAL_SECONDS:
		_ambient_sample_accumulator = fmod(_ambient_sample_accumulator, AMBIENT_SAMPLE_INTERVAL_SECONDS)
		_set_ambient_target(VideoPaletteExtractor.from_texture(texture))
	if _ambient_current_palette.size() < 3 or _ambient_target_palette.size() < 3:
		return
	var blend: float = 1.0 - exp(-AMBIENT_BLEND_SPEED * maxf(0.0, delta))
	for index: int in range(3):
		_ambient_current_palette[index] = _ambient_current_palette[index].lerp(_ambient_target_palette[index], blend)
	_apply_ambient_shader_palette(_ambient_current_palette)


func _apply_ambient_shader_palette(palette: Array[Color]) -> void:
	if _ambient_material == null or palette.size() < 3:
		return
	_ambient_material.set_shader_parameter("color_a", palette[0])
	_ambient_material.set_shader_parameter("color_b", palette[1])
	_ambient_material.set_shader_parameter("color_center", palette[2])


func _apply_metadata(metadata: Dictionary) -> void:
	if metadata.is_empty():
		NotLightL10n.bind_text(_status_label, "video.playback.checking")
		return
	_duration = maxf(0.0, float(metadata.get("duration", 0.0)))
	if _duration > 0.0:
		_seek.max_value = _duration
	var width: int = int(metadata.get("width", 0))
	var height: int = int(metadata.get("height", 0))
	if width > 0 and height > 0:
		_aspect.ratio = clampf(float(width) / float(height), 0.20, 5.0)
	NotLightL10n.bind_text(_status_label, "feed.status.playing")


func _apply_playback_plan(metadata: Dictionary = {}) -> void:
	if media == null or _current_asset_id.is_empty():
		return
	_playback_generation += 1
	var generation: int = _playback_generation
	_video.stop()
	_video.stream = null
	_set_playback_button_state(false)
	var plan: Dictionary = media.playback_plan(_current_asset_id, metadata)
	if bool(plan.get("ready", false)):
		_load_stream(str(plan.get("path", "")), generation)
		return
	var reason: String = str(plan.get("reason", ""))
	if reason == "metadata":
		NotLightL10n.bind_text(_status_label, "video.playback.checking")
	elif reason == "compatibility":
		NotLightL10n.bind_text(_status_label, "video.playback.preparing_compatibility")
	else:
		NotLightL10n.bind_text(_status_label, "feed.error.playback")


func _load_stream(path: String, generation: int) -> void:
	if generation != _playback_generation or not visible:
		return
	if path.is_empty() or not FileAccess.file_exists(path):
		NotLightL10n.bind_text(_status_label, "feed.error.playback")
		return
	var stream: VideoStream = media.create_playback_stream(path)
	if stream == null:
		NotLightL10n.bind_text(_status_label, "feed.error.decoder")
		return
	_video.stream = stream
	call_deferred("_start_playback", generation)


func _start_playback(generation: int) -> void:
	if generation != _playback_generation or not visible or _video.stream == null:
		return
	_video.play()
	_video.paused = true
	var metadata: Dictionary = media.get_cached_metadata(_current_asset_id) if media != null else {}
	var delay: float = media.playback_warmup_seconds(metadata) if media != null else 0.18
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	if generation != _playback_generation or not visible or _video.stream == null:
		return
	_video.paused = false
	_set_playback_button_state(true)
	NotLightL10n.bind_text(_status_label, "feed.status.playing")
	_note_chrome_activity()


func _prewarm_neighbors() -> void:
	if media == null or _queue.is_empty():
		return
	var seen: Dictionary = {}
	for delta: int in [-1, 1]:
		var neighbor_id: String = _queue.peek(delta)
		if neighbor_id.is_empty() or neighbor_id == _current_asset_id or seen.has(neighbor_id):
			continue
		seen[neighbor_id] = true
		media.request_metadata(neighbor_id)
		media.request_thumbnail(neighbor_id)


func _request_navigation(direction: int) -> bool:
	if not visible or _queue.is_empty() or _transitioning:
		return false
	var now_ms: int = Time.get_ticks_msec()
	if _last_navigation_ms > 0 and now_ms - _last_navigation_ms < NAVIGATION_COOLDOWN_MS:
		return false
	_last_navigation_ms = now_ms
	_transition_to(direction)
	return true


func _transition_to(direction: int) -> void:
	_transitioning = true
	_hide_share_panel()
	_hide_extract_panel()
	_pending_single_click = false
	if _click_timer != null:
		_click_timer.stop()
	var fade_out: Tween = create_tween()
	fade_out.set_parallel(true)
	fade_out.tween_property(_media_layer, "modulate:a", 0.0, 0.09)
	fade_out.tween_property(_media_layer, "position:y", -28.0 * float(direction), 0.09)
	await fade_out.finished
	if not visible:
		_transitioning = false
		return
	if direction > 0:
		_queue.next()
	else:
		_queue.previous()
	_media_layer.position.y = 28.0 * float(direction)
	_show_current_asset()
	var fade_in: Tween = create_tween()
	fade_in.set_parallel(true)
	fade_in.tween_property(_media_layer, "modulate:a", 1.0, 0.12)
	fade_in.tween_property(_media_layer, "position:y", 0.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await fade_in.finished
	_transitioning = false


func _toggle_playback() -> void:
	if _video == null or _video.stream == null:
		return
	if _video.paused:
		_video.paused = false
		_set_playback_button_state(true)
		NotLightL10n.bind_text(_status_label, "feed.status.playing")
	elif _video.is_playing():
		_video.paused = true
		_set_playback_button_state(false)
		NotLightL10n.bind_text(_status_label, "feed.status.paused")
	else:
		_video.play()
		_set_playback_button_state(true)
		NotLightL10n.bind_text(_status_label, "feed.status.playing")
	_note_chrome_activity()


func _set_current_liked(liked: bool, animate: bool) -> bool:
	if library == null or _current_asset_id.is_empty():
		return false
	if not library.set_asset_liked(_current_asset_id, liked):
		error_requested.emit(library.get_last_error())
		return false
	_current_record["liked"] = liked
	_refresh_like_ui()
	if liked and animate:
		_show_heart_burst()
	return true


func _set_video_controls_enabled(enabled: bool) -> void:
	if _seek != null:
		_seek.editable = enabled
	if _play_button != null:
		_play_button.disabled = not enabled
	if _mute_button != null:
		_mute_button.disabled = not enabled
	if _volume_slider != null:
		_volume_slider.editable = enabled
	if _like_button != null:
		_like_button.disabled = not enabled
	if _share_button != null:
		_share_button.disabled = not enabled
	if _extract_button != null:
		_extract_button.disabled = not enabled or extract_service == null or not extract_service.is_available()


func _refresh_like_ui() -> void:
	if _like_button == null or _like_icon == null:
		return
	var liked: bool = is_current_liked()
	_like_icon.texture = ICON_HEART_FILLED if liked else ICON_HEART
	_like_icon.modulate = LIKE_COLOR if liked else FEED_ICON_COLOR
	var shadow: TextureRect = _like_button.get_node_or_null("IconShadow") as TextureRect
	if shadow != null:
		shadow.texture = _like_icon.texture
	NotLightL10n.bind_tooltip(_like_button, "feed.unlike" if liked else "feed.like")


func _show_heart_burst() -> void:
	if _heart_burst == null:
		return
	_heart_burst.modulate = Color(LIKE_COLOR, 0.0)
	_heart_burst.scale = Vector2(0.58, 0.58)
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(_heart_burst, "modulate:a", 0.94, 0.10)
	tween.tween_property(_heart_burst, "scale", Vector2(1.12, 1.12), 0.13).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tween.finished
	if not visible:
		return
	var fade: Tween = create_tween()
	fade.set_parallel(true)
	fade.tween_property(_heart_burst, "modulate:a", 0.0, 0.22)
	fade.tween_property(_heart_burst, "scale", Vector2(1.32, 1.32), 0.22)


func _toggle_extract_panel() -> void:
	if _extract_panel == null or _current_asset_id.is_empty():
		return
	_hide_share_panel()
	_extract_panel.visible = not _extract_panel.visible
	_note_chrome_activity()


func _hide_extract_panel() -> bool:
	if _extract_panel == null or not _extract_panel.visible:
		return false
	_extract_panel.visible = false
	_note_chrome_activity()
	return true


func _toggle_share_panel() -> void:
	if _share_panel == null or _current_asset_id.is_empty():
		return
	_hide_extract_panel()
	_share_panel.visible = not _share_panel.visible
	_note_chrome_activity()


func _hide_share_panel() -> bool:
	if _share_panel == null or not _share_panel.visible:
		return false
	_share_panel.visible = false
	_note_chrome_activity()
	return true


func _copy_current_sha() -> void:
	if _current_asset_id.is_empty():
		return
	var hash_sha256: String = str(_current_record.get("hash_sha256", "")).strip_edges().to_lower()
	if not hash_sha256.is_empty() and ClipboardService.copy_text(hash_sha256):
		info_requested.emit(NotLightL10n.text("pie.feedback.sha_copied"))
	else:
		error_requested.emit(NotLightL10n.text("feed.error.share"))
	_hide_share_panel()


func _copy_current_reference() -> void:
	if _current_asset_id.is_empty():
		return
	var hash_sha256: String = str(_current_record.get("hash_sha256", "")).strip_edges().to_lower()
	var reference: String = ResourceReferenceFormatter.markdown_embed(hash_sha256)
	if not reference.is_empty() and ClipboardService.copy_text(reference):
		info_requested.emit(NotLightL10n.text("pie.feedback.markdown_reference_copied"))
	else:
		error_requested.emit(NotLightL10n.text("feed.error.share"))
	_hide_share_panel()


func _on_gesture_surface_input(event: InputEvent) -> void:
	if not visible or _empty_state.visible or is_extract_editor_open():
		return
	if event is InputEventMouseButton:
		var mouse: InputEventMouseButton = event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_WHEEL_DOWN and mouse.pressed:
			if _request_navigation(1):
				_gesture_surface.accept_event()
			return
		if mouse.button_index == MOUSE_BUTTON_WHEEL_UP and mouse.pressed:
			if _request_navigation(-1):
				_gesture_surface.accept_event()
			return
		if mouse.button_index == MOUSE_BUTTON_LEFT and mouse.pressed:
			if _hide_share_panel() or _hide_extract_panel():
				_pending_single_click = false
				_click_timer.stop()
				_gesture_surface.accept_event()
				return
			if mouse.double_click:
				_pending_single_click = false
				_click_timer.stop()
				_set_current_liked(true, true)
				_gesture_surface.accept_event()
			else:
				_pending_single_click = true
				_click_timer.start()
				_gesture_surface.accept_event()
	elif event is InputEventPanGesture:
		var pan: InputEventPanGesture = event as InputEventPanGesture
		_pan_accumulator += pan.delta.y
		if absf(_pan_accumulator) >= PAN_THRESHOLD:
			var direction: int = 1 if _pan_accumulator > 0.0 else -1
			_pan_accumulator = 0.0
			if _request_navigation(direction):
				_gesture_surface.accept_event()


func _commit_single_click() -> void:
	if not _pending_single_click or not visible:
		return
	_pending_single_click = false
	_toggle_playback()
	_note_chrome_activity()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseMotion or event is InputEventMouseButton or event is InputEventPanGesture:
		_note_chrome_activity()
	elif event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		if key.pressed and not key.echo:
			_note_chrome_activity()


func _note_chrome_activity() -> void:
	if not visible or _bottom_chrome == null:
		return
	_show_bottom_chrome(true)
	_show_side_actions(true)
	if _chrome_hide_timer != null:
		_chrome_hide_timer.start()


func _show_bottom_chrome(animated: bool) -> void:
	if _bottom_chrome == null:
		return
	_cancel_chrome_tween()
	_bottom_chrome.mouse_filter = Control.MOUSE_FILTER_STOP
	if not animated:
		_bottom_chrome.modulate.a = 1.0
		_bottom_chrome.position.y = 0.0
		return
	if _bottom_chrome.modulate.a >= 0.995 and absf(_bottom_chrome.position.y) <= 0.5:
		return
	_chrome_tween = create_tween()
	_chrome_tween.set_parallel(true)
	_chrome_tween.tween_property(_bottom_chrome, "modulate:a", 1.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_chrome_tween.tween_property(_bottom_chrome, "position:y", 0.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _show_side_actions(animated: bool) -> void:
	if _side_actions == null or _empty_state == null or _empty_state.visible:
		return
	_side_actions.visible = true
	_side_actions.mouse_filter = Control.MOUSE_FILTER_PASS
	if not animated:
		_side_actions.modulate.a = 1.0
		return
	if _side_actions.modulate.a < 0.995:
		var tween: Tween = create_tween()
		tween.tween_property(_side_actions, "modulate:a", 1.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _on_chrome_hide_timeout() -> void:
	if not visible or _bottom_chrome == null:
		return
	if not is_current_playing() or _user_seeking or is_extract_editor_open() or (_share_panel != null and _share_panel.visible) or (_extract_panel != null and _extract_panel.visible):
		return
	_cancel_chrome_tween()
	_bottom_chrome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _side_actions != null:
		_side_actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chrome_tween = create_tween()
	_chrome_tween.set_parallel(true)
	_chrome_tween.tween_property(_bottom_chrome, "modulate:a", 0.0, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_chrome_tween.tween_property(_bottom_chrome, "position:y", CHROME_HIDE_OFFSET, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if _side_actions != null:
		_chrome_tween.tween_property(_side_actions, "modulate:a", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _cancel_chrome_tween() -> void:
	if _chrome_tween != null:
		_chrome_tween.kill()
		_chrome_tween = null


func _process(delta: float) -> void:
	if not visible or _video == null or _video.stream == null or is_extract_editor_open():
		return
	if _duration <= 0.0:
		var stream_length: float = maxf(0.0, _video.get_stream_length())
		if stream_length > 0.0:
			_duration = stream_length
			_seek.max_value = stream_length
	var texture: Texture2D = _video.get_video_texture()
	if texture != null:
		var frame_size: Vector2 = texture.get_size()
		if frame_size.y > 0.0:
			_aspect.ratio = clampf(frame_size.x / frame_size.y, 0.20, 5.0)
		if not _first_video_frame_visible:
			_first_video_frame_visible = true
			_thumbnail.visible = false
		_update_dynamic_ambient(delta, texture)
	if not _user_seeking:
		var position: float = maxf(0.0, _video.stream_position)
		if _duration <= 0.0:
			_seek.max_value = maxf(1.0, position + 1.0)
		_seek.set_value_no_signal(minf(position, _seek.max_value))
		_time_label.text = NotLightL10n.text("ui.format.media_time_pair") % [_format_time(position), _format_time(_duration)]


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or is_extract_editor_open() or event is not InputEventKey:
		return
	var key: InputEventKey = event as InputEventKey
	if not key.pressed or key.echo:
		return
	var handled: bool = true
	match key.keycode:
		KEY_ESCAPE:
			close_feed()
		KEY_DOWN, KEY_PAGEDOWN:
			_request_navigation(1)
		KEY_UP, KEY_PAGEUP:
			_request_navigation(-1)
		KEY_LEFT:
			_seek_relative(-5.0)
		KEY_RIGHT:
			_seek_relative(5.0)
		KEY_M:
			_toggle_mute()
		_:
			handled = false
	if handled:
		get_viewport().set_input_as_handled()


func _seek_relative(delta_seconds: float) -> void:
	if _video == null or _video.stream == null:
		return
	var maximum: float = _duration if _duration > 0.0 else maxf(_seek.max_value, 1.0)
	_video.stream_position = clampf(_video.stream_position + delta_seconds, 0.0, maximum)


func _on_seek_drag_started() -> void:
	_user_seeking = true
	_resume_after_seek = is_current_playing()
	if _scrub_assist != null:
		_scrub_assist.begin()


func _on_seek_drag_ended(_value_changed: bool) -> void:
	_user_seeking = false
	if _video != null and _video.stream != null:
		if _scrub_assist != null:
			_scrub_assist.commit(float(_seek.value))
		else:
			_video.stream_position = float(_seek.value)
	_resume_after_seek = false


func _on_seek_value_changed(value: float) -> void:
	if _user_seeking:
		if _scrub_assist != null:
			_scrub_assist.preview(value)
		_time_label.text = NotLightL10n.text("ui.format.media_time_pair") % [_format_time(value), _format_time(_duration)]


func _on_volume_changed(value: float) -> void:
	_remembered_volume = maxf(value, 0.01) if value > 0.001 else _remembered_volume
	_video.volume = value
	_refresh_mute_button()


func _toggle_mute() -> void:
	if _volume_slider == null:
		return
	if float(_volume_slider.value) > 0.001:
		_remembered_volume = float(_volume_slider.value)
		_volume_slider.value = 0.0
	else:
		_volume_slider.value = maxf(_remembered_volume, 0.35)


func _on_video_finished() -> void:
	if not visible or _video == null or _video.stream == null:
		return
	# Feed navigation is always explicit. The VideoStreamPlayer is configured to
	# loop, and this fallback also restarts providers that still emit `finished`.
	_video.stream_position = 0.0
	_video.play()
	_video.paused = false
	_set_playback_button_state(true)


func _on_metadata_ready(asset_id: String, metadata: Dictionary) -> void:
	if not visible or asset_id != _current_asset_id:
		return
	_apply_metadata(metadata)
	if _video.stream == null:
		_apply_playback_plan(metadata)


func _on_thumbnail_ready(asset_id: String) -> void:
	if not visible or asset_id != _current_asset_id:
		return
	_refresh_thumbnail_and_palette()


func _on_playback_variant_changed(asset_id: String, _new_path: String, _variant: String) -> void:
	if not visible or asset_id != _current_asset_id:
		return
	_apply_playback_plan(media.get_cached_metadata(asset_id))


func _on_optimization_failed(asset_id: String, _message: String) -> void:
	if not visible or asset_id != _current_asset_id or _video.stream != null:
		return
	_apply_playback_plan(media.get_cached_metadata(asset_id))


func _on_asset_like_changed(asset_id: String, liked: bool) -> void:
	if asset_id != _current_asset_id:
		return
	_current_record["liked"] = liked
	_refresh_like_ui()


func _on_locale_changed(_locale: String) -> void:
	NotLightL10n.refresh_tree(self)
	_refresh_like_ui()
	if _current_asset_id.is_empty() and visible:
		_title_label.text = NotLightL10n.text("feed.title")


func _current_playback_position() -> float:
	if _video == null or _video.stream == null:
		return clampf(float(_seek.value) if _seek != null else 0.0, 0.0, maxf(_duration, 0.0))
	return clampf(_video.stream_position, 0.0, maxf(_duration, _video.stream_position))


func _open_extract_editor(mode: VideoExtractEditor.Mode) -> bool:
	if not visible or _current_asset_id.is_empty() or _extract_workspace == null:
		return false
	if extract_service == null or not extract_service.is_available():
		error_requested.emit(NotLightL10n.text("extract.error.unavailable"))
		return false
	var metadata: Dictionary = media.get_cached_metadata(_current_asset_id) if media != null else {}
	if metadata.is_empty():
		metadata = {"duration": _duration, "width": int(_aspect.ratio * 1000.0), "height": 1000}
	else:
		metadata["duration"] = _duration if _duration > 0.0 else float(metadata.get("duration", 0.0))
	var source_path: String = media.resolve_playback_path(_current_asset_id) if media != null else ""
	if source_path.is_empty() or not FileAccess.file_exists(source_path):
		error_requested.emit(NotLightL10n.text("extract.error.source"))
		return false
	_resume_feed_after_editor = is_current_playing()
	if _video != null and _video.stream != null and _resume_feed_after_editor:
		_video.paused = true
	_hide_share_panel()
	_hide_extract_panel()
	if _chrome_hide_timer != null:
		_chrome_hide_timer.stop()
	var opened: bool = _extract_workspace.open_editor(
		mode,
		_current_asset_id,
		str(_current_record.get("display_name", NotLightL10n.text("asset.kind.video"))),
		source_path,
		metadata,
		_current_playback_position(),
		_can_place_extracted_resource
	)
	if opened:
		_bottom_chrome.visible = false
	return opened


func _on_extract_workspace_closed() -> void:
	if _bottom_chrome != null:
		_bottom_chrome.visible = true
		_show_bottom_chrome(false)
	if _video != null and _video.stream != null and _resume_feed_after_editor:
		_video.paused = false
	_resume_feed_after_editor = false
	_note_chrome_activity()


func _on_extract_workspace_place_requested(resource_id: String) -> void:
	place_resource_requested.emit(resource_id)


func _on_extract_workspace_info_requested(message: String) -> void:
	info_requested.emit(message)


func _on_extract_workspace_error_requested(message: String) -> void:
	error_requested.emit(message)


func _on_motor_value_previewed(value: float) -> void:
	_apply_feed_seek_motor_value(value)


func _on_motor_value_committed(value: float) -> void:
	_apply_feed_seek_motor_value(value)
	if _motor_value_target == MotorValueTarget.FEED_SEEK and _scrub_assist != null:
		_scrub_assist.commit(value)
	_motor_value_target = MotorValueTarget.NONE


func _on_motor_value_cancelled(original_value: float) -> void:
	_apply_feed_seek_motor_value(original_value)
	if _motor_value_target == MotorValueTarget.FEED_SEEK and _scrub_assist != null:
		_scrub_assist.commit(original_value)
	_motor_value_target = MotorValueTarget.NONE


func _apply_feed_seek_motor_value(value: float) -> void:
	if _motor_value_target != MotorValueTarget.FEED_SEEK:
		return
	var safe_value: float = clampf(value, 0.0, maxf(_duration, value))
	if _video != null and _video.stream != null:
		if _scrub_assist != null:
			_scrub_assist.preview(safe_value)
		else:
			_video.stream_position = safe_value
	if _seek != null:
		_seek.set_value_no_signal(safe_value)
	if _time_label != null:
		_time_label.text = NotLightL10n.text("ui.format.media_time_pair") % [_format_time(safe_value), _format_time(_duration)]


func _format_time(seconds: float) -> String:
	var total: int = maxi(0, int(round(seconds)))
	var hours: int = total / 3600
	var minutes: int = (total % 3600) / 60
	var secs: int = total % 60
	if hours > 0:
		return NotLightL10n.text("ui.format.time_hms") % [hours, minutes, secs]
	return NotLightL10n.text("ui.format.time_ms") % [minutes, secs]
