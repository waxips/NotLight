# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightVisualPreview
extends Control

var module_id: String = ""
var state: Dictionary = {}
var graph: NotLightFunctionGraph
var service: FormulaRenderService

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	resized.connect(queue_redraw)

func configure_service(value: FormulaRenderService) -> void:
	service = value
	if service != null:
		service.texture_ready.connect(_texture_ready)
		service.backend_status_changed.connect(_backend_changed)

func _texture_ready(_key: String) -> void:
	queue_redraw()

func _backend_changed() -> void:
	if graph != null: graph.reset_formula_texture()
	queue_redraw()

func _draw() -> void:
	var area: Rect2 = Rect2(Vector2(8,8), (size - Vector2(16,16)).max(Vector2.ONE))
	if module_id == NotLightVisualObjects.CHESS_ID:
		NotLightChessRenderer.draw(self,area,state)
	elif module_id == NotLightVisualObjects.GRAPH_ID:
		NotLightVisualRenderer.draw_graph(self, area, state, graph, service)
	else:
		var extent: Vector2 = NotLightVisualObjects.default_size(module_id,state)
		var factor: float = minf(area.size.x/extent.x,area.size.y/extent.y)*0.82
		var preview_rect: Rect2 = Rect2(area.get_center()-extent*factor*0.5,extent*factor)
		draw_rect(area,NotLightTheme.semantic_color("surface_alt"))
		NotLightVisualRenderer.draw_shape(self,preview_rect,state,NotLightVisualRenderer.shape_vertices(state,extent),factor)
