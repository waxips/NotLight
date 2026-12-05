# SPDX-License-Identifier: GPL-3.0-or-later
class_name SpatialResourceLibraryOverlay
extends Control

signal closed
signal asset_preview_requested(asset_id: String)
signal error_requested(message: String)

const INITIAL_BATCH_SIZE: int = 72
const LOAD_MORE_BATCH_SIZE: int = 48
const LOAD_MORE_DISTANCE: float = 920.0
const LEFT_PANE_MIN_WIDTH: float = 320.0
const LEFT_PANE_MAX_WIDTH: float = 430.0
const LEFT_PANE_RATIO: float = 0.285
const RESOURCE_GUTTER: float = 30.0
const BASE_MAX_SCROLL_SPEED: float = 1520.0
const BASE_MIN_SCROLL_SPEED: float = 110.0

var library: AssetLibraryService
var image_cache: ImageAssetCache
var video_media: VideoMediaService
var audio_media: AudioMediaService
var pdf_media: PdfMediaService
var settings: AppSettingsStore
var note_repository: NoteRepository

var _filter_kind: int = AssetKinds.ANY
var _selected_asset_id: String = ""
var _selected_folder_id: String = ""
var _current_folder_id: String = AssetLibraryService.FOLDER_ANY
var _loaded_count: int = 0
var _total_count: int = 0
var _dirty: bool = true
var _navigation_suspended: bool = false
var _auto_scroll_velocity: float = 0.0
var _scroll_position: float = 0.0
var _folder_scroll_memory: Dictionary = {}
var _scroll_speed_scale: float = AppSettingsStore.DEFAULT_SPATIAL_LIBRARY_SCROLL_SPEED
var _previous_focus: Control
var _cursor_navigation: CursorSpatialNavigation = CursorSpatialNavigation.new()

var _navigator: SpatialLibraryNavigator
var _scroll: ScrollContainer
var _content_margin: MarginContainer
var _content_stack: VBoxContainer
var _folder_header_panel: PanelContainer
var _folder_header: HBoxContainer
var _folder_path_label: Label
var _folder_up_button: Button
var _folder_flow: HFlowContainer
var _folders_section_label: Label
var _section_divider: HSeparator
var _resources_section_label: Label
var _flow: HFlowContainer
var _title_label: Label
var _subtitle_label: Label
var _filter_label: Label
var _focus_label: Label
var _count_label: Label
var _hint_label: Label
var _empty_label: Label
var _scroll_speed_slider: HSlider
var _scroll_speed_value: Label
var _cursor_navigation_button: Button
var _gesture_value_overlay: GestureValueOverlay
var _rename_controller: ResourceRenameController
var _cells_by_id: Dictionary = {}
var _folder_portals_by_id: Dictionary = {}
var _visible_asset_order: PackedStringArray = PackedStringArray()


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_as_relative = false
	z_index = 1080
	_build_ui()
	_build_local_overlays()
	resized.connect(_layout_ui)
	NotLightL10n.connect_locale_changed(_on_locale_changed)
	_cursor_navigation.configure(Vector2(0.0, 1.0), BASE_MIN_SCROLL_SPEED, BASE_MAX_SCROLL_SPEED, 0.18, 1.55)
	_cursor_navigation.set_enabled(true)
	_layout_ui()
	set_process(false)
	set_process_input(false)


func configure(
	asset_library: AssetLibraryService,
	cache: ImageAssetCache = null,
	video_service: VideoMediaService = null,
	audio_service: AudioMediaService = null,
	pdf_service: PdfMediaService = null,
	app_settings: AppSettingsStore = null,
	notes: NoteRepository = null
) -> void:
	if settings != null and settings.settings_changed.is_connected(_on_settings_changed):
		settings.settings_changed.disconnect(_on_settings_changed)
	library = asset_library
	image_cache = cache
	video_media = video_service
	audio_media = audio_service
	pdf_media = pdf_service
	settings = app_settings
	note_repository = notes
	if _rename_controller != null:
		_rename_controller.configure(library, note_repository)
	if library != null and not library.library_changed.is_connected(_on_library_changed):
		library.library_changed.connect(_on_library_changed)
	if library != null and not library.asset_like_changed.is_connected(_on_asset_like_changed):
		library.asset_like_changed.connect(_on_asset_like_changed)
	if image_cache != null and not image_cache.texture_ready.is_connected(_on_image_texture_ready):
		image_cache.texture_ready.connect(_on_image_texture_ready)
	if video_media != null and not video_media.thumbnail_ready.is_connected(_on_video_thumbnail_ready):
		video_media.thumbnail_ready.connect(_on_video_thumbnail_ready)
	if audio_media != null and not audio_media.waveform_ready.is_connected(_on_audio_waveform_ready):
		audio_media.waveform_ready.connect(_on_audio_waveform_ready)
	if pdf_media != null and not pdf_media.page_ready.is_connected(_on_pdf_page_ready):
		pdf_media.page_ready.connect(_on_pdf_page_ready)
	if settings != null:
		if not settings.settings_changed.is_connected(_on_settings_changed):
			settings.settings_changed.connect(_on_settings_changed)
		_apply_settings_snapshot(settings.get_snapshot())
	else:
		_scroll_speed_scale = AppSettingsStore.DEFAULT_SPATIAL_LIBRARY_SCROLL_SPEED
		_sync_scroll_speed_ui()
	_dirty = true


func open_library() -> bool:
	if library == null or not library.is_available():
		error_requested.emit(NotLightL10n.text("library.error.unavailable", {"error": library.get_last_error() if library != null else ""}))
		return false
	_previous_focus = get_viewport().gui_get_focus_owner()
	visible = true
	move_to_front()
	_navigation_suspended = false
	_cursor_navigation.set_input_suspended(false)
	_selected_folder_id = ""
	if _current_folder_id != AssetLibraryService.FOLDER_ANY and (library == null or library.get_folder(_current_folder_id).is_empty()):
		_current_folder_id = AssetLibraryService.FOLDER_ANY
	_set_background_input_enabled(true)
	if _dirty:
		_reload_records(true)
	else:
		_update_labels()
	grab_focus()
	set_process(true)
	set_process_input(true)
	queue_redraw()
	return true


func close_library() -> void:
	if not visible:
		return
	if _gesture_value_overlay != null and _gesture_value_overlay.is_open():
		_gesture_value_overlay.close_without_signal()
	visible = false
	set_process(false)
	set_process_input(false)
	_navigation_suspended = false
	_cursor_navigation.set_input_suspended(false)
	_auto_scroll_velocity = 0.0
	_set_background_input_enabled(false)
	if _previous_focus != null and is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree():
		_previous_focus.grab_focus()
	_previous_focus = null
	closed.emit()


func set_navigation_suspended(suspended: bool) -> void:
	_navigation_suspended = suspended
	_cursor_navigation.set_input_suspended(suspended)
	_auto_scroll_velocity = 0.0
	_set_background_input_enabled(visible and not suspended)
	set_process(visible and not suspended and not _is_local_modal_open())
	set_process_input(visible and not suspended and not _is_local_modal_open())
	if visible and not suspended and _dirty and not _is_local_modal_open():
		call_deferred("_reload_records", true)
	queue_redraw()


func is_open() -> bool:
	return visible


func can_use_global_pie() -> bool:
	return visible and not _navigation_suspended and not _is_local_modal_open()


func get_selected_asset_id() -> String:
	return _selected_asset_id


func get_selected_folder_id() -> String:
	return _selected_folder_id


func get_current_folder_id() -> String:
	return _current_folder_id


func can_navigate_folder_up() -> bool:
	return _current_folder_id != AssetLibraryService.FOLDER_ANY


func action_back() -> bool:
	if can_navigate_folder_up():
		return _navigate_folder_up()
	return action_close()


func action_open_selected_folder() -> bool:
	if _selected_folder_id.is_empty():
		return false
	return _enter_folder(_selected_folder_id)


func action_folder_up() -> bool:
	return _navigate_folder_up()


func get_preview_sequence_ids() -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	if library == null:
		return result
	for asset_id: String in _visible_asset_order:
		var asset: Dictionary = library.get_asset(asset_id)
		var kind: int = int(asset.get("kind", AssetKinds.OTHER))
		if kind in [AssetKinds.IMAGE, AssetKinds.PDF, AssetKinds.VIDEO, AssetKinds.AUDIO]:
			result.append(asset_id)
	return result


func get_filter_kind() -> int:
	return _filter_kind


func get_scroll_speed_scale() -> float:
	return _scroll_speed_scale


func is_cursor_navigation_enabled() -> bool:
	return _cursor_navigation.enabled


func action_toggle_cursor_navigation() -> bool:
	_cursor_navigation.toggle_enabled()
	_auto_scroll_velocity = 0.0
	_refresh_cursor_navigation_button()
	queue_redraw()
	return true


func action_close() -> bool:
	if not visible:
		return false
	close_library()
	return true


func action_set_filter(kind: int) -> bool:
	if not _is_supported_filter(kind):
		return false
	_set_filter(kind)
	return true


func action_preview_selected() -> bool:
	if not visible or _selected_asset_id.is_empty() or library == null:
		return false
	if library.get_asset(_selected_asset_id).is_empty():
		return false
	asset_preview_requested.emit(_selected_asset_id)
	return true


func action_rename_selected() -> bool:
	return action_rename_asset(_selected_asset_id)


func action_rename_asset(asset_id: String) -> bool:
	return visible and _rename_controller != null and _rename_controller.open_resource(asset_id)


func action_adjust_scroll_speed() -> bool:
	if not visible or settings == null or _gesture_value_overlay == null:
		return false
	_set_local_modal_state(true)
	_gesture_value_overlay.open_value(
		"spatial_library.scroll_speed.gesture_title",
		AppSettingsStore.MIN_SPATIAL_LIBRARY_SCROLL_SPEED,
		AppSettingsStore.MAX_SPATIAL_LIBRARY_SCROLL_SPEED,
		0.05,
		_scroll_speed_scale,
		"ui.format.scale_two_decimals"
	)
	return true


func _input(event: InputEvent) -> void:
	if not visible or _navigation_suspended or _is_local_modal_open():
		return
	if event is not InputEventKey:
		return
	var key: InputEventKey = event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.keycode == KEY_ESCAPE:
		if action_back():
			get_viewport().set_input_as_handled()
		return
	if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
		var handled: bool = action_open_selected_folder() if not _selected_folder_id.is_empty() else action_preview_selected()
		if handled:
			get_viewport().set_input_as_handled()
		return
	if key.keycode == KEY_F2:
		if action_rename_selected():
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not visible or _navigation_suspended or _is_local_modal_open() or _scroll == null:
		return
	var safe_delta: float = minf(maxf(delta, 0.0), 0.05)
	_update_auto_scroll(safe_delta)
	_maybe_load_more()
	queue_redraw()


func _draw() -> void:
	if not visible:
		return
	var background: Color = NotLightTheme.semantic_color("background")
	var surface: Color = NotLightTheme.semantic_color("surface")
	var accent: Color = NotLightTheme.semantic_color("accent")
	var border: Color = NotLightTheme.semantic_color("border_strong")
	var left_width: float = _left_pane_width()
	draw_rect(Rect2(Vector2.ZERO, size), Color(background, 0.985), true)
	draw_rect(Rect2(Vector2.ZERO, Vector2(left_width, size.y)), Color(surface, 0.30), true)
	draw_line(Vector2(left_width, 24.0), Vector2(left_width, size.y - 24.0), Color(border, 0.42), 1.0, true)

	var resource_rect: Rect2 = _resource_interaction_rect()
	var dot_step: float = 54.0
	var start_x: float = floor(resource_rect.position.x / dot_step) * dot_step
	var start_y: float = floor(resource_rect.position.y / dot_step) * dot_step
	var x: float = start_x
	while x <= resource_rect.end.x:
		var y: float = start_y
		while y <= resource_rect.end.y:
			draw_circle(Vector2(x, y), 1.1, Color(border, 0.12), true, -1.0, true)
			y += dot_step
		x += dot_step

	if absf(_auto_scroll_velocity) > 1.0:
		var max_speed: float = BASE_MAX_SCROLL_SPEED * _scroll_speed_scale
		var intensity: float = clampf(absf(_auto_scroll_velocity) / maxf(1.0, max_speed), 0.0, 1.0)
		var direction: float = signf(_auto_scroll_velocity)
		var y_anchor: float = resource_rect.end.y - 18.0 if direction > 0.0 else resource_rect.position.y + 18.0
		var arrow: PackedVector2Array = PackedVector2Array()
		if direction > 0.0:
			arrow.append(Vector2(resource_rect.get_center().x - 18.0, y_anchor - 8.0))
			arrow.append(Vector2(resource_rect.get_center().x, y_anchor + 8.0))
			arrow.append(Vector2(resource_rect.get_center().x + 18.0, y_anchor - 8.0))
		else:
			arrow.append(Vector2(resource_rect.get_center().x - 18.0, y_anchor + 8.0))
			arrow.append(Vector2(resource_rect.get_center().x, y_anchor - 8.0))
			arrow.append(Vector2(resource_rect.get_center().x + 18.0, y_anchor + 8.0))
		draw_polyline(arrow, Color(accent, 0.30 + intensity * 0.56), 2.0 + intensity * 1.5, true)



func _build_ui() -> void:
	_title_label = Label.new()
	NotLightL10n.bind_text(_title_label, "spatial_library.title")
	_title_label.theme_type_variation = "DisplayLabel"
	_title_label.add_theme_font_size_override("font_size", 29)
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_label.clip_text = true
	_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title_label)

	_subtitle_label = Label.new()
	NotLightL10n.bind_text(_subtitle_label, "spatial_library.subtitle")
	_subtitle_label.theme_type_variation = "BodyMutedLabel"
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_subtitle_label)

	_focus_label = Label.new()
	_focus_label.theme_type_variation = "TitleLabel"
	_focus_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_focus_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_focus_label)

	_count_label = Label.new()
	_count_label.theme_type_variation = "CaptionLabel"
	_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_count_label)

	_navigator = SpatialLibraryNavigator.new()
	_navigator.filter_requested.connect(_set_filter)
	add_child(_navigator)

	_filter_label = Label.new()
	_filter_label.theme_type_variation = "SectionLabel"
	_filter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_filter_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_filter_label)

	var speed_title: Label = Label.new()
	NotLightL10n.bind_text(speed_title, "spatial_library.scroll_speed")
	speed_title.theme_type_variation = "CaptionStrongLabel"
	speed_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_title.name = "ScrollSpeedTitle"
	add_child(speed_title)

	_scroll_speed_slider = HSlider.new()
	_scroll_speed_slider.min_value = AppSettingsStore.MIN_SPATIAL_LIBRARY_SCROLL_SPEED
	_scroll_speed_slider.max_value = AppSettingsStore.MAX_SPATIAL_LIBRARY_SCROLL_SPEED
	_scroll_speed_slider.step = 0.05
	_scroll_speed_slider.value_changed.connect(_on_scroll_speed_slider_changed)
	_scroll_speed_slider.name = "ScrollSpeedSlider"
	add_child(_scroll_speed_slider)

	_scroll_speed_value = Label.new()
	_scroll_speed_value.theme_type_variation = "SettingsValueLabel"
	_scroll_speed_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_scroll_speed_value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll_speed_value.name = "ScrollSpeedValue"
	add_child(_scroll_speed_value)

	_cursor_navigation_button = Button.new()
	_cursor_navigation_button.theme_type_variation = "GhostButton"
	_cursor_navigation_button.focus_mode = Control.FOCUS_NONE
	_cursor_navigation_button.pressed.connect(action_toggle_cursor_navigation)
	add_child(_cursor_navigation_button)
	_refresh_cursor_navigation_button()

	_hint_label = Label.new()
	NotLightL10n.bind_text(_hint_label, "spatial_library.gesture_hint")
	_hint_label.theme_type_variation = "CaptionLabel"
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint_label)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_scroll)

	_content_margin = MarginContainer.new()
	_content_margin.add_theme_constant_override("margin_left", int(RESOURCE_GUTTER))
	_content_margin.add_theme_constant_override("margin_top", 26)
	_content_margin.add_theme_constant_override("margin_right", int(RESOURCE_GUTTER))
	_content_margin.add_theme_constant_override("margin_bottom", 70)
	_scroll.add_child(_content_margin)

	_content_stack = VBoxContainer.new()
	_content_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_stack.add_theme_constant_override("separation", 18)
	_content_margin.add_child(_content_stack)

	_folder_header_panel = PanelContainer.new()
	_folder_header_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_folder_header_panel.add_theme_stylebox_override("panel", _folder_header_style())
	add_child(_folder_header_panel)

	var folder_header_margin: MarginContainer = MarginContainer.new()
	folder_header_margin.add_theme_constant_override("margin_left", 10)
	folder_header_margin.add_theme_constant_override("margin_top", 6)
	folder_header_margin.add_theme_constant_override("margin_right", 14)
	folder_header_margin.add_theme_constant_override("margin_bottom", 6)
	_folder_header_panel.add_child(folder_header_margin)

	_folder_header = HBoxContainer.new()
	_folder_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_folder_header.add_theme_constant_override("separation", 10)
	folder_header_margin.add_child(_folder_header)

	_folder_up_button = Button.new()
	_folder_up_button.icon = load("res://assets/icons/arrow_left.svg") as Texture2D
	_folder_up_button.theme_type_variation = "IconButton"
	_folder_up_button.focus_mode = Control.FOCUS_NONE
	_folder_up_button.custom_minimum_size = Vector2(42.0, 42.0)
	_folder_up_button.pressed.connect(action_folder_up)
	NotLightL10n.bind_tooltip(_folder_up_button, "spatial_folders.up_help")
	_folder_header.add_child(_folder_up_button)

	_folder_path_label = Label.new()
	_folder_path_label.theme_type_variation = "TitleLabel"
	_folder_path_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_folder_path_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_folder_path_label.clip_text = true
	_folder_path_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_folder_path_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_folder_header.add_child(_folder_path_label)

	_folders_section_label = Label.new()
	NotLightL10n.bind_text(_folders_section_label, "spatial_folders.folders_section")
	_folders_section_label.theme_type_variation = "SectionLabel"
	_folders_section_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content_stack.add_child(_folders_section_label)

	_folder_flow = HFlowContainer.new()
	_folder_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_folder_flow.add_theme_constant_override("h_separation", 22)
	_folder_flow.add_theme_constant_override("v_separation", 18)
	_content_stack.add_child(_folder_flow)

	_section_divider = HSeparator.new()
	_section_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content_stack.add_child(_section_divider)

	_resources_section_label = Label.new()
	NotLightL10n.bind_text(_resources_section_label, "spatial_folders.resources_section")
	_resources_section_label.theme_type_variation = "SectionLabel"
	_resources_section_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content_stack.add_child(_resources_section_label)

	_flow = HFlowContainer.new()
	_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_flow.add_theme_constant_override("h_separation", 22)
	_flow.add_theme_constant_override("v_separation", 22)
	_content_stack.add_child(_flow)

	_empty_label = Label.new()
	NotLightL10n.bind_text(_empty_label, "spatial_library.empty")
	_empty_label.theme_type_variation = "BodyMutedLabel"
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_empty_label.visible = false
	add_child(_empty_label)


func _build_local_overlays() -> void:
	_gesture_value_overlay = GestureValueOverlay.new()
	_gesture_value_overlay.value_previewed.connect(_on_gesture_scroll_speed_previewed)
	_gesture_value_overlay.value_committed.connect(_on_gesture_scroll_speed_committed)
	_gesture_value_overlay.value_cancelled.connect(_on_gesture_scroll_speed_cancelled)
	add_child(_gesture_value_overlay)

	_rename_controller = ResourceRenameController.new()
	_rename_controller.modal_state_changed.connect(_set_local_modal_state)
	_rename_controller.error_requested.connect(func(message: String) -> void: error_requested.emit(message))
	add_child(_rename_controller)
	_rename_controller.configure(library, note_repository)


func _layout_ui() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var left_width: float = _left_pane_width()
	var left_inner_width: float = maxf(240.0, left_width - 52.0)
	_title_label.position = Vector2(28.0, 24.0)
	_title_label.size = Vector2(left_inner_width, 66.0)
	_subtitle_label.position = Vector2(30.0, 96.0)
	_subtitle_label.size = Vector2(left_inner_width, 70.0)
	_focus_label.position = Vector2(30.0, 174.0)
	_focus_label.size = Vector2(left_inner_width, 30.0)
	_count_label.position = Vector2(30.0, 208.0)
	_count_label.size = Vector2(left_inner_width, 22.0)

	var navigator_size: Vector2 = _navigator.custom_minimum_size
	_navigator.position = Vector2((left_width - navigator_size.x) * 0.5, maxf(238.0, size.y * 0.50 - navigator_size.y * 0.5))
	_navigator.size = navigator_size
	_filter_label.position = Vector2(28.0, _navigator.position.y + navigator_size.y + 4.0)
	_filter_label.size = Vector2(left_inner_width, 28.0)

	var speed_title: Label = get_node_or_null("ScrollSpeedTitle") as Label
	if speed_title != null:
		speed_title.position = Vector2(30.0, size.y - 194.0)
		speed_title.size = Vector2(left_inner_width - 70.0, 24.0)
	if _scroll_speed_value != null:
		_scroll_speed_value.position = Vector2(left_width - 94.0, size.y - 194.0)
		_scroll_speed_value.size = Vector2(64.0, 24.0)
	if _scroll_speed_slider != null:
		_scroll_speed_slider.position = Vector2(30.0, size.y - 164.0)
		_scroll_speed_slider.size = Vector2(left_inner_width, 28.0)
	if _cursor_navigation_button != null:
		_cursor_navigation_button.position = Vector2(30.0, size.y - 126.0)
		_cursor_navigation_button.size = Vector2(left_inner_width, 32.0)
	_hint_label.position = Vector2(28.0, size.y - 86.0)
	_hint_label.size = Vector2(left_inner_width, 60.0)

	# Folder navigation is sticky chrome: it must remain reachable no matter how far
	# the user has travelled down the resource field. Spatial scrolling starts below
	# it, so using Back never accidentally participates in cursor-driven scrolling.
	var field_x: float = left_width + 2.0
	var field_width: float = maxf(1.0, size.x - field_x)
	if _folder_header_panel != null:
		_folder_header_panel.position = Vector2(field_x + 18.0, 14.0)
		_folder_header_panel.size = Vector2(maxf(1.0, field_width - 36.0), 56.0)
	_scroll.position = Vector2(field_x, 80.0)
	_scroll.size = Vector2(field_width, maxf(1.0, size.y - 80.0))
	_content_margin.custom_minimum_size.x = maxf(1.0, _scroll.size.x)
	_empty_label.position = Vector2(field_x + 32.0, 106.0)
	_empty_label.size = Vector2(maxf(120.0, field_width - 64.0), maxf(120.0, size.y - 132.0))
	queue_redraw()


func _left_pane_width() -> float:
	return clampf(size.x * LEFT_PANE_RATIO, LEFT_PANE_MIN_WIDTH, LEFT_PANE_MAX_WIDTH)


func _resource_interaction_rect() -> Rect2:
	if _scroll == null:
		return Rect2()
	return _scroll.get_global_rect()


func _set_filter(kind: int) -> void:
	if not _is_supported_filter(kind):
		return
	if _filter_kind == kind and not _dirty:
		return
	_filter_kind = kind
	if _navigator != null:
		_navigator.set_active_filter(kind)
	_reload_records(false)


func _is_supported_filter(kind: int) -> bool:
	return kind in [AssetKinds.ANY, AssetKinds.IMAGE, AssetKinds.VIDEO, AssetKinds.AUDIO, AssetKinds.PDF, AssetKinds.NOTE]


func _reload_records(preserve_scroll: bool) -> void:
	if library == null or _flow == null:
		return
	var previous_selected: String = _selected_asset_id
	var previous_folder: String = _selected_folder_id
	var previous_scroll: int = _scroll.scroll_vertical if (_scroll != null and preserve_scroll) else 0
	_clear_cells()
	_clear_folder_portals()
	_loaded_count = 0
	_total_count = 0
	_selected_asset_id = ""
	_selected_folder_id = ""
	_load_folder_portals()
	_load_batch(INITIAL_BATCH_SIZE)
	if not previous_folder.is_empty() and _folder_portals_by_id.has(previous_folder):
		_set_selected_folder(previous_folder)
	elif not previous_selected.is_empty() and _cells_by_id.has(previous_selected):
		_set_selected_asset(previous_selected)
	_refresh_section_visibility()
	if _scroll != null:
		_scroll.scroll_vertical = previous_scroll
		_scroll_position = float(_scroll.scroll_vertical)
	_dirty = false
	_update_labels()
	_layout_ui()


func _load_batch(limit: int) -> void:
	if library == null or limit <= 0:
		return
	var page: Dictionary = library.query_assets(
		"",
		_filter_kind,
		_current_folder_id,
		AssetLibraryService.USAGE_ALL,
		_loaded_count,
		limit
	)
	_total_count = int(page.get("total", 0))
	var records: Array = page.get("records", []) as Array
	for raw_record: Variant in records:
		if raw_record is not Dictionary:
			continue
		var record: Dictionary = raw_record as Dictionary
		var asset_id: String = str(record.get("id", "")).strip_edges()
		if asset_id.is_empty() or _cells_by_id.has(asset_id):
			continue
		var cell: SpatialResourceCell = SpatialResourceCell.new()
		cell.focus_requested.connect(_set_selected_asset)
		cell.activate_requested.connect(_preview_asset_from_cell)
		_flow.add_child(cell)
		cell.configure(record, image_cache, video_media, audio_media, pdf_media)
		cell.set_input_enabled(not _navigation_suspended and not _is_local_modal_open())
		_cells_by_id[asset_id] = cell
		_visible_asset_order.append(asset_id)
		_loaded_count += 1
	_empty_label.visible = _total_count == 0 and _folder_portals_by_id.is_empty()
	_update_labels()


func _load_folder_portals() -> void:
	if library == null or _folder_flow == null:
		return
	var folders: Array[Dictionary] = library.list_folders()
	var child_counts: Dictionary = {}
	for folder: Dictionary in folders:
		var parent_id: String = str(folder.get("parent_id", "")).strip_edges()
		child_counts[parent_id] = int(child_counts.get(parent_id, 0)) + 1
	for folder: Dictionary in folders:
		var folder_id: String = str(folder.get("id", "")).strip_edges()
		if folder_id.is_empty():
			continue
		var parent_id: String = str(folder.get("parent_id", "")).strip_edges()
		var is_child: bool = parent_id.is_empty() if _current_folder_id == AssetLibraryService.FOLDER_ANY else parent_id == _current_folder_id
		if not is_child:
			continue
		var page: Dictionary = library.query_assets("", AssetKinds.ANY, folder_id, AssetLibraryService.USAGE_ALL, 0, 1)
		var portal: SpatialFolderPortal = SpatialFolderPortal.new()
		portal.focus_requested.connect(_set_selected_folder)
		portal.open_requested.connect(_enter_folder)
		_folder_flow.add_child(portal)
		portal.configure(folder, int(page.get("total", 0)), int(child_counts.get(folder_id, 0)))
		portal.set_input_enabled(not _navigation_suspended and not _is_local_modal_open())
		_folder_portals_by_id[folder_id] = portal
	_refresh_folder_header()


func _clear_folder_portals() -> void:
	if _folder_flow != null:
		for child: Node in _folder_flow.get_children():
			_folder_flow.remove_child(child)
			child.queue_free()
	_folder_portals_by_id.clear()


func _set_selected_folder(folder_id: String) -> void:
	var clean_id: String = folder_id.strip_edges()
	if clean_id.is_empty() or not _folder_portals_by_id.has(clean_id):
		return
	if _selected_folder_id == clean_id and _selected_asset_id.is_empty():
		return
	if not _selected_asset_id.is_empty() and _cells_by_id.has(_selected_asset_id):
		var previous_asset: Variant = _cells_by_id[_selected_asset_id]
		if previous_asset is SpatialResourceCell:
			(previous_asset as SpatialResourceCell).set_focused(false)
	_selected_asset_id = ""
	_clear_selected_folder_focus()
	_selected_folder_id = clean_id
	var current: Variant = _folder_portals_by_id[clean_id]
	if current is SpatialFolderPortal:
		(current as SpatialFolderPortal).set_focused(true)
	_update_labels()


func _clear_selected_folder_focus() -> void:
	if not _selected_folder_id.is_empty() and _folder_portals_by_id.has(_selected_folder_id):
		var previous: Variant = _folder_portals_by_id[_selected_folder_id]
		if previous is SpatialFolderPortal:
			(previous as SpatialFolderPortal).set_focused(false)
	_selected_folder_id = ""


func _enter_folder(folder_id: String) -> bool:
	var clean_id: String = folder_id.strip_edges()
	if library == null or clean_id.is_empty() or library.get_folder(clean_id).is_empty():
		return false
	_remember_current_folder_scroll()
	_current_folder_id = clean_id
	_selected_asset_id = ""
	_selected_folder_id = ""
	_reload_records(false)
	call_deferred("_restore_folder_scroll", clean_id)
	return true


func _navigate_folder_up() -> bool:
	if library == null or _current_folder_id == AssetLibraryService.FOLDER_ANY:
		return false
	var exited_folder_id: String = _current_folder_id
	_remember_current_folder_scroll()
	var current: Dictionary = library.get_folder(_current_folder_id)
	if current.is_empty():
		_current_folder_id = AssetLibraryService.FOLDER_ANY
	else:
		var parent_id: String = str(current.get("parent_id", "")).strip_edges()
		_current_folder_id = parent_id if not parent_id.is_empty() else AssetLibraryService.FOLDER_ANY
	_selected_asset_id = ""
	_selected_folder_id = ""
	_reload_records(false)
	# Returning upward preserves orientation: the portal we just came out of becomes
	# the motor focus instead of throwing the user at an arbitrary first card.
	if _folder_portals_by_id.has(exited_folder_id):
		_set_selected_folder(exited_folder_id)
	call_deferred("_restore_folder_scroll", _current_folder_id)
	return true


func _remember_current_folder_scroll() -> void:
	if _scroll == null:
		return
	_folder_scroll_memory[_current_folder_id] = _scroll.scroll_vertical


func _restore_folder_scroll(folder_id: String) -> void:
	if not visible or _scroll == null or folder_id != _current_folder_id:
		return
	var remembered: int = int(_folder_scroll_memory.get(folder_id, 0))
	_scroll.scroll_vertical = maxi(0, remembered)
	_scroll_position = float(_scroll.scroll_vertical)


func _refresh_folder_header() -> void:
	if _folder_path_label != null:
		var path_text: String = NotLightL10n.text("spatial_folders.all_world") if _current_folder_id == AssetLibraryService.FOLDER_ANY else library.folder_path(_current_folder_id)
		_folder_path_label.text = path_text
		_folder_path_label.tooltip_text = path_text
	if _folder_up_button != null:
		_folder_up_button.visible = can_navigate_folder_up()
		_folder_up_button.disabled = not can_navigate_folder_up()



func _maybe_load_more() -> void:
	if _loaded_count >= _total_count or _scroll == null:
		return
	var bar: VScrollBar = _scroll.get_v_scroll_bar()
	if bar == null:
		return
	var max_scroll: float = maxf(0.0, bar.max_value - bar.page)
	if max_scroll - float(_scroll.scroll_vertical) <= LOAD_MORE_DISTANCE:
		_load_batch(LOAD_MORE_BATCH_SIZE)


func _clear_cells() -> void:
	for raw_child: Node in _flow.get_children():
		_flow.remove_child(raw_child)
		raw_child.queue_free()
	_cells_by_id.clear()
	_visible_asset_order = PackedStringArray()


func _set_selected_asset(asset_id: String) -> void:
	var clean_id: String = asset_id.strip_edges()
	if clean_id.is_empty() or not _cells_by_id.has(clean_id):
		return
	if _selected_asset_id == clean_id and _selected_folder_id.is_empty():
		return
	_clear_selected_folder_focus()
	if not _selected_asset_id.is_empty() and _cells_by_id.has(_selected_asset_id):
		var previous: Variant = _cells_by_id[_selected_asset_id]
		if previous is SpatialResourceCell:
			(previous as SpatialResourceCell).set_focused(false)
	_selected_asset_id = clean_id
	var current: Variant = _cells_by_id[clean_id]
	if current is SpatialResourceCell:
		(current as SpatialResourceCell).set_focused(true)
	_update_labels()


func _preview_asset_from_cell(asset_id: String) -> void:
	var clean_id: String = asset_id.strip_edges()
	if clean_id.is_empty() or library == null or library.get_asset(clean_id).is_empty():
		return
	_set_selected_asset(clean_id)
	asset_preview_requested.emit(clean_id)


func _refresh_section_visibility() -> void:
	var has_folders: bool = _folder_flow != null and _folder_flow.get_child_count() > 0
	var has_resources: bool = _flow != null and _flow.get_child_count() > 0
	if _folders_section_label != null:
		_folders_section_label.visible = has_folders
	if _resources_section_label != null:
		_resources_section_label.visible = has_resources
	if _section_divider != null:
		_section_divider.visible = has_folders and has_resources


func _folder_header_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(NotLightTheme.semantic_color("surface"), 0.92)
	style.corner_radius_top_left = 16
	style.corner_radius_top_right = 16
	style.corner_radius_bottom_left = 16
	style.corner_radius_bottom_right = 16
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = Color(NotLightTheme.semantic_color("border_strong"), 0.34)
	style.shadow_color = Color(NotLightTheme.semantic_color("background"), 0.18)
	style.shadow_size = 8
	return style


func _update_auto_scroll(delta: float) -> void:
	var resource_rect: Rect2 = _resource_interaction_rect()
	var mouse: Vector2 = get_viewport().get_mouse_position()
	if not resource_rect.has_point(mouse) or not _cursor_navigation.is_input_active():
		_auto_scroll_velocity = 0.0
		_scroll_position = float(_scroll.scroll_vertical)
		return
	_cursor_navigation.set_speed_scale(_scroll_speed_scale)
	var displacement: Vector2 = _cursor_navigation.displacement(mouse, resource_rect, delta)
	_auto_scroll_velocity = _cursor_navigation.velocity().y
	_scroll_position = float(_scroll.scroll_vertical) + displacement.y
	var bar: VScrollBar = _scroll.get_v_scroll_bar()
	var max_scroll: float = maxf(0.0, bar.max_value - bar.page) if bar != null else _scroll_position
	_scroll_position = clampf(_scroll_position, 0.0, max_scroll)
	_scroll.scroll_vertical = int(round(_scroll_position))


func _update_labels() -> void:
	if _navigator != null:
		_navigator.set_active_filter(_filter_kind)
	if _filter_label != null:
		_filter_label.text = NotLightL10n.text("spatial_library.filter.all") if _filter_kind == AssetKinds.ANY else AssetKinds.label(_filter_kind)
	if _count_label != null:
		_count_label.text = NotLightL10n.text("spatial_library.count", {"visible": _loaded_count, "total": _total_count})
	if _focus_label != null:
		if not _selected_folder_id.is_empty() and library != null:
			var folder: Dictionary = library.get_folder(_selected_folder_id)
			_focus_label.text = str(folder.get("name", NotLightL10n.text("library.folder.default_name")))
		elif _selected_asset_id.is_empty() or library == null:
			_focus_label.text = NotLightL10n.text("spatial_library.no_focus")
		else:
			var asset: Dictionary = library.get_asset(_selected_asset_id)
			_focus_label.text = str(asset.get("display_name", NotLightL10n.text("library.resource")))
	_refresh_folder_header()
	_sync_scroll_speed_ui()
	_refresh_cursor_navigation_button()


func _refresh_cursor_navigation_button() -> void:
	if _cursor_navigation_button == null:
		return
	_cursor_navigation_button.text = NotLightL10n.text("spatial_navigation.freeze") if _cursor_navigation.enabled else NotLightL10n.text("spatial_navigation.enable")
	_cursor_navigation_button.tooltip_text = NotLightL10n.text("spatial_navigation.library_help")


func _sync_scroll_speed_ui() -> void:
	if _scroll_speed_slider != null and not is_equal_approx(float(_scroll_speed_slider.value), _scroll_speed_scale):
		_scroll_speed_slider.set_value_no_signal(_scroll_speed_scale)
	if _scroll_speed_value != null:
		_scroll_speed_value.text = NotLightL10n.text("ui.format.scale_two_decimals") % _scroll_speed_scale


func _set_background_input_enabled(enabled: bool) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE
	if _scroll != null:
		_scroll.mouse_filter = Control.MOUSE_FILTER_PASS if enabled else Control.MOUSE_FILTER_IGNORE
	if _navigator != null:
		_navigator.set_input_enabled(enabled)
	if _scroll_speed_slider != null:
		_scroll_speed_slider.mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE
	for value: Variant in _cells_by_id.values():
		if value is SpatialResourceCell:
			(value as SpatialResourceCell).set_input_enabled(enabled)
	for value: Variant in _folder_portals_by_id.values():
		if value is SpatialFolderPortal:
			(value as SpatialFolderPortal).set_input_enabled(enabled)


func _set_local_modal_state(open: bool) -> void:
	_cursor_navigation.set_input_suspended(open or _navigation_suspended)
	_auto_scroll_velocity = 0.0
	_set_background_input_enabled(not open and not _navigation_suspended)
	set_process(visible and not open and not _navigation_suspended)
	set_process_input(visible and not open and not _navigation_suspended)


func _is_local_modal_open() -> bool:
	return (_gesture_value_overlay != null and _gesture_value_overlay.is_open()) or (_rename_controller != null and _rename_controller.is_open())


func _refresh_cell_preview(asset_id: String) -> void:
	if not _cells_by_id.has(asset_id):
		return
	var value: Variant = _cells_by_id[asset_id]
	if value is SpatialResourceCell:
		(value as SpatialResourceCell).refresh_preview()


func _on_asset_like_changed(asset_id: String, liked: bool) -> void:
	var value: Variant = _cells_by_id.get(asset_id)
	if value is SpatialResourceCell:
		(value as SpatialResourceCell).set_liked(liked)


func _on_library_changed() -> void:
	_dirty = true
	if _current_folder_id != AssetLibraryService.FOLDER_ANY and library != null and library.get_folder(_current_folder_id).is_empty():
		_current_folder_id = AssetLibraryService.FOLDER_ANY
	if visible and not _navigation_suspended and not _is_local_modal_open():
		call_deferred("_reload_records", true)


func _on_scroll_speed_slider_changed(value: float) -> void:
	if settings == null:
		_scroll_speed_scale = clampf(value, AppSettingsStore.MIN_SPATIAL_LIBRARY_SCROLL_SPEED, AppSettingsStore.MAX_SPATIAL_LIBRARY_SCROLL_SPEED)
		_sync_scroll_speed_ui()
		return
	settings.set_spatial_library_scroll_speed(value)


func _on_gesture_scroll_speed_previewed(value: float) -> void:
	if settings != null:
		settings.set_spatial_library_scroll_speed(value)
	else:
		_scroll_speed_scale = value
		_sync_scroll_speed_ui()


func _on_gesture_scroll_speed_committed(value: float) -> void:
	if settings != null:
		settings.set_spatial_library_scroll_speed(value)
	_set_local_modal_state(false)


func _on_gesture_scroll_speed_cancelled(original_value: float) -> void:
	if settings != null:
		settings.set_spatial_library_scroll_speed(original_value)
	else:
		_scroll_speed_scale = original_value
		_sync_scroll_speed_ui()
	_set_local_modal_state(false)


func _on_settings_changed(snapshot: Dictionary) -> void:
	_apply_settings_snapshot(snapshot)


func _apply_settings_snapshot(snapshot: Dictionary) -> void:
	_scroll_speed_scale = clampf(
		float(snapshot.get("spatial_library_scroll_speed", AppSettingsStore.DEFAULT_SPATIAL_LIBRARY_SCROLL_SPEED)),
		AppSettingsStore.MIN_SPATIAL_LIBRARY_SCROLL_SPEED,
		AppSettingsStore.MAX_SPATIAL_LIBRARY_SCROLL_SPEED
	)
	_sync_scroll_speed_ui()


func _on_image_texture_ready(asset_id: String) -> void:
	_refresh_cell_preview(asset_id)


func _on_video_thumbnail_ready(asset_id: String) -> void:
	_refresh_cell_preview(asset_id)


func _on_audio_waveform_ready(asset_id: String) -> void:
	_refresh_cell_preview(asset_id)


func _on_pdf_page_ready(asset_id: String, page_index: int) -> void:
	if page_index == 0:
		_refresh_cell_preview(asset_id)


func _on_locale_changed(_locale: String) -> void:
	_refresh_cursor_navigation_button()
	_update_labels()
	for value: Variant in _cells_by_id.values():
		if value is SpatialResourceCell:
			(value as SpatialResourceCell).refresh_locale()
	for value: Variant in _folder_portals_by_id.values():
		if value is SpatialFolderPortal:
			(value as SpatialFolderPortal).refresh_locale()
	_refresh_folder_header()
	queue_redraw()
