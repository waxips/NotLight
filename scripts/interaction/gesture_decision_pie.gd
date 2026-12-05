# SPDX-License-Identifier: GPL-3.0-or-later
class_name GestureDecisionPie
extends Control

signal confirmed
signal cancelled

enum Choice {
	NONE,
	CONFIRM,
	CANCEL,
}


var _motor: DecisionGestureConfig = DecisionGestureConfig.new()
var _bindings: InteractionGestureBindings = InteractionGestureBindings.new()
var _active: bool = false
var _origin: Vector2 = Vector2.ZERO
var _pointer: Vector2 = Vector2.ZERO
var _choice: Choice = Choice.NONE
var _confirm_enabled: bool = true
var _cancel_enabled: bool = true


func _ready() -> void:
	_motor = InteractionConfigCatalog.decision_motor()
	_bindings = InteractionConfigCatalog.gesture_bindings()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	visible = false
	z_as_relative = false
	z_index = RenderingServer.CANVAS_ITEM_Z_MAX


func is_active() -> bool:
	return _active


func set_choice_availability(confirm_enabled: bool, cancel_enabled: bool = true) -> void:
	_confirm_enabled = confirm_enabled
	_cancel_enabled = cancel_enabled
	if (_choice == Choice.CONFIRM and not _confirm_enabled) or (_choice == Choice.CANCEL and not _cancel_enabled):
		_choice = Choice.NONE
	queue_redraw()


func open_at(position: Vector2) -> void:
	_origin = position
	_pointer = position
	_choice = Choice.NONE
	_active = true
	visible = true
	queue_redraw()


func close() -> void:
	_active = false
	visible = false
	_choice = Choice.NONE
	queue_redraw()


func handle_input(event: InputEvent) -> bool:
	if event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		if _bindings.matches_decision_trigger(key):
			if key.pressed and not key.echo:
				if not _active:
					open_at(get_local_mouse_position())
				return true
			if not key.pressed and _active:
				_commit_choice()
				return true
		if _active and key.pressed and not key.echo and _bindings.matches_decision_cancel(key):
			close()
			cancelled.emit()
			return true
	if not _active:
		return false
	if event is InputEventMouseMotion:
		_pointer = (event as InputEventMouseMotion).position
		_update_choice()
		return true
	return false



func _update_choice() -> void:
	var delta: Vector2 = _pointer - _origin
	if delta.length() <= _motor.deadzone_radius:
		_choice = Choice.NONE
	elif absf(delta.y) >= absf(delta.x) * _motor.vertical_axis_ratio:
		_choice = Choice.CONFIRM if delta.y < 0.0 else Choice.CANCEL
	else:
		# Diagonal motor movement remains forgiving: upper half confirms, lower
		# half cancels. This keeps the binary grammar stable around ↑ / ↓ without
		# requiring exact pie-cell hits.
		_choice = Choice.CONFIRM if delta.y <= 0.0 else Choice.CANCEL
	if (_choice == Choice.CONFIRM and not _confirm_enabled) or (_choice == Choice.CANCEL and not _cancel_enabled):
		_choice = Choice.NONE
	queue_redraw()


func _commit_choice() -> void:
	var choice: Choice = _choice
	close()
	match choice:
		Choice.CONFIRM:
			if _confirm_enabled:
				confirmed.emit()
		Choice.CANCEL:
			if _cancel_enabled:
				cancelled.emit()
		_:
			pass


func _draw() -> void:
	if not _active:
		return
	var surface: Color = NotLightTheme.semantic_color("surface")
	var accent: Color = NotLightTheme.semantic_color("accent")
	var danger: Color = NotLightTheme.semantic_color("danger")
	var border: Color = NotLightTheme.semantic_color("border_strong")
	var text: Color = NotLightTheme.semantic_color("text")
	var text_on_accent: Color = NotLightTheme.semantic_color("text_on_accent")
	var font: Font = get_theme_default_font()

	# Binary decision pies intentionally use only the vertical axis. It gives every
	# modal gesture the same tiny grammar: trigger + ↑ commits, trigger + ↓ cancels.
	_draw_half(font, true, surface, accent, border, text, text_on_accent)
	_draw_half(font, false, surface, danger, border, text, text_on_accent)
	draw_circle(_origin, _motor.inner_radius - 4.0, Color(surface, 0.98), true)
	draw_arc(_origin, _motor.inner_radius - 4.0, 0.0, TAU, 48, Color(border, 0.72), 1.2, true)


func _draw_half(
	font: Font,
	confirm_half: bool,
	surface: Color,
	active_color: Color,
	border: Color,
	text: Color,
	text_on_accent: Color
) -> void:
	var selected: bool = (_choice == Choice.CONFIRM) if confirm_half else (_choice == Choice.CANCEL)
	var enabled: bool = _confirm_enabled if confirm_half else _cancel_enabled
	var center_angle: float = -PI * 0.5 if confirm_half else PI * 0.5
	var start_angle: float = center_angle - PI * 0.45
	var end_angle: float = center_angle + PI * 0.45
	var polygon: PackedVector2Array = _annular_sector(_origin, _motor.inner_radius, _motor.outer_radius, start_angle, end_angle)
	var fill: Color = active_color if selected else Color(surface, 0.985 if enabled else 0.58)
	draw_colored_polygon(polygon, fill)
	var outline: PackedVector2Array = polygon.duplicate()
	outline.append(polygon[0])
	var outline_color: Color = active_color if selected else Color(border, 1.0 if enabled else 0.42)
	draw_polyline(outline, outline_color, 2.2 if selected else 1.2, true)
	var center: Vector2 = _origin + Vector2.from_angle(center_angle) * ((_motor.inner_radius + _motor.outer_radius) * 0.5)
	var label_key: String = "gesture_decision.confirm" if confirm_half else "gesture_decision.cancel"
	var label: String = NotLightL10n.text(label_key)
	var label_color: Color = text_on_accent if selected else Color(text, 1.0 if enabled else 0.42)
	draw_multiline_string(font, center + Vector2(-_motor.label_width * 0.5, -5.0), label, HORIZONTAL_ALIGNMENT_CENTER, _motor.label_width, _motor.font_size, 2, label_color)


func _annular_sector(center: Vector2, inner: float, outer: float, start_angle: float, end_angle: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in range(_motor.sector_steps + 1):
		var t: float = float(index) / float(_motor.sector_steps)
		points.append(center + Vector2.from_angle(lerpf(start_angle, end_angle, t)) * outer)
	for index: int in range(_motor.sector_steps, -1, -1):
		var t: float = float(index) / float(_motor.sector_steps)
		points.append(center + Vector2.from_angle(lerpf(start_angle, end_angle, t)) * inner)
	return points
