# SPDX-License-Identifier: GPL-3.0-or-later
class_name ViewportEdgePan
extends RefCounted

var edge_margin: float = 72.0
var maximum_speed: float = 960.0
var response_power: float = 1.65


func configure(margin: float, max_speed: float, power: float = 1.65) -> void:
	edge_margin = maxf(8.0, margin)
	maximum_speed = maxf(1.0, max_speed)
	response_power = maxf(1.0, power)


func displacement(pointer: Vector2, rect: Rect2, delta: float) -> Vector2:
	if delta <= 0.0 or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return Vector2.ZERO
	return Vector2(
		_axis_displacement(pointer.x, rect.position.x, rect.end.x, delta),
		_axis_displacement(pointer.y, rect.position.y, rect.end.y, delta)
	)


func _axis_displacement(value: float, minimum: float, maximum: float, delta: float) -> float:
	var direction: float = 0.0
	var depth: float = 0.0
	if value < minimum + edge_margin:
		direction = -1.0
		depth = clampf((minimum + edge_margin - value) / edge_margin, 0.0, 1.0)
	elif value > maximum - edge_margin:
		direction = 1.0
		depth = clampf((value - (maximum - edge_margin)) / edge_margin, 0.0, 1.0)
	if direction == 0.0:
		return 0.0
	return direction * maximum_speed * pow(depth, response_power) * delta
