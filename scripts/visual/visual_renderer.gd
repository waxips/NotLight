# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightVisualRenderer
extends RefCounted

static var _card_styles: Dictionary = {}
static var _label_layouts: Dictionary = {}

# Cache immutable local geometry; no permanent Control per object, no rasterizing
# shapes, and no function evaluation during camera motion.
static func shape_vertices(state: Dictionary, aspect: Vector2 = Vector2.ONE) -> PackedVector2Array:
	var kind: String = str(state.get("kind", "rectangle"))
	match kind:
		"rectangle", "square": return PackedVector2Array([Vector2(0,0), Vector2(1,0), Vector2(1,1), Vector2(0,1)])
		"triangle": return PackedVector2Array([Vector2(0.5,0), Vector2(1,1), Vector2(0,1)])
		"diamond": return PackedVector2Array([Vector2(0.5,0), Vector2(1,0.5), Vector2(0.5,1), Vector2(0,0.5)])
		"line", "arrow":
			var direction: Vector2 = Vector2(-1 if bool(state.get("reverse_x", false)) else 1, 1 if bool(state.get("reverse_y", false)) else -1)
			var span: Vector2 = Vector2(float(state.get("line_span_x", 1.0)), float(state.get("line_span_y", 1.0))) * direction * 0.5
			return PackedVector2Array([Vector2(0.5, 0.5) - span, Vector2(0.5, 0.5) + span])
	var vertices: PackedVector2Array = PackedVector2Array()
	if kind == "rounded":
		if float(state.get("radius", 0.15)) <= 0.0001:
			return PackedVector2Array([Vector2(0,0), Vector2(1,0), Vector2(1,1), Vector2(0,1)])
		var radius: float = float(state.get("radius", 0.15)) * minf(aspect.x, aspect.y)
		var rx: float = radius / maxf(0.001, aspect.x)
		var ry: float = radius / maxf(0.001, aspect.y)
		var centers: Array[Vector2] = [Vector2(1-rx,ry), Vector2(1-rx,1-ry), Vector2(rx,1-ry), Vector2(rx,ry)]
		for corner: int in range(4):
			for i: int in range(9):
				var angle: float = -PI * 0.5 + (corner + float(i) / 8.0) * PI * 0.5
				var vertex: Vector2 = centers[corner] + Vector2(cos(angle)*rx, sin(angle)*ry)
				if vertices.is_empty() or not vertices[-1].is_equal_approx(vertex): vertices.append(vertex)
		if vertices.size() > 2 and vertices[0].is_equal_approx(vertices[-1]): vertices.remove_at(vertices.size()-1)
		return vertices
	var count: int = 96 if kind in ["ellipse", "circle"] else int(state.get("sides", 6))
	if kind == "star": count *= 2
	for i: int in range(count):
		var angle: float = -PI * 0.5 + TAU * float(i) / count
		var radius: float = 0.22 if kind == "star" and i % 2 == 1 else 0.5
		vertices.append(Vector2(0.5,0.5) + Vector2(cos(angle),sin(angle)) * radius)
	return vertices

static func draw_shape(canvas: CanvasItem, rect: Rect2, state: Dictionary, geometry: PackedVector2Array, zoom_value: float) -> void:
	if not rect.has_area(): return
	rect = shape_content_rect(rect, state)
	var opacity: float = float(state.get("opacity", 1.0))
	var stroke: Color = Color.from_string(str(state.get("stroke", "237f52ff")), NotLightTheme.semantic_color("accent"))
	var fill: Color = Color.from_string(str(state.get("fill", "dcebe0ff")), NotLightTheme.semantic_color("accent_soft"))
	stroke.a *= opacity
	fill.a *= opacity
	var width: float = clampf(float(state.get("width", 3.0)) * zoom_value, 0.65, minf(rect.size.x, rect.size.y) * 0.8)
	var kind: String = str(state.get("kind", "rectangle"))
	var inside: Rect2 = rect.grow(-minf(width * 0.5, minf(rect.size.x,rect.size.y)*0.25))
	var pts: PackedVector2Array = PackedVector2Array()
	for pt: Vector2 in geometry: pts.append(inside.position + pt * inside.size)
	if pts.size() < 2: return
	if kind in ["line", "arrow"]:
		canvas.draw_line(pts[0], pts[1], stroke, width, true)
		if kind == "arrow":
			var direction: Vector2 = (pts[1] - pts[0]).normalized()
			var length: float = minf(pts[0].distance_to(pts[1]) * 0.35, maxf(width * 3.5, 9.0 * zoom_value))
			var base: Vector2 = pts[1] - direction * length
			var side: Vector2 = direction.orthogonal() * length * 0.43
			canvas.draw_colored_polygon(PackedVector2Array([pts[1], base + side, base - side]), stroke)
		return
	if bool(state.get("filled", true)) and fill.a > 0.0: canvas.draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	if stroke.a > 0.0: canvas.draw_polyline(pts, stroke, width, true)
	_draw_shape_label(canvas, rect, state, fill, opacity, zoom_value)

static func _draw_shape_label(canvas: CanvasItem, rect: Rect2, state: Dictionary, fill: Color, opacity: float, zoom_value: float) -> void:
	var value: String = str(state.get("label", "")).strip_edges()
	if value.is_empty() or rect.size.x < 16 or rect.size.y < 12: return
	var box: Rect2 = shape_label_rect(rect, state)
	var font: Font = ThemeDB.fallback_font
	var font_size: int = clampi(roundi(22.0 * zoom_value), 5, 160)
	var text_width: float = maxf(1.0, floorf(box.size.x))
	var text_height: float = maxf(1.0, floorf(box.size.y))
	var key: String = "%d:%d:%d:%s" % [int(text_width), int(text_height), font_size, value]
	var paragraph: TextParagraph = _label_layouts.get(key) as TextParagraph
	if paragraph == null:
		paragraph = TextParagraph.new()
		for attempt: int in range(16):
			paragraph.clear()
			paragraph.alignment = HORIZONTAL_ALIGNMENT_CENTER
			paragraph.width = text_width
			paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
			paragraph.add_string(value, font, font_size)
			if paragraph.get_size().y <= text_height or font_size <= 5: break
			font_size = maxi(5, int(font_size * 0.8))
		if _label_layouts.size() >= 96: _label_layouts.erase(_label_layouts.keys()[0])
		_label_layouts[key] = paragraph
	if paragraph.get_size().y > box.size.y: return
	var base: Color = NotLightTheme.semantic_color("surface")
	if bool(state.get("filled", true)): base = base.blend(fill)
	var ink: Color = NotLightTheme.semantic_color("text")
	if NotLightTheme.contrast_ratio(base, ink) < 4.5:
		ink = Color.BLACK if NotLightTheme.contrast_ratio(base, Color.BLACK) >= NotLightTheme.contrast_ratio(base, Color.WHITE) else Color.WHITE
	ink.a *= opacity
	paragraph.draw(canvas.get_canvas_item(), Vector2(box.get_center().x - text_width * 0.5, box.get_center().y - paragraph.get_size().y * 0.5), ink)

static func shape_label_rect(rect: Rect2, state: Dictionary) -> Rect2:
	var kind: String = str(state.get("kind", "rectangle"))
	var fraction: Vector2 = Vector2(0.86, 0.86)
	if kind == "triangle": fraction = Vector2(0.28, 0.40)
	elif kind == "star": fraction = Vector2(0.29, 0.29)
	elif kind == "diamond": fraction = Vector2(0.46, 0.46)
	elif kind in ["ellipse", "circle", "polygon"]: fraction = Vector2(0.62, 0.62)
	var extent: Vector2 = rect.size * fraction
	return Rect2(rect.get_center() - extent * 0.5, extent)

static func graph_plot_rect(rect: Rect2, state: Dictionary = {}) -> Rect2:
	var scale_value: float = minf(rect.size.x / 560.0, rect.size.y / 400.0)
	var top: float = 70.0 if bool(state.get("show_formula", true)) else 22.0
	return Rect2(rect.position + Vector2(52, top) * scale_value, rect.size - Vector2(76, top + 40.0) * scale_value)

static func rounded_card(canvas: CanvasItem, rect: Rect2, fill: Color, border: Color, radius: float) -> void:
	var corner: int = clampi(roundi(radius), 1, 120)
	var key: String = "%s:%s:%d" % [fill.to_html(true), border.to_html(true), corner]
	var style: StyleBoxFlat = _card_styles.get(key) as StyleBoxFlat
	if style == null:
		style = StyleBoxFlat.new()
		style.bg_color = fill
		style.border_color = border
		style.set_border_width_all(1)
		style.set_corner_radius_all(corner)
		style.anti_aliasing = true
		if _card_styles.size() >= 64: _card_styles.erase(_card_styles.keys()[0])
		_card_styles[key] = style
	canvas.draw_style_box(style, rect)

static func draw_graph(canvas: CanvasItem, rect: Rect2, state: Dictionary, graph: NotLightFunctionGraph, service: FormulaRenderService = null) -> void:
	var surface: Color = NotLightTheme.semantic_color("surface")
	var border: Color = NotLightTheme.semantic_color("border_strong")
	var text: Color = NotLightTheme.semantic_color("text")
	var muted: Color = NotLightTheme.semantic_color("text_muted")
	rounded_card(canvas, rect, surface, border, minf(rect.size.x, rect.size.y) * 0.028)
	if graph == null or rect.size.x < 54 or rect.size.y < 42: return
	var scale_value: float = minf(rect.size.x / 560.0, rect.size.y / 400.0)
	var font_size: int = clampi(roundi(14.0 * scale_value), 8, 96)
	var font: Font = ThemeDB.fallback_font
	if not graph.error.is_empty():
		canvas.draw_string(font, rect.position + Vector2(8, 22), NotLightL10n.text(graph.error), HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 16, font_size, muted)
		return
	if bool(state.get("show_formula", true)):
		var header: Rect2 = Rect2(rect.position + Vector2(22, 14)*scale_value, Vector2(rect.size.x-44*scale_value, 44*scale_value))
		var texture: Texture2D = graph.formula_texture(service)
		if texture != null:
			var target_height: float = minf(header.size.y, NotLightRichMathTexture.ink_height(graph.latex, 24.0 * scale_value, true))
			var extent: Vector2 = NotLightRichMathTexture.fitted_size(texture, Vector2(header.size.x, target_height), 24.0 * scale_value)
			canvas.draw_texture_rect(texture, Rect2(header.get_center()-extent*0.5, extent), false, text)
		else:
			canvas.draw_string(font, header.position + Vector2(0, header.size.y*0.75), str(state.get("expression", "")), HORIZONTAL_ALIGNMENT_CENTER, header.size.x, clampi(roundi(22*scale_value),8,120), text)
	var area: Rect2 = graph_plot_rect(rect, state)
	if not area.has_area(): return
	canvas.draw_rect(area, NotLightTheme.semantic_color("surface_alt"))
	var domain: Rect2 = graph.limits
	var grid_color: Color = Color(border, 0.43)
	var axis_color: Color = Color(muted, 0.9)
	var labels: bool = rect.size.x >= 220 and rect.size.y >= 150
	for axis: int in range(2):
		var start: float = domain.position[axis]
		var span: float = domain.size[axis]
		var target_ticks: float = clampf(area.size[axis] / maxf(34.0, 54.0 * scale_value), 3.0, 14.0)
		var step: float = _nice_step(span / target_ticks)
		var tick: float = ceil(start / step) * step
		for index: int in range(20):
			var value: float = tick + index * step
			if value > start + span + step*0.001: break
			var unit: float = (value - start)/span
			if axis == 0:
				var px: float = area.position.x + area.size.x*unit
				if bool(state.get("grid", true)): canvas.draw_line(Vector2(px,area.position.y),Vector2(px,area.end.y),grid_color,1.0)
				if labels: canvas.draw_string(font,Vector2(px-22*scale_value,area.end.y+17*scale_value),_tick_text(value,step),HORIZONTAL_ALIGNMENT_CENTER,44*scale_value,font_size,muted)
			else:
				var py: float = area.end.y - area.size.y*unit
				if bool(state.get("grid", true)): canvas.draw_line(Vector2(area.position.x,py),Vector2(area.end.x,py),grid_color,1.0)
				if labels: canvas.draw_string(font,Vector2(rect.position.x+2*scale_value,py+4*scale_value),_tick_text(value,step),HORIZONTAL_ALIGNMENT_RIGHT,38*scale_value,font_size,muted)
	if domain.position.x <= 0.0 and domain.end.x >= 0.0:
		var px: float = area.position.x - domain.position.x/domain.size.x*area.size.x
		canvas.draw_line(Vector2(px,area.position.y),Vector2(px,area.end.y),axis_color, maxf(1,scale_value),true)
	if domain.position.y <= 0.0 and domain.end.y >= 0.0:
		var py: float = area.end.y + domain.position.y/domain.size.y*area.size.y
		canvas.draw_line(Vector2(area.position.x,py),Vector2(area.end.x,py),axis_color,maxf(1,scale_value),true)
	var curve_color: Color = Color.from_string(str(state.get("color", "237f52ff")),NotLightTheme.semantic_color("accent"))
	for curve: PackedVector2Array in graph.curves:
		var points: PackedVector2Array = PackedVector2Array()
		for pt: Vector2 in curve: points.append(Vector2(area.position.x + pt.x*area.size.x,area.end.y - pt.y*area.size.y))
		if points.size() > 1: canvas.draw_polyline(points,curve_color,clampf(1.5 * scale_value, 0.8, 2.4),true)
	
	if graph.curves.is_empty() and labels:
		canvas.draw_string(font,area.position+Vector2(0,area.size.y*0.5),NotLightL10n.text("visual.graph_empty"),HORIZONTAL_ALIGNMENT_CENTER,area.size.x,font_size,muted)

static func _nice_step(value: float) -> float:
	var magnitude: float = pow(10.0, floor(log(value)/log(10.0)))
	var ratio: float = value/magnitude
	return magnitude*(1.0 if ratio <= 1.0 else 2.0 if ratio <= 2.0 else 5.0 if ratio <= 5.0 else 10.0)

static func _tick_text(value: float, step: float) -> String:
	if absf(value) < step*0.00001: return "0"
	return String.num(value, clampi(ceili(-log(step)/log(10.0)),0,6))

static func hit_shape(state: Dictionary, extent: Vector2, point: Vector2, tolerance: float) -> bool:
	var width: float = float(state.get("width", 3.0))
	var inset: float = minf(width * 0.5, minf(extent.x, extent.y) * 0.25)
	var inner: Rect2 = shape_content_rect(Rect2(Vector2.ZERO, extent), state).grow(-inset)
	var vertices: PackedVector2Array = PackedVector2Array()
	for vertex: Vector2 in shape_vertices(state, extent): vertices.append(inner.position + vertex * inner.size)
	if vertices.size() < 2: return false
	var kind: String = str(state.get("kind", "rectangle"))
	var line: bool = kind in ["line", "arrow"]
	if not line and not str(state.get("label", "")).strip_edges().is_empty() and shape_label_rect(inner, state).has_point(point): return true
	if not line and bool(state.get("filled", true)) and Color.from_string(str(state.get("fill", "")), Color.WHITE).a > 0.0 and Geometry2D.is_point_in_polygon(point, vertices): return true
	if kind == "arrow" and Color.from_string(str(state.get("stroke", "")), Color.WHITE).a > 0.0:
		var direction: Vector2 = (vertices[1]-vertices[0]).normalized()
		var length: float = minf(vertices[0].distance_to(vertices[1])*0.35,maxf(width*3.5,9.0))
		var base: Vector2 = vertices[1]-direction*length
		var side: Vector2 = direction.orthogonal()*length*0.43
		if Geometry2D.is_point_in_polygon(point,PackedVector2Array([vertices[1],base+side,base-side])): return true
	if not line: vertices.append(vertices[0])
	if Color.from_string(str(state.get("stroke", "")), Color.WHITE).a <= 0.0: return false
	var radius: float = maxf(0.0,tolerance)+width*0.5
	for i: int in range(vertices.size()-1):
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(point, vertices[i],vertices[i+1])
		if closest.distance_squared_to(point) <= radius*radius: return true
	return false

static func shape_content_rect(rect: Rect2, state: Dictionary) -> Rect2:
	if str(state.get("kind", "")) not in ["circle", "square"]: return rect
	var extent: Vector2 = Vector2.ONE * minf(rect.size.x, rect.size.y)
	return Rect2(rect.get_center()-extent*0.5, extent)
