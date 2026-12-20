# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightRichMathTexture
extends RefCounted

# The shared cache retains the padded mask required by ordinary formula frames.
# An atlas region exposes just the ink, without a second GPU allocation/readback.
static func compact(texture: Texture2D) -> Texture2D:
	if texture == null or not texture.has_meta(&"notlight_ink_rect"):
		return texture
	var ink: Rect2i = texture.get_meta(&"notlight_ink_rect")
	if not ink.has_area():
		return texture
	var region: Rect2i = ink.grow(2).intersection(Rect2i(Vector2i.ZERO, Vector2i(texture.get_size())))
	var atlas: AtlasTexture = AtlasTexture.new()
	atlas.atlas = texture
	atlas.region = Rect2(region)
	atlas.filter_clip = true
	var logical_ink: Vector2 = texture.get_meta(&"notlight_logical_ink", Vector2.ZERO)
	if logical_ink.x > 0.0 and logical_ink.y > 0.0:
		atlas.set_meta(&"notlight_logical_ink", logical_ink * Vector2(region.size) / Vector2(ink.size))
	return atlas

# Crop represents ink, not an em box. Estimate em-relative height based on
# vertical structures; simple subscripts must not fill a display-math box.
static func ink_height(latex: String, em: float, inline_math: bool) -> float:
	var height: float = em * (0.90 if inline_math else 1.18)
	if latex.contains("_") or latex.contains("^"):
		height *= 1.20
	if latex.contains("\\frac") or latex.contains("\\dfrac") or latex.contains("\\tfrac"):
		height = maxf(height, em * (1.65 if inline_math else 2.15))
	if latex.contains("\\int") or latex.contains("\\sum") or latex.contains("\\prod"):
		height = maxf(height, em * (1.45 if inline_math else 2.05))
	height += em * 1.3 * mini(8, latex.count("\\\\"))
	return height

# Logical ink is independent of raster tier. The reserved box stays stable
# while actual glyphs share the same em. Older/no-viewBox masks use fit only.
static func fitted_size(texture: Texture2D, box: Vector2, em: float) -> Vector2:
	var pixels: Vector2 = texture.get_size()
	var fit: float = minf(box.x / maxf(1.0, pixels.x), box.y / maxf(1.0, pixels.y))
	var measured: Vector2 = texture.get_meta(&"notlight_logical_ink", Vector2.ZERO)
	if measured.x > 0.0 and measured.y > 0.0 and measured.is_finite():
		# The shared Typst document uses 18 pt at font_scale=1. Rich cards
		# use that exact em with a small visual compensation for body text.
		var natural: Vector2 = measured * (em / 18.0) * 1.15
		fit = minf(fit, minf(natural.x / maxf(1.0, pixels.x), natural.y / maxf(1.0, pixels.y)))
	return pixels * fit
