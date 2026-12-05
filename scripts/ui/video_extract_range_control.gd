# SPDX-License-Identifier: GPL-3.0-or-later
class_name VideoExtractRangeControl
extends Control

signal range_changed(start_seconds: float, end_seconds: float)
signal invalid_range_requested
signal handle_previewed(handle: int, seconds: float)
signal playhead_requested(seconds: float)

const TRACK_MARGIN: float = 18.0
const TRACK_HEIGHT: float = 18.0
const HANDLE_WIDTH: float = 14.0
const HANDLE_HEIGHT: float = 42.0
const HANDLE_HIT_RADIUS: float = 20.0
const MIN_GAP_SECONDS: float = 0.10

enum Handle {
	NONE,
	START,
	END,
}

var _duration: float = 1.0
var _start_seconds: float = 0.0
var _end_seconds: float = 1.0
var _playhead_seconds: float = 0.0
var _drag_handle: Handle = Handle.NONE
var _hover_handle: Handle = Handle.NONE
var _keyboard_handle: Handle = Handle.START


func _init() -> void:
	custom_minimum_size = Vector2(0.0, 74.0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	mouse_exited.connect(_on_mouse_exited)


func configure(duration_seconds: float, start_seconds: float, end_seconds: float) -> void:
	_duration = maxf(duration_seconds, MIN_GAP_SECONDS)
	_start_seconds = clampf(start_seconds, 0.0, _duration)
	_end_seconds = clampf(end_seconds, 0.0, _duration)
	if _end_seconds - _start_seconds < MIN_GAP_SECONDS:
		_end_seconds = minf(_duration, _start_seconds + MIN_GAP_SECONDS)
		_start_seconds = minf(_start_seconds, maxf(0.0, _end_seconds - MIN_GAP_SECONDS))
	_playhead_seconds = clampf(_playhead_seconds, 0.0, _duration)
	queue_redraw()


func set_range(start_seconds: float, end_seconds: float, emit_change: bool = false) -> bool:
	var start_value: float = clampf(start_seconds, 0.0, _duration)
	var end_value: float = clampf(end_seconds, 0.0, _duration)
	if end_value - start_value < MIN_GAP_SECONDS:
		invalid_range_requested.emit()
		return false
	_start_seconds = start_value
	_end_seconds = end_value
	queue_redraw()
	if emit_change:
		range_changed.emit(_start_seconds, _end_seconds)
	return true


func set_start_time(start_seconds: float, emit_change: bool = false) -> bool:
	var value: float = clampf(start_seconds, 0.0, _duration)
	if _end_seconds - value < MIN_GAP_SECONDS:
		invalid_range_requested.emit()
		return false
	_start_seconds = value
	queue_redraw()
	if emit_change:
		range_changed.emit(_start_seconds, _end_seconds)
	return true


func set_end_time(end_seconds: float, emit_change: bool = false) -> bool:
	var value: float = clampf(end_seconds, 0.0, _duration)
	if value - _start_seconds < MIN_GAP_SECONDS:
		invalid_range_requested.emit()
		return false
	_end_seconds = value
	queue_redraw()
	if emit_change:
		range_changed.emit(_start_seconds, _end_seconds)
	return true


func set_playhead(seconds: float) -> void:
	_playhead_seconds = clampf(seconds, 0.0, _duration)
	queue_redraw()


func get_start_time() -> float:
	return _start_seconds


func get_end_time() -> float:
	return _end_seconds


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse: InputEventMouseButton = event as InputEventMouseButton
		if mouse.button_index != MOUSE_BUTTON_LEFT:
			return
		if mouse.pressed:
			grab_focus()
			_drag_handle = _nearest_handle(mouse.position.x)
			if _drag_handle != Handle.NONE:
				_keyboard_handle = _drag_handle
				_apply_pointer(mouse.position.x)
			else:
				_playhead_seconds = _value_for_x(mouse.position.x)
				playhead_requested.emit(_playhead_seconds)
				queue_redraw()
		else:
			_drag_handle = Handle.NONE
		accept_event()
		return
	if event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		if _drag_handle != Handle.NONE:
			_apply_pointer(motion.position.x)
			mouse_default_cursor_shape = Control.CURSOR_HSIZE
			accept_event()
			return
		var next_hover: Handle = _nearest_handle(motion.position.x)
		if next_hover != _hover_handle:
			_hover_handle = next_hover
			queue_redraw()
		mouse_default_cursor_shape = Control.CURSOR_HSIZE if _hover_handle != Handle.NONE else Control.CURSOR_POINTING_HAND
	if event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		if not key.pressed or key.echo:
			return
		var step: float = 0.05 if not key.shift_pressed else 0.5
		if key.keycode == KEY_LEFT:
			_nudge_active(-step)
			accept_event()
		elif key.keycode == KEY_RIGHT:
			_nudge_active(step)
			accept_event()


func _on_mouse_exited() -> void:
	if _drag_handle != Handle.NONE:
		return
	_hover_handle = Handle.NONE
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	queue_redraw()


func _nudge_active(delta_seconds: float) -> void:
	var changed: bool = false
	var preview_value: float = _start_seconds
	if _keyboard_handle == Handle.END:
		changed = set_end_time(_end_seconds + delta_seconds, true)
		preview_value = _end_seconds
	else:
		changed = set_start_time(_start_seconds + delta_seconds, true)
		preview_value = _start_seconds
	if changed:
		handle_previewed.emit(int(_keyboard_handle), preview_value)


func _nearest_handle(pointer_x: float) -> Handle:
	var start_x: float = _x_for_value(_start_seconds)
	var end_x: float = _x_for_value(_end_seconds)
	var start_distance: float = absf(pointer_x - start_x)
	var end_distance: float = absf(pointer_x - end_x)
	if start_distance <= HANDLE_HIT_RADIUS or end_distance <= HANDLE_HIT_RADIUS:
		return Handle.START if start_distance <= end_distance else Handle.END
	return Handle.NONE


func _apply_pointer(pointer_x: float) -> void:
	var value: float = _value_for_x(pointer_x)
	if _drag_handle == Handle.START:
		if _end_seconds - value < MIN_GAP_SECONDS:
			invalid_range_requested.emit()
			value = maxf(0.0, _end_seconds - MIN_GAP_SECONDS)
		_start_seconds = value
	else:
		if value - _start_seconds < MIN_GAP_SECONDS:
			invalid_range_requested.emit()
			value = minf(_duration, _start_seconds + MIN_GAP_SECONDS)
		_end_seconds = value
	range_changed.emit(_start_seconds, _end_seconds)
	handle_previewed.emit(int(_drag_handle), value)
	queue_redraw()


func _value_for_x(pointer_x: float) -> float:
	var left: float = TRACK_MARGIN
	var right: float = maxf(left + 1.0, size.x - TRACK_MARGIN)
	var normalized: float = clampf(inverse_lerp(left, right, pointer_x), 0.0, 1.0)
	return normalized * _duration


func _x_for_value(value: float) -> float:
	var left: float = TRACK_MARGIN
	var right: float = maxf(left + 1.0, size.x - TRACK_MARGIN)
	return lerpf(left, right, clampf(value / _duration, 0.0, 1.0))


func _draw() -> void:
	var center_y: float = size.y * 0.5
	var left: float = TRACK_MARGIN
	var right: float = maxf(left + 1.0, size.x - TRACK_MARGIN)
	var start_x: float = _x_for_value(_start_seconds)
	var end_x: float = _x_for_value(_end_seconds)
	var playhead_x: float = _x_for_value(_playhead_seconds)
	var surface: Color = NotLightTheme.semantic_color("surface")
	var surface_alt: Color = NotLightTheme.semantic_color("surface_alt")
	var border: Color = NotLightTheme.semantic_color("border_strong")
	var accent: Color = NotLightTheme.semantic_color("accent")
	var accent_soft: Color = NotLightTheme.semantic_color("accent_soft")
	var text: Color = NotLightTheme.semantic_color("text")
	var muted: Color = NotLightTheme.semantic_color("text_muted")
	var card_rect: Rect2 = Rect2(Vector2(0.0, 5.0), Vector2(size.x, maxf(1.0, size.y - 10.0)))
	draw_style_box(_outlined_box(surface_alt, Color(border, 0.46), 12.0), card_rect)
	var track_top: float = center_y - TRACK_HEIGHT * 0.5
	var track_rect: Rect2 = Rect2(Vector2(left, track_top), Vector2(right - left, TRACK_HEIGHT))
	draw_style_box(_outlined_box(surface, Color(border, 0.54), 9.0), track_rect)
	for tick_index: int in range(1, 4):
		var tick_x: float = lerpf(left, right, float(tick_index) / 4.0)
		draw_line(Vector2(tick_x, track_top + 5.0), Vector2(tick_x, track_top + TRACK_HEIGHT - 5.0), Color(muted, 0.25), 1.0, true)
	var selected_rect: Rect2 = Rect2(Vector2(start_x, track_top), Vector2(maxf(1.0, end_x - start_x), TRACK_HEIGHT))
	draw_style_box(_rounded_box(Color(accent_soft, 0.96), 8.0), selected_rect)
	draw_rect(selected_rect, Color(accent, 0.90), false, 1.5)
	draw_rect(Rect2(Vector2(left, track_top), Vector2(maxf(0.0, start_x - left), TRACK_HEIGHT)), Color(muted, 0.16), true)
	draw_rect(Rect2(Vector2(end_x, track_top), Vector2(maxf(0.0, right - end_x), TRACK_HEIGHT)), Color(muted, 0.16), true)
	_draw_trim_handle(start_x, center_y, Handle.START, _keyboard_handle == Handle.START or _hover_handle == Handle.START or _drag_handle == Handle.START, accent, surface)
	_draw_trim_handle(end_x, center_y, Handle.END, _keyboard_handle == Handle.END or _hover_handle == Handle.END or _drag_handle == Handle.END, accent, surface)
	draw_line(Vector2(playhead_x, track_top - 15.0), Vector2(playhead_x, track_top + TRACK_HEIGHT + 15.0), Color(text, 0.88), 2.0, true)
	var playhead_marker: PackedVector2Array = PackedVector2Array([
		Vector2(playhead_x - 5.0, track_top - 15.0),
		Vector2(playhead_x + 5.0, track_top - 15.0),
		Vector2(playhead_x, track_top - 9.0),
	])
	draw_colored_polygon(playhead_marker, Color(text, 0.94))
	if has_focus():
		draw_style_box(_outlined_box(Color.TRANSPARENT, Color(accent, 0.28), 12.0), card_rect)


func _draw_trim_handle(x: float, center_y: float, handle: Handle, active: bool, accent: Color, surface: Color) -> void:
	var width: float = HANDLE_WIDTH + (2.0 if active else 0.0)
	var rect: Rect2 = Rect2(Vector2(x - width * 0.5, center_y - HANDLE_HEIGHT * 0.5), Vector2(width, HANDLE_HEIGHT))
	var handle_color: Color = accent.lightened(0.06) if active else accent
	draw_style_box(_rounded_box(handle_color, 5.0), rect)
	var grip_center_x: float = x + (1.0 if handle == Handle.START else -1.0)
	draw_line(Vector2(grip_center_x - 2.0, center_y - 7.0), Vector2(grip_center_x - 2.0, center_y + 7.0), Color(surface, 0.95), 1.5, true)
	draw_line(Vector2(grip_center_x + 2.0, center_y - 7.0), Vector2(grip_center_x + 2.0, center_y + 7.0), Color(surface, 0.95), 1.5, true)


func _rounded_box(color: Color, radius: float) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = color
	var corner: int = maxi(0, int(round(radius)))
	box.corner_radius_top_left = corner
	box.corner_radius_top_right = corner
	box.corner_radius_bottom_left = corner
	box.corner_radius_bottom_right = corner
	return box


func _outlined_box(color: Color, border_color: Color, radius: float) -> StyleBoxFlat:
	var box: StyleBoxFlat = _rounded_box(color, radius)
	box.border_color = border_color
	box.set_border_width_all(1)
	return box
