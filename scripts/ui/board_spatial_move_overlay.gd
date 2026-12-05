# SPDX-License-Identifier: GPL-3.0-or-later
class_name BoardSpatialMoveOverlay
extends Control

signal pointer_moved(viewport_position: Vector2)
signal committed
signal cancelled

var _decision_pie: GestureDecisionPie
var _hint: Label
var _active: bool = false


func _ready() -> void:
	z_index = 455
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func open_overlay() -> void:
	_active = true
	visible = true
	grab_focus()
	_emit_pointer_position(get_local_mouse_position())


func close_overlay() -> void:
	_active = false
	visible = false
	if _decision_pie != null and _decision_pie.is_active():
		_decision_pie.close()


func is_open() -> bool:
	return visible and _active


func _build_ui() -> void:
	_hint = Label.new()
	NotLightL10n.bind_text(_hint, "board.move_spatial.hint")
	_hint.theme_type_variation = "FloatingHintLabel"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_hint.position = Vector2(-270.0, 18.0)
	_hint.size = Vector2(540.0, 42.0)
	add_child(_hint)

	_decision_pie = GestureDecisionPie.new()
	_decision_pie.confirmed.connect(_on_confirmed)
	_decision_pie.cancelled.connect(_on_cancelled)
	add_child(_decision_pie)


func _gui_input(event: InputEvent) -> void:
	if not _active:
		return
	if _decision_pie != null and _decision_pie.handle_input(event):
		accept_event()
		return
	if event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		_emit_pointer_position(motion.position)
		accept_event()
		return
	if event is InputEventMouseButton:
		var button: InputEventMouseButton = event as InputEventMouseButton
		if button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
			_on_confirmed()
			accept_event()
			return
		if button.pressed and button.button_index == MOUSE_BUTTON_RIGHT:
			_on_cancelled()
			accept_event()
		return
	if event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		if not key.pressed or key.echo:
			return
		if key.keycode == KEY_ESCAPE:
			_on_cancelled()
			accept_event()
		elif key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
			_on_confirmed()
			accept_event()


func _emit_pointer_position(local_position: Vector2) -> void:
	# Keep this modal surface coordinate-agnostic. The consumer receives a true
	# Viewport-space pointer and converts it into its own local coordinate system.
	pointer_moved.emit(get_global_transform_with_canvas() * local_position)


func _on_confirmed() -> void:
	if not _active:
		return
	_active = false
	visible = false
	committed.emit()


func _on_cancelled() -> void:
	if not _active:
		return
	_active = false
	visible = false
	cancelled.emit()
