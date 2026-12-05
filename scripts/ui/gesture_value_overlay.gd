# SPDX-License-Identifier: GPL-3.0-or-later
class_name GestureValueOverlay
extends Control

signal value_previewed(value: float)
signal value_committed(value: float)
signal value_cancelled(original_value: float)

const TRACK_HALF_WIDTH: float = 310.0
const TRACK_Y_OFFSET: float = 42.0
const TICK_COUNT: int = 10

enum DisplayMode {
	LOCALIZED_NUMBER,
	MEDIA_TIME,
	DISCRETE_LABEL,
}

var _title_key: String = ""
var _format_key: String = "ui.format.scale_two_decimals"
var _display_mode: DisplayMode = DisplayMode.LOCALIZED_NUMBER
var _discrete_labels: PackedStringArray = PackedStringArray()
var _minimum: float = 0.0
var _maximum: float = 1.0
var _step: float = 0.01
var _original_value: float = 0.0
var _value: float = 0.0
var _origin: Vector2 = Vector2.ZERO
var _previous_focus: Control
var _decision_pie: GestureDecisionPie


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_as_relative = false
	z_index = 1700
	set_process(false)
	_decision_pie = GestureDecisionPie.new()
	_decision_pie.confirmed.connect(_commit)
	_decision_pie.cancelled.connect(_cancel)
	add_child(_decision_pie)


func open_value(
	title_key: String,
	minimum: float,
	maximum: float,
	step: float,
	current_value: float,
	format_key: String = "ui.format.scale_two_decimals"
) -> void:
	_display_mode = DisplayMode.LOCALIZED_NUMBER
	_discrete_labels = PackedStringArray()
	_open_value_internal(title_key, minimum, maximum, step, current_value, format_key)


func open_media_time(title_key: String, maximum_seconds: float, current_seconds: float, step: float = 0.25) -> void:
	open_media_time_range(title_key, 0.0, maximum_seconds, current_seconds, step)


func open_media_time_range(
	title_key: String,
	minimum_seconds: float,
	maximum_seconds: float,
	current_seconds: float,
	step: float = 0.25
) -> void:
	_display_mode = DisplayMode.MEDIA_TIME
	_discrete_labels = PackedStringArray()
	_open_value_internal(title_key, minimum_seconds, maximum_seconds, step, current_seconds, "")


func open_discrete_labels(title_key: String, labels: PackedStringArray, current_index: int) -> void:
	if labels.is_empty():
		return
	_display_mode = DisplayMode.DISCRETE_LABEL
	_discrete_labels = labels.duplicate()
	var safe_index: int = clampi(current_index, 0, labels.size() - 1)
	_open_value_internal(title_key, 0.0, float(labels.size() - 1), 1.0, float(safe_index), "")


func _open_value_internal(
	title_key: String,
	minimum: float,
	maximum: float,
	step: float,
	current_value: float,
	format_key: String
) -> void:
	_title_key = title_key
	_minimum = minf(minimum, maximum)
	_maximum = maxf(minimum, maximum)
	_step = maxf(step, 0.0001)
	_format_key = format_key
	_original_value = _snap_value(clampf(current_value, _minimum, _maximum))
	_value = _original_value
	_previous_focus = get_viewport().gui_get_focus_owner()
	visible = true
	move_to_front()
	_origin = size * 0.5
	grab_focus()
	get_viewport().warp_mouse(_origin)
	queue_redraw()


func close_without_signal() -> void:
	visible = false
	if _decision_pie != null:
		_decision_pie.close()
	_restore_focus()


func is_open() -> bool:
	return visible


func get_value() -> float:
	return _value


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if _decision_pie != null and _decision_pie.handle_input(event):
		accept_event()
		return
	if event is InputEventMouseMotion:
		_update_from_pointer((event as InputEventMouseMotion).position)
		accept_event()
		return
	if event is InputEventMouseButton:
		var mouse: InputEventMouseButton = event as InputEventMouseButton
		if not mouse.pressed:
			return
		if mouse.button_index == MOUSE_BUTTON_LEFT:
			_commit()
			accept_event()
		elif mouse.button_index == MOUSE_BUTTON_RIGHT:
			_cancel()
			accept_event()
		return
	if event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		if not key.pressed or key.echo:
			return
		if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
			_commit()
			accept_event()
		elif key.keycode == KEY_ESCAPE:
			_cancel()
			accept_event()
		elif key.keycode == KEY_LEFT:
			_set_value(_value - _step)
			accept_event()
		elif key.keycode == KEY_RIGHT:
			_set_value(_value + _step)
			accept_event()


func _update_from_pointer(position: Vector2) -> void:
	var dx: float = position.x - _origin.x
	var normalized: float = clampf(dx / TRACK_HALF_WIDTH, -1.0, 1.0)
	var next_value: float = _original_value
	if normalized >= 0.0:
		next_value = lerpf(_original_value, _maximum, normalized)
	else:
		next_value = lerpf(_original_value, _minimum, -normalized)
	_set_value(next_value)


func _set_value(value: float) -> void:
	var normalized: float = _snap_value(clampf(value, _minimum, _maximum))
	if is_equal_approx(_value, normalized):
		return
	_value = normalized
	value_previewed.emit(_value)
	queue_redraw()


func _snap_value(value: float) -> float:
	if _step <= 0.0:
		return value
	var steps: float = round((value - _minimum) / _step)
	return clampf(_minimum + steps * _step, _minimum, _maximum)


func _commit() -> void:
	if not visible:
		return
	var committed: float = _value
	visible = false
	if _decision_pie != null:
		_decision_pie.close()
	_restore_focus()
	value_committed.emit(committed)


func _cancel() -> void:
	if not visible:
		return
	var original: float = _original_value
	visible = false
	if _decision_pie != null:
		_decision_pie.close()
	_restore_focus()
	value_cancelled.emit(original)


func _restore_focus() -> void:
	if _previous_focus != null and is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree():
		_previous_focus.grab_focus()
	_previous_focus = null


func _formatted_value() -> String:
	match _display_mode:
		DisplayMode.MEDIA_TIME:
			return _format_media_time(_value)
		DisplayMode.DISCRETE_LABEL:
			var index: int = clampi(roundi(_value), 0, maxi(0, _discrete_labels.size() - 1))
			return _discrete_labels[index] if not _discrete_labels.is_empty() else str(index + 1)
		_:
			return NotLightL10n.text(_format_key) % _value


func _format_media_time(seconds: float) -> String:
	var total: int = maxi(0, int(round(seconds)))
	var hours: int = total / 3600
	var minutes: int = (total % 3600) / 60
	var secs: int = total % 60
	if hours > 0:
		return NotLightL10n.text("ui.format.time_hms") % [hours, minutes, secs]
	return NotLightL10n.text("ui.format.time_ms") % [minutes, secs]


func _draw() -> void:
	if not visible:
		return
	var background: Color = NotLightTheme.semantic_color("background")
	var surface: Color = NotLightTheme.semantic_color("surface")
	var accent: Color = NotLightTheme.semantic_color("accent")
	var text_color: Color = NotLightTheme.semantic_color("text")
	var muted: Color = NotLightTheme.semantic_color("text_muted")
	var border: Color = NotLightTheme.semantic_color("border_strong")
	var font: Font = get_theme_default_font()
	var center: Vector2 = size * 0.5

	draw_rect(Rect2(Vector2.ZERO, size), Color(background, 0.58), true)
	for radius: float in [92.0, 146.0, 204.0]:
		draw_arc(center, radius, 0.0, TAU, 96, Color(accent, 0.045), 1.0, true)

	var title: String = NotLightL10n.text(_title_key)
	draw_string(font, Vector2(center.x - 280.0, center.y - 112.0), title, HORIZONTAL_ALIGNMENT_CENTER, 560.0, 22, text_color)
	var formatted: String = _formatted_value()
	draw_string(font, Vector2(center.x - 180.0, center.y - 62.0), formatted, HORIZONTAL_ALIGNMENT_CENTER, 360.0, 34, accent)

	var track_y: float = center.y + TRACK_Y_OFFSET
	var start: Vector2 = Vector2(center.x - TRACK_HALF_WIDTH, track_y)
	var finish: Vector2 = Vector2(center.x + TRACK_HALF_WIDTH, track_y)
	draw_line(start, finish, Color(border, 0.54), 2.0, true)
	for index: int in range(TICK_COUNT + 1):
		var t: float = float(index) / float(TICK_COUNT)
		var x: float = lerpf(start.x, finish.x, t)
		var height: float = 10.0 if index % 5 == 0 else 6.0
		draw_line(Vector2(x, track_y - height), Vector2(x, track_y + height), Color(border, 0.42), 1.0, true)

	var value_t: float = inverse_lerp(_minimum, _maximum, _value) if not is_equal_approx(_minimum, _maximum) else 0.5
	var value_x: float = lerpf(start.x, finish.x, value_t)
	draw_line(start, Vector2(value_x, track_y), Color(accent, 0.78), 4.0, true)
	draw_circle(Vector2(value_x, track_y), 11.0, Color(surface, 0.98), true, -1.0, true)
	draw_arc(Vector2(value_x, track_y), 11.0, 0.0, TAU, 48, Color(accent, 0.96), 2.0, true)
	draw_circle(Vector2(value_x, track_y), 4.0, Color(accent, 0.96), true, -1.0, true)

	var hint: String = NotLightL10n.text("gesture_value.hint")
	draw_string(font, Vector2(center.x - 310.0, track_y + 58.0), hint, HORIZONTAL_ALIGNMENT_CENTER, 620.0, 14, muted)
