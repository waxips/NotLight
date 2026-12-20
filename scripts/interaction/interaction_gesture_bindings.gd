# SPDX-License-Identifier: GPL-3.0-or-later
class_name InteractionGestureBindings
extends RefCounted

# These bindings affect only the optional motor layer. Conventional controls and
# application hotkeys remain owned by their normal UI/input paths.
var pie_trigger_key: Key = KEY_SPACE
var pie_cancel_key: Key = KEY_ESCAPE
var pie_text_input_requires_command_modifier: bool = true
var decision_trigger_key: Key = KEY_SPACE
var decision_cancel_key: Key = KEY_ESCAPE
var decision_text_input_requires_command_modifier: bool = true


func matches_pie_trigger(event: InputEventKey) -> bool:
	return _physical_or_logical_key(event) == pie_trigger_key


func matches_pie_cancel(event: InputEventKey) -> bool:
	return event.keycode == pie_cancel_key or _physical_or_logical_key(event) == pie_cancel_key


func matches_decision_trigger(event: InputEventKey) -> bool:
	return _physical_or_logical_key(event) == decision_trigger_key


func matches_decision_cancel(event: InputEventKey) -> bool:
	return event.keycode == decision_cancel_key or _physical_or_logical_key(event) == decision_cancel_key


func decision_trigger_display_name() -> String:
	# A headless display server cannot translate physical keys to a layout.
	# Keep normal desktop layout translation; only the display label falls back.
	var logical_key: Key = decision_trigger_key
	if DisplayServer.get_name() != "headless":
		logical_key = DisplayServer.keyboard_get_keycode_from_physical(decision_trigger_key)
	if logical_key == KEY_NONE:
		logical_key = decision_trigger_key
	return OS.get_keycode_string(logical_key)


func _physical_or_logical_key(event: InputEventKey) -> Key:
	return event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
