# SPDX-License-Identifier: GPL-3.0-or-later
class_name MediaPlaybackCycleState
extends RefCounted

# Shared transport semantics for media surfaces. This deliberately owns no Godot
# player node and no persistence: it only answers the small, device-independent
# questions common to Board, Resource Preview and Notes embeds.
const END_EPSILON_SECONDS: float = 0.08

var _repeat_enabled: bool = false
var _finished: bool = false


func reset(repeat_enabled: bool = false) -> void:
	_repeat_enabled = repeat_enabled
	_finished = false


func set_repeat_enabled(enabled: bool) -> void:
	_repeat_enabled = enabled


func is_repeat_enabled() -> bool:
	return _repeat_enabled


func mark_finished() -> bool:
	_finished = true
	return _repeat_enabled


func clear_finished() -> void:
	_finished = false


func resume_position(requested_position: float, duration: float) -> float:
	var safe_duration: float = maxf(duration, 0.0)
	var safe_position: float = maxf(requested_position, 0.0)
	if safe_duration > 0.001:
		safe_position = clampf(safe_position, 0.0, safe_duration)
	if _finished or (safe_duration > 0.001 and safe_position >= safe_duration - END_EPSILON_SECONDS):
		_finished = false
		return 0.0
	_finished = false
	return safe_position
