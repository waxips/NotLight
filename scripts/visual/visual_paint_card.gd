# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightVisualPaintCard
extends Node2D

# Graphs and simple shapes keep their existing drawing policy, but live in the
# same ordered child list as retained geometry and rich cards. This prevents a
# retained geometry card from jumping in front of every graph or shape.
var visible_pass: int = -1
var _paint: Callable
var _entity_id: int
var _extent: Vector2

func update_card(paint: Callable, entity_id: int, rect: Rect2, angle: float, pass_id: int) -> void:
	_paint=paint
	_entity_id=entity_id
	_extent=rect.size
	visible_pass=pass_id
	position=rect.get_center()-(rect.size*0.5).rotated(angle)
	rotation=angle
	show()
	queue_redraw()

func _draw() -> void:
	if _paint.is_valid(): _paint.call(_entity_id,Rect2(Vector2.ZERO,_extent),self)
