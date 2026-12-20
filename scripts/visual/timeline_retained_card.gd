# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightTimelineRetainedCard
extends NotLightVisualPaintCard

var _timeline_state: Dictionary = {}
var _world_size: Vector2 = Vector2.ZERO
var _density: float = 1.0
var _palette: int = -1
var redraw_requests: int = 0
var _offset: float = 0.0
var _plan: Dictionary = {}

func update_timeline(state: Dictionary, rect: Rect2, world_size: Vector2, angle: float, zoom_value: float, moving: bool, pass_id: int, offset: float=0.0) -> void:
	visible_pass=pass_id
	var density: float=_density
	if _timeline_state.is_empty() or (not moving and (zoom_value>density*1.8 or zoom_value<density*0.6)):
		density=clampf(pow(2.0,roundf(log(maxf(0.5,zoom_value))/log(2.0))),0.5,4.0)
	var palette: int=NotLightTheme.palette_signature()
	if not is_same(_timeline_state,state): _plan=NotLightTimelineModel.layout(state)
	if not is_same(_timeline_state,state) or not is_equal_approx(offset,_offset) or not _world_size.is_equal_approx(world_size) or not is_equal_approx(density,_density) or palette!=_palette:
		_offset=offset; _timeline_state=state; _world_size=world_size; _density=density; _palette=palette; redraw_requests+=1; queue_redraw()
	position=rect.get_center()-(rect.size*0.5).rotated(angle); rotation=angle; scale=Vector2.ONE*(zoom_value/_density); show()

func _draw() -> void:
	if not _timeline_state.is_empty(): NotLightTimelineRenderer.draw(self,Rect2(Vector2.ZERO,_world_size*_density),_timeline_state,_offset,_plan)
