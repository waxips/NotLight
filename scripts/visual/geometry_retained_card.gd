# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightGeometryRetainedCard
extends Node2D

var visible_pass: int = -1
var _state: Dictionary = {}
var _points: Dictionary = {}
var _area: Rect2
var _world_size: Vector2 = Vector2.ZERO
var _density: float = 1.0
var _palette_key: int = -1
# Diagnostic counters used by the smoke test and future profiling.
var redraw_requests: int = 0

func update_card(state: Dictionary, points: Dictionary, area: Rect2, screen_rect: Rect2, world_size: Vector2, angle: float, zoom_value: float, moving: bool, pass_id: int) -> void:
	visible_pass = pass_id
	var density: float = _density
	if _state.is_empty() or not moving:
		if _state.is_empty() or zoom_value > density * 1.8 or zoom_value < density * 0.6:
			density = clampf(pow(2.0,roundf(log(maxf(0.5,zoom_value))/log(2.0))),0.5,4.0)
	var palette_key: int = NotLightTheme.palette_signature()
	var changed: bool = not is_same(_state,state) or not _world_size.is_equal_approx(world_size) or not is_equal_approx(_density,density) or _palette_key != palette_key
	if changed:
		_state = state
		_points = points
		_area = area
		_world_size = world_size
		_density = density
		_palette_key = palette_key
		redraw_requests += 1
		queue_redraw()
	position = screen_rect.get_center() - (screen_rect.size * 0.5).rotated(angle)
	rotation = angle
	scale = Vector2.ONE * (zoom_value / density)
	show()

func _draw() -> void:
	if not _state.is_empty():
		NotLightGeometryRenderer.draw(self,Rect2(Vector2.ZERO,_world_size*_density),_state,_points,_area)
