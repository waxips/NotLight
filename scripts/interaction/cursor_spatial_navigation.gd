# SPDX-License-Identifier: GPL-3.0-or-later
class_name CursorSpatialNavigation
extends RefCounted

# Shared motor primitive for cursor-driven spatial movement. It deliberately owns
# only input-to-velocity semantics; surfaces remain responsible for applying the
# returned delta to a ScrollContainer or graph camera.
const DEFAULT_DEADZONE_RATIO: float = 0.18
const DEFAULT_EXPONENT: float = 1.55
const DEFAULT_MIN_SPEED: float = 110.0
const DEFAULT_MAX_SPEED: float = 1520.0

var enabled: bool = true
var input_suspended: bool = false
var axis_mask: Vector2 = Vector2.ONE
var deadzone_ratio: float = DEFAULT_DEADZONE_RATIO
var exponent: float = DEFAULT_EXPONENT
var min_speed: float = DEFAULT_MIN_SPEED
var max_speed: float = DEFAULT_MAX_SPEED
var speed_scale: float = 1.0
var _velocity: Vector2 = Vector2.ZERO


func configure(
	axes: Vector2 = Vector2.ONE,
	minimum_speed: float = DEFAULT_MIN_SPEED,
	maximum_speed: float = DEFAULT_MAX_SPEED,
	deadzone: float = DEFAULT_DEADZONE_RATIO,
	response_exponent: float = DEFAULT_EXPONENT
) -> void:
	axis_mask = Vector2(1.0 if absf(axes.x) > 0.001 else 0.0, 1.0 if absf(axes.y) > 0.001 else 0.0)
	min_speed = maxf(0.0, minimum_speed)
	max_speed = maxf(min_speed, maximum_speed)
	deadzone_ratio = clampf(deadzone, 0.0, 0.48)
	exponent = maxf(0.2, response_exponent)


func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled:
		_velocity = Vector2.ZERO


func set_input_suspended(suspended: bool) -> void:
	input_suspended = suspended
	if input_suspended:
		_velocity = Vector2.ZERO


func is_input_active() -> bool:
	return enabled and not input_suspended


func toggle_enabled() -> bool:
	set_enabled(not enabled)
	return enabled


func set_speed_scale(value: float) -> void:
	speed_scale = maxf(0.05, value)


func velocity() -> Vector2:
	return _velocity


func sample(pointer_position: Vector2, interaction_rect: Rect2) -> Vector2:
	if not is_input_active() or interaction_rect.size.x <= 1.0 or interaction_rect.size.y <= 1.0:
		_velocity = Vector2.ZERO
		return _velocity
	var center: Vector2 = interaction_rect.get_center()
	var half_extent: Vector2 = interaction_rect.size * 0.5
	var normalized: Vector2 = Vector2(
		(pointer_position.x - center.x) / maxf(half_extent.x, 1.0),
		(pointer_position.y - center.y) / maxf(half_extent.y, 1.0)
	)
	normalized.x *= axis_mask.x
	normalized.y *= axis_mask.y
	_velocity = Vector2(
		_axis_velocity(normalized.x),
		_axis_velocity(normalized.y)
	)
	return _velocity


func displacement(pointer_position: Vector2, interaction_rect: Rect2, delta: float) -> Vector2:
	var safe_delta: float = minf(maxf(delta, 0.0), 0.05)
	return sample(pointer_position, interaction_rect) * safe_delta


func _axis_velocity(normalized_offset: float) -> float:
	var magnitude: float = absf(normalized_offset)
	if magnitude <= deadzone_ratio:
		return 0.0
	var usable: float = maxf(0.001, 1.0 - deadzone_ratio)
	var strength: float = clampf((magnitude - deadzone_ratio) / usable, 0.0, 1.0)
	var curved: float = pow(strength, exponent)
	var speed: float = lerpf(min_speed, max_speed, curved) * speed_scale
	return signf(normalized_offset) * speed
