# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightTranslucentInk
extends RefCounted

const MAX_POINTS: int = 1024
const LIVE_POINTS: int = 96
const MAX_EDGES: int = 4096
const MAX_TRIANGLE_VERTICES: int = 60000
const MAX_SWEEP_WORK: int = 160000
const EPSILON: float = 0.00001
const MAX_CACHED_VERTICES: int = 400000
const MAX_CACHE_ENTRIES: int = 256
static var _coverage_cache: Dictionary = {}
static var _cached_vertices: int = 0

static func draw(canvas: CanvasItem, points: PackedVector2Array, color: Color, width: float, edge_width: float = 0.75, edge_alpha: float = 0.45, cache_geometry: bool = false) -> bool:
	if points.is_empty():
		return true
	# Stable world-space keys for completed strokes, checked before simplifying.
	var key: int = hash([points, width, edge_width]) if cache_geometry else 0
	if cache_geometry:
		var cached: Dictionary = _coverage_cache.get(key, {})
		if not cached.is_empty() and cached["points"] == points and cached["width"] == width and cached["edge_width"] == edge_width:
			var cached_fringe: PackedVector2Array = cached["fringe"]
			var cached_fill: PackedVector2Array = cached["fill"]
			if cached_fill.is_empty():
				return false
			if not cached_fringe.is_empty():
				_submit(canvas, cached_fringe, Color(color, color.a * edge_alpha), cached["fringe_indices"])
			_submit(canvas, cached_fill, color, cached["fill_indices"])
			return true
	var path: PackedVector2Array = StrokeGeometry.simplify_polyline_fast(points, maxf(0.10, width * (0.012 if cache_geometry else 0.035)), MAX_POINTS if cache_geometry else LIVE_POINTS)
	if path.size() < 2:
		canvas.draw_circle(path[0], width * 0.5, color, true, -1.0, true)
		return true
	var contours: Array[PackedVector2Array] = Geometry2D.offset_polyline(path, width * 0.5, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND)
	var fill: PackedVector2Array = tessellate(contours, MAX_SWEEP_WORK if cache_geometry else 18000)
	if fill.is_empty():
		if cache_geometry:
			_store_coverage(key, points, path, width, edge_width, fill, PackedVector2Array())
		return false
	# The fringe is the symmetric difference of nested coverage contours. No
	# full disks, overlapping cap fans, or separate alpha at crossing segments.
	var fringe: PackedVector2Array = PackedVector2Array()
	if cache_geometry and edge_width > 0.0:
		var outer: Array[PackedVector2Array] = Geometry2D.offset_polyline(path, width * 0.5 + edge_width, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND)
		if not outer.is_empty():
			outer.append_array(contours)
			fringe = tessellate(outer)
			if not fringe.is_empty():
				_submit(canvas, fringe, Color(color, color.a * edge_alpha))
	_submit(canvas, fill, color)
	if cache_geometry:
		_store_coverage(key, points, path, width, edge_width, fill, fringe)
	return true

static func _store_coverage(key: int, points: PackedVector2Array, path: PackedVector2Array, width: float, edge_width: float, fill: PackedVector2Array, fringe: PackedVector2Array) -> void:
	var count: int = points.size() + path.size() + (fill.size() + fringe.size()) * 2
	if count > MAX_CACHED_VERTICES:
		return
	if _coverage_cache.has(key):
		_cached_vertices -= int(_coverage_cache[key]["count"])
		_coverage_cache.erase(key)
	while not _coverage_cache.is_empty() and (_coverage_cache.size() >= MAX_CACHE_ENTRIES or _cached_vertices + count > MAX_CACHED_VERTICES):
		var oldest: Variant = _coverage_cache.keys()[0]
		_cached_vertices -= int(_coverage_cache[oldest]["count"])
		_coverage_cache.erase(oldest)
	_coverage_cache[key] = {"points": points, "path": path, "fill_indices": _indices(fill.size()), "fringe_indices": _indices(fringe.size()), "width": width, "edge_width": edge_width, "fill": fill, "fringe": fringe, "count": count}
	_cached_vertices += count

static func _indices(count: int) -> PackedInt32Array:
	var indices: PackedInt32Array = PackedInt32Array()
	indices.resize(count)
	for i: int in range(count):
		indices[i] = i
	return indices

static func _submit(canvas: CanvasItem, vertices: PackedVector2Array, color: Color, indices: PackedInt32Array = PackedInt32Array()) -> void:
	if indices.is_empty():
		indices = _indices(vertices.size())
	var colors: PackedColorArray = PackedColorArray()
	colors.resize(vertices.size())
	colors.fill(color)
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), indices, vertices, colors)

static func _at_y(edge: Vector4, y: float) -> float:
	return lerpf(edge.x, edge.z, (y - edge.y) / (edge.w - edge.y))

static func tessellate(contours: Array[PackedVector2Array], work_limit: int = MAX_SWEEP_WORK) -> PackedVector2Array:
	var vertices: PackedVector2Array = PackedVector2Array()
	if contours.is_empty():
		return vertices
	# Fast path for a simple outline; the sweep below is needed for holes.
	if contours.size() == 1 and contours[0].size() <= MAX_EDGES:
		var triangles: PackedInt32Array = Geometry2D.triangulate_polygon(contours[0])
		if not triangles.is_empty():
			vertices.resize(triangles.size())
			for i: int in range(triangles.size()):
				vertices[i] = contours[0][triangles[i]]
			return vertices
	# The boolean offset yields non-crossing boundary loops. Between consecutive
	# vertex heights, edges retain their order. Pairing crossings fills only the
	# actual ink, including islands nested inside holes. Triangles never overlap.
	var edges: Array[Vector4] = []
	var levels: PackedFloat32Array = PackedFloat32Array()
	for contour: PackedVector2Array in contours:
		for i: int in range(contour.size()):
			var a: Vector2 = contour[i]
			var b: Vector2 = contour[(i + 1) % contour.size()]
			if absf(a.y - b.y) <= EPSILON:
				continue
			if a.y > b.y:
				var swap: Vector2 = a
				a = b
				b = swap
			edges.append(Vector4(a.x, a.y, b.x, b.y))
			levels.append(a.y)
			levels.append(b.y)
			if edges.size() > MAX_EDGES:
				return PackedVector2Array()
	if levels.size() < 2:
		return vertices
	levels.sort()
	edges.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.y < b.y)
	var active: Array[Vector4] = []
	var next_edge: int = 0
	var work: int = 0
	for i: int in range(levels.size() - 1):
		var y0: float = levels[i]
		var y1: float = levels[i + 1]
		if y1 - y0 <= EPSILON:
			continue
		var mid: float = (y0 + y1) * 0.5
		while next_edge < edges.size() and edges[next_edge].y < mid:
			if edges[next_edge].w > mid:
				active.append(edges[next_edge])
			next_edge += 1
		for j: int in range(active.size() - 1, -1, -1):
			if active[j].w <= mid:
				active.remove_at(j)
		work += active.size()
		if work > work_limit or active.size() % 2 != 0:
			return PackedVector2Array()
		active.sort_custom(func(a: Vector4, b: Vector4) -> bool: return _at_y(a, mid) < _at_y(b, mid))
		for j: int in range(0, active.size(), 2):
			var left: Vector4 = active[j]
			var right: Vector4 = active[j + 1]
			var a: Vector2 = Vector2(_at_y(left, y0), y0)
			var b: Vector2 = Vector2(_at_y(right, y0), y0)
			var c: Vector2 = Vector2(_at_y(right, y1), y1)
			var d: Vector2 = Vector2(_at_y(left, y1), y1)
			if maxf(b.x - a.x, c.x - d.x) <= EPSILON:
				continue
			vertices.append_array(PackedVector2Array([a, b, c, a, c, d]))
			if vertices.size() > MAX_TRIANGLE_VERTICES:
				return PackedVector2Array()
	return vertices
