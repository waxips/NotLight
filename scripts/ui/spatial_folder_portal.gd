# SPDX-License-Identifier: GPL-3.0-or-later
class_name SpatialFolderPortal
extends Control

signal focus_requested(folder_id: String)
signal open_requested(folder_id: String)

const BASE_SIZE: Vector2 = Vector2(292.0, 132.0)
const VISUAL_RESPONSE_HZ: float = 14.0

var folder_id: String = ""
var _display_name: String = ""
var _resource_count: int = 0
var _child_count: int = 0
var _focused: bool = false
var _hovered: bool = false
var _visual_focus: float = 0.0
var _input_enabled: bool = true

var _icon: TextureRect
var _title: Label
var _meta: Label
var _hint: Label


func _ready() -> void:
	custom_minimum_size = BASE_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	clip_contents = false
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	gui_input.connect(_on_gui_input)
	resized.connect(_update_geometry)
	_build_content()
	_update_geometry()
	set_process(false)


func configure(record: Dictionary, resource_count: int, child_count: int) -> void:
	folder_id = str(record.get("id", "")).strip_edges()
	_display_name = str(record.get("name", NotLightL10n.text("library.folder.default_name"))).strip_edges()
	if _display_name.is_empty():
		_display_name = NotLightL10n.text("library.folder.default_name")
	_resource_count = maxi(0, resource_count)
	_child_count = maxi(0, child_count)
	_refresh_text()
	queue_redraw()


func set_input_enabled(enabled: bool) -> void:
	_input_enabled = enabled
	mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE
	if not enabled and _hovered:
		_hovered = false
		set_process(true)
		queue_redraw()


func set_focused(focused: bool) -> void:
	if _focused == focused:
		return
	_focused = focused
	set_process(true)
	queue_redraw()


func refresh_locale() -> void:
	_refresh_text()


func _process(delta: float) -> void:
	var target: float = 1.0 if (_focused or _hovered) else 0.0
	var weight: float = 1.0 - exp(-VISUAL_RESPONSE_HZ * maxf(0.0, delta))
	_visual_focus = lerpf(_visual_focus, target, weight)
	if absf(_visual_focus - target) < 0.002:
		_visual_focus = target
		set_process(false)
	var scale_value: float = 1.0 + _visual_focus * 0.035
	scale = Vector2.ONE * scale_value
	z_index = 3 if (_focused or _hovered or _visual_focus > 0.02) else 1
	queue_redraw()


func _draw() -> void:
	var surface: Color = NotLightTheme.semantic_color("surface")
	var surface_alt: Color = NotLightTheme.semantic_color("surface_alt")
	var accent: Color = NotLightTheme.semantic_color("accent")
	var border: Color = NotLightTheme.semantic_color("border_strong")
	var fill: Color = surface_alt.lerp(surface, 0.42 + _visual_focus * 0.24)
	fill.a = 0.90
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = fill
	style.corner_radius_top_left = 24
	style.corner_radius_top_right = 24
	style.corner_radius_bottom_left = 24
	style.corner_radius_bottom_right = 24
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color(accent if _visual_focus > 0.10 else border, 0.34 + _visual_focus * 0.50)
	style.shadow_color = Color(accent, 0.05 + _visual_focus * 0.10)
	style.shadow_size = int(round(8.0 + _visual_focus * 7.0))
	draw_style_box(style, Rect2(Vector2.ZERO, size))

	# Portal mouth: a subtle inset that makes folders feel like places one can enter,
	# not merely another rectangular card in the resource grid.
	var mouth_rect: Rect2 = Rect2(Vector2(18.0, size.y - 25.0), Vector2(maxf(0.0, size.x - 36.0), 7.0))
	draw_style_box(_portal_mouth_style(accent, border), mouth_rect)


func _portal_mouth_style(accent: Color, border: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(accent, 0.18 + _visual_focus * 0.24)
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = Color(accent if _visual_focus > 0.08 else border, 0.22 + _visual_focus * 0.46)
	return style


func _build_content() -> void:
	_icon = TextureRect.new()
	_icon.texture = load("res://assets/icons/folder.svg") as Texture2D
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon)

	_title = Label.new()
	_title.theme_type_variation = "TitleLabel"
	_title.add_theme_font_size_override("font_size", 20)
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title)

	_meta = Label.new()
	_meta.theme_type_variation = "CaptionStrongLabel"
	_meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_meta)

	_hint = Label.new()
	NotLightL10n.bind_text(_hint, "spatial_folders.enter_hint")
	_hint.theme_type_variation = "CaptionLabel"
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)


func _update_geometry() -> void:
	pivot_offset = size * 0.5
	if _icon != null:
		_icon.position = Vector2(18.0, 21.0)
		_icon.size = Vector2(48.0, 48.0)
	if _title != null:
		_title.position = Vector2(78.0, 20.0)
		_title.size = Vector2(maxf(0.0, size.x - 96.0), 32.0)
	if _meta != null:
		_meta.position = Vector2(78.0, 55.0)
		_meta.size = Vector2(maxf(0.0, size.x - 96.0), 24.0)
	if _hint != null:
		_hint.position = Vector2(18.0, 88.0)
		_hint.size = Vector2(maxf(0.0, size.x - 36.0), 22.0)


func _refresh_text() -> void:
	if _title != null:
		_title.text = _display_name
	if _meta != null:
		_meta.text = NotLightL10n.text("spatial_folders.portal_meta", {
			"resources": _resource_count,
			"folders": _child_count,
		})


func _on_mouse_entered() -> void:
	if not _input_enabled:
		return
	_hovered = true
	set_process(true)
	if not folder_id.is_empty():
		focus_requested.emit(folder_id)
	queue_redraw()


func _on_mouse_exited() -> void:
	_hovered = false
	set_process(true)
	queue_redraw()


func _on_gui_input(event: InputEvent) -> void:
	if not _input_enabled or event is not InputEventMouseButton:
		return
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	if mouse.button_index == MOUSE_BUTTON_LEFT and not mouse.pressed and not folder_id.is_empty():
		# Folder activation is local to the portal itself. Hover establishes motor focus;
		# clicking unrelated chrome or empty space never enters a hovered folder.
		open_requested.emit(folder_id)
		accept_event()
