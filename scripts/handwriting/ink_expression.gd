# SPDX-License-Identifier: GPL-3.0-or-later
class_name InkExpression
extends RefCounted

const TARGET_EXTENT: float = 1024.0
const MARGIN: float = 32.0

var _strokes: Array[PackedVector2Array] = []


func clear() -> void:
	_strokes.clear()


func add_stroke(points: PackedVector2Array) -> void:
	if points.is_empty():
		return
	_strokes.append(points.duplicate())


func undo_last_stroke() -> bool:
	if _strokes.is_empty():
		return false
	_strokes.pop_back()
	return true


func is_empty() -> bool:
	return _strokes.is_empty()


func stroke_count() -> int:
	return _strokes.size()


func strokes() -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	for stroke: PackedVector2Array in _strokes:
		result.append(stroke.duplicate())
	return result


func duplicate_expression() -> InkExpression:
	var result: InkExpression = InkExpression.new()
	for stroke: PackedVector2Array in _strokes:
		result.add_stroke(stroke)
	return result


func bounds() -> Rect2:
	if _strokes.is_empty():
		return Rect2()
	var initialized: bool = false
	var min_point: Vector2 = Vector2.ZERO
	var max_point: Vector2 = Vector2.ZERO
	for stroke: PackedVector2Array in _strokes:
		for point: Vector2 in stroke:
			if not initialized:
				min_point = point
				max_point = point
				initialized = true
			else:
				min_point.x = minf(min_point.x, point.x)
				min_point.y = minf(min_point.y, point.y)
				max_point.x = maxf(max_point.x, point.x)
				max_point.y = maxf(max_point.y, point.y)
	return Rect2(min_point, max_point - min_point) if initialized else Rect2()


func to_scgink() -> String:
	if _strokes.is_empty():
		return ""
	var expression_bounds: Rect2 = bounds()
	var extent: float = maxf(expression_bounds.size.x, expression_bounds.size.y)
	var scale_value: float = 1.0 if extent <= 0.001 else TARGET_EXTENT / extent
	var lines: PackedStringArray = PackedStringArray(["SCG_INK", str(_strokes.size())])
	for stroke: PackedVector2Array in _strokes:
		var safe_stroke: PackedVector2Array = stroke
		if stroke.size() == 1:
			safe_stroke = PackedVector2Array([stroke[0], stroke[0] + Vector2(0.5, 0.5)])
		lines.append(str(safe_stroke.size()))
		for point: Vector2 in safe_stroke:
			var normalized: Vector2 = (point - expression_bounds.position) * scale_value + Vector2(MARGIN, MARGIN)
			lines.append("%d %d" % [roundi(normalized.x), roundi(normalized.y)])
	return "\n".join(lines) + "\n"
