# SPDX-License-Identifier: GPL-3.0-or-later
class_name VideoPaletteExtractor
extends RefCounted

const HUE_BUCKETS: int = 8
const SAMPLE_COLUMNS: int = 18
const SAMPLE_ROWS: int = 12
const MIN_VALUE: float = 0.08


static func from_texture(texture: Texture2D) -> Array[Color]:
	if texture == null:
		return default_palette()
	var image: Image = texture.get_image()
	if image == null or image.is_empty():
		return default_palette()
	return from_image(image)


static func from_image(image: Image) -> Array[Color]:
	if image == null or image.is_empty():
		return default_palette()
	var sums: Array[Color] = []
	var weights: PackedFloat32Array = PackedFloat32Array()
	for _bucket: int in range(HUE_BUCKETS):
		sums.append(Color(0.0, 0.0, 0.0, 0.0))
		weights.append(0.0)
	var global_sum: Color = Color(0.0, 0.0, 0.0, 0.0)
	var global_weight: float = 0.0
	var width: int = maxi(1, image.get_width())
	var height: int = maxi(1, image.get_height())
	for row: int in range(SAMPLE_ROWS):
		var y: int = clampi(int(round((float(row) + 0.5) * float(height) / float(SAMPLE_ROWS))), 0, height - 1)
		for column: int in range(SAMPLE_COLUMNS):
			var x: int = clampi(int(round((float(column) + 0.5) * float(width) / float(SAMPLE_COLUMNS))), 0, width - 1)
			var sample: Color = image.get_pixel(x, y)
			if sample.a < 0.25 or sample.v < MIN_VALUE:
				continue
			var weight: float = (0.25 + sample.s * 0.75) * clampf(sample.v, 0.12, 1.0)
			var bucket: int = clampi(int(floor(sample.h * float(HUE_BUCKETS))), 0, HUE_BUCKETS - 1)
			var weighted: Color = Color(sample.r * weight, sample.g * weight, sample.b * weight, weight)
			sums[bucket] += weighted
			weights[bucket] += weight
			global_sum += weighted
			global_weight += weight
	if global_weight <= 0.0001:
		return default_palette()
	var first_bucket: int = _strongest_bucket(weights, -1)
	var second_bucket: int = _strongest_bucket(weights, first_bucket)
	var first: Color = _bucket_color(sums, weights, first_bucket, global_sum, global_weight)
	var second: Color = _bucket_color(sums, weights, second_bucket, global_sum, global_weight)
	var center: Color = _polish(Color(global_sum.r / global_weight, global_sum.g / global_weight, global_sum.b / global_weight, 1.0), 0.78)
	var color_distance: float = Vector3(first.r - second.r, first.g - second.g, first.b - second.b).length()
	if color_distance < 0.10:
		second = _rotate_hue(second, 0.08)
	return [_polish(first, 0.88), _polish(second, 0.88), center]


static func default_palette() -> Array[Color]:
	return [Color(0.09, 0.19, 0.14, 1.0), Color(0.14, 0.10, 0.18, 1.0), Color(0.08, 0.11, 0.09, 1.0)]


static func _strongest_bucket(weights: PackedFloat32Array, excluded: int) -> int:
	var best_index: int = -1
	var best_weight: float = -1.0
	for index: int in range(weights.size()):
		if index == excluded:
			continue
		if weights[index] > best_weight:
			best_weight = weights[index]
			best_index = index
	return best_index


static func _bucket_color(
	sums: Array[Color],
	weights: PackedFloat32Array,
	bucket: int,
	global_sum: Color,
	global_weight: float
) -> Color:
	if bucket < 0 or bucket >= weights.size() or weights[bucket] <= 0.0001:
		return Color(global_sum.r / global_weight, global_sum.g / global_weight, global_sum.b / global_weight, 1.0)
	var weight: float = weights[bucket]
	var sum: Color = sums[bucket]
	return Color(sum.r / weight, sum.g / weight, sum.b / weight, 1.0)


static func _polish(source: Color, brightness: float) -> Color:
	var saturation: float = clampf(source.s * 1.18 + 0.08, 0.22, 0.86)
	var value: float = clampf(source.v * brightness, 0.16, 0.58)
	return Color.from_hsv(source.h, saturation, value, 1.0)


static func _rotate_hue(source: Color, delta: float) -> Color:
	return Color.from_hsv(fposmod(source.h + delta, 1.0), source.s, source.v, 1.0)
