# SPDX-License-Identifier: GPL-3.0-or-later
class_name BoardTransformGeometry
extends RefCounted

const ROTATION_EPSILON: float = 0.00001


static func normalize_rotation(rotation: float) -> float:
	var normalized: float = wrapf(rotation, -PI, PI)
	return 0.0 if absf(normalized) <= ROTATION_EPSILON else normalized


static func rotated_point(bounds: Rect2, rotation: float, point: Vector2) -> Vector2:
	if absf(rotation) <= ROTATION_EPSILON:
		return point
	var center: Vector2 = bounds.get_center()
	return center + (point - center).rotated(rotation)


static func unrotated_point(bounds: Rect2, rotation: float, point: Vector2) -> Vector2:
	if absf(rotation) <= ROTATION_EPSILON:
		return point
	var center: Vector2 = bounds.get_center()
	return center + (point - center).rotated(-rotation)


static func contains_point(bounds: Rect2, rotation: float, point: Vector2, tolerance: float = 0.0) -> bool:
	return bounds.grow(maxf(0.0, tolerance)).has_point(unrotated_point(bounds, rotation, point))


static func distance_squared_to_rect(bounds: Rect2, rotation: float, point: Vector2) -> float:
	var local_point: Vector2 = unrotated_point(bounds, rotation, point)
	var nearest: Vector2 = Vector2(
		clampf(local_point.x, bounds.position.x, bounds.end.x),
		clampf(local_point.y, bounds.position.y, bounds.end.y)
	)
	return nearest.distance_squared_to(local_point)


static func corners(bounds: Rect2, rotation: float) -> PackedVector2Array:
	var result: PackedVector2Array = PackedVector2Array([
		bounds.position,
		Vector2(bounds.end.x, bounds.position.y),
		bounds.end,
		Vector2(bounds.position.x, bounds.end.y),
	])
	if absf(rotation) <= ROTATION_EPSILON:
		return result
	var center: Vector2 = bounds.get_center()
	for index: int in range(result.size()):
		result[index] = center + (result[index] - center).rotated(rotation)
	return result


static func enclosing_aabb(bounds: Rect2, rotation: float) -> Rect2:
	if absf(rotation) <= ROTATION_EPSILON:
		return bounds
	var points: PackedVector2Array = corners(bounds, rotation)
	var minimum: Vector2 = points[0]
	var maximum: Vector2 = points[0]
	for point: Vector2 in points:
		minimum.x = minf(minimum.x, point.x)
		minimum.y = minf(minimum.y, point.y)
		maximum.x = maxf(maximum.x, point.x)
		maximum.y = maxf(maximum.y, point.y)
	return Rect2(minimum, maximum - minimum)


static func rotate_points(points: PackedVector2Array, center: Vector2, rotation: float) -> PackedVector2Array:
	if absf(rotation) <= ROTATION_EPSILON:
		return points
	var result: PackedVector2Array = points.duplicate()
	for index: int in range(result.size()):
		result[index] = center + (result[index] - center).rotated(rotation)
	return result
