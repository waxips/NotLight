# SPDX-License-Identifier: GPL-3.0-or-later
class_name HandwritingInkCanvas
extends Control

signal expression_changed

const MIN_POINT_DISTANCE: float = 2.0

var _expression: InkExpression = InkExpression.new()
var _active_stroke: PackedVector2Array = PackedVector2Array()
var _input_enabled: bool = true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	clip_contents = true
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(640.0, 360.0)


func set_input_enabled(enabled: bool) -> void:
	_input_enabled = enabled
	mouse_default_cursor_shape = Control.CURSOR_CROSS if enabled else Control.CURSOR_ARROW


func expression_copy() -> InkExpression:
	return _expression.duplicate_expression()


func set_expression(expression: InkExpression) -> void:
	_expression = expression.duplicate_expression() if expression != null else InkExpression.new()
	_active_stroke = PackedVector2Array()
	queue_redraw()
	expression_changed.emit()


func clear_expression() -> void:
	_expression.clear()
	_active_stroke = PackedVector2Array()
	queue_redraw()
	expression_changed.emit()


func undo_stroke() -> bool:
	if not _expression.undo_last_stroke():
		return false
	queue_redraw()
	expression_changed.emit()
	return true


func is_empty() -> bool:
	return _expression.is_empty() and _active_stroke.is_empty()


func _gui_input(event: InputEvent) -> void:
	if not _input_enabled:
		return
	if event is InputEventMouseButton:
		var button: InputEventMouseButton = event as InputEventMouseButton
		if button.button_index != MOUSE_BUTTON_LEFT:
			return
		if button.pressed:
			grab_focus()
			_active_stroke = PackedVector2Array([button.position])
		else:
			_finish_active_stroke()
		accept_event()
		return
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		if _active_stroke.is_empty():
			_active_stroke = PackedVector2Array([motion.position])
		elif _active_stroke[_active_stroke.size() - 1].distance_to(motion.position) >= MIN_POINT_DISTANCE:
			_active_stroke.append(motion.position)
			queue_redraw()
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if not _input_enabled or event is not InputEventKey:
		return
	var key: InputEventKey = event as InputEventKey
	if not key.pressed or key.echo:
		return
	if (key.ctrl_pressed or key.meta_pressed) and key.keycode == KEY_Z:
		undo_stroke()
		get_viewport().set_input_as_handled()


func _finish_active_stroke() -> void:
	if _active_stroke.is_empty():
		return
	_expression.add_stroke(_active_stroke)
	_active_stroke = PackedVector2Array()
	queue_redraw()
	expression_changed.emit()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), NotLightTheme.semantic_color("surface"), true)
	var ink_color: Color = NotLightTheme.semantic_color("text")
	for stroke: PackedVector2Array in _expression.strokes():
		_draw_stroke(stroke, ink_color)
	_draw_stroke(_active_stroke, ink_color)


func _draw_stroke(stroke: PackedVector2Array, color: Color) -> void:
	if stroke.is_empty():
		return
	if stroke.size() == 1:
		draw_circle(stroke[0], 2.2, color, true, -1.0, true)
		return
	draw_polyline(stroke, color, 3.2, true)
