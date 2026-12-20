# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightRichRetainedCard
extends Node2D

var visible_pass: int = -1
var _layout: NotLightRichLayout
var _layout_revision: int = -1
var _world_size: Vector2 = Vector2.ZERO
var _density: float = 1.0
var _palette_key: int = 0

func update_card(layout: NotLightRichLayout, screen_rect: Rect2, world_size: Vector2, angle: float, zoom_value: float, moving: bool, pass_id: int) -> void:
	visible_pass = pass_id
	var density: float = _density
	if _layout == null or not moving:
		# Retain a stable font raster size through continuous camera motion.
		if zoom_value > density * 1.65 or zoom_value < density * 0.65 or _layout == null:
			density = clampf(pow(2.0, roundf(log(maxf(1.0, zoom_value)) / log(2.0))), 1.0, 8.0)
	var palette_key: int = NotLightTheme.palette_signature()
	var changed: bool = _layout != layout or _layout_revision != layout.revision or not _world_size.is_equal_approx(world_size) or not is_equal_approx(_density, density) or _palette_key != palette_key
	_layout = layout
	_layout_revision = layout.revision
	_world_size = world_size
	_density = density
	_palette_key = palette_key
	position = screen_rect.get_center() - (screen_rect.size * 0.5).rotated(angle)
	rotation = angle
	scale = Vector2.ONE * (zoom_value / density)
	show()
	if changed:
		queue_redraw()

func _draw() -> void:
	if _layout != null:
		_layout.draw_on(self, Rect2(Vector2.ZERO, _world_size * _density))
