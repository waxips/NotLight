# SPDX-License-Identifier: GPL-3.0-or-later
class_name ContextualHistoryController
extends Control

signal history_action_applied

const HOLD_SECONDS: float = 0.34

var history: InteractionCommandHistory
var _overlay: CommandHistoryOverlay
var _hold_timer: Timer
var _hold_key: Key = KEY_NONE
var _hold_down: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_overlay = CommandHistoryOverlay.new()
	_overlay.steps_committed.connect(_on_steps_committed)
	_overlay.cancelled.connect(_clear_hold)
	add_child(_overlay)
	_hold_timer = Timer.new()
	_hold_timer.one_shot = true
	_hold_timer.wait_time = HOLD_SECONDS
	_hold_timer.timeout.connect(_on_hold_timeout)
	add_child(_hold_timer)


func configure(command_history: InteractionCommandHistory) -> void:
	history = command_history


func is_busy() -> bool:
	return _hold_down or (_overlay != null and _overlay.is_open())


func handle_input(event: InputEvent, enabled: bool = true) -> bool:
	if not enabled:
		return false
	if _overlay != null and _overlay.is_open():
		return _overlay.handle_input(event)
	if event is not InputEventKey:
		return false
	var key: InputEventKey = event as InputEventKey
	var physical: Key = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
	var command_modifier: bool = key.ctrl_pressed or key.meta_pressed
	if command_modifier and key.pressed and not key.echo:
		if physical == KEY_Z:
			var applied: bool = history != null and (history.redo() if key.shift_pressed else history.undo())
			if applied:
				history_action_applied.emit()
			return true
		if physical == KEY_Y:
			var redone: bool = history != null and history.redo()
			if redone:
				history_action_applied.emit()
			return true
		return false
	if key.alt_pressed or key.ctrl_pressed or key.meta_pressed or (physical != KEY_Z and physical != KEY_Y):
		return false
	if key.pressed:
		if key.echo:
			return _hold_down and physical == _hold_key
		if history == null:
			return false
		var can_open: bool = history.can_undo() if physical == KEY_Z else history.can_redo()
		if not can_open:
			return false
		_hold_key = physical
		_hold_down = true
		_hold_timer.start()
		return true
	if _hold_down and physical == _hold_key:
		_hold_down = false
		_hold_key = KEY_NONE
		_hold_timer.stop()
		return true
	return false


func _on_hold_timeout() -> void:
	if not _hold_down or history == null or _overlay == null:
		return
	var direction: CommandHistoryOverlay.Direction = CommandHistoryOverlay.Direction.UNDO if _hold_key == KEY_Z else CommandHistoryOverlay.Direction.REDO
	var labels: PackedStringArray = history.get_recent_undo_labels() if direction == CommandHistoryOverlay.Direction.UNDO else history.get_recent_redo_labels()
	_overlay.open_history(direction, labels)


func _on_steps_committed(direction: CommandHistoryOverlay.Direction, steps: int) -> void:
	_clear_hold()
	if history == null:
		return
	var changed: bool = false
	for _step: int in range(maxi(0, steps)):
		var applied: bool = history.undo() if direction == CommandHistoryOverlay.Direction.UNDO else history.redo()
		if not applied:
			break
		changed = true
	if changed:
		history_action_applied.emit()


func _clear_hold() -> void:
	_hold_down = false
	_hold_key = KEY_NONE
	if _hold_timer != null:
		_hold_timer.stop()
