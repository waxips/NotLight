# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightDiagramLabelLayout
extends RefCounted

# One short-lived screen-space layout per redraw, shared by planar/spatial cards.
# Buckets keep collision checks local even for dense imported drawings.
var _bounds: Rect2
var _cell: float
var _buckets: Dictionary = {}
var _strokes: Dictionary = {}
var _stroke_id: int = 0
const MAX_STROKE_PIECES: int = 12000
var _font: Font = ThemeDB.fallback_font
var _fs: int
var _pad: float
var _max_leader: float

func _init(bounds: Rect2, font_size: int, diagram_extent: float = 0.0) -> void:
	_bounds = bounds
	_fs = font_size
	_cell = maxf(24.0, font_size * 3.0)
	_pad = maxf(2.0, font_size * 0.18)
	var extent: float = diagram_extent if diagram_extent > 0.0 else minf(bounds.size.x,bounds.size.y)
	_max_leader = minf(float(_fs)*4.0,maxf(float(_fs)*1.5,extent*0.16))

func _cells(rect: Rect2) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var lo: Vector2i = Vector2i((rect.position / _cell).floor())
	var hi: Vector2i = Vector2i((rect.end / _cell).floor())
	for x: int in range(lo.x, hi.x + 1):
		for y: int in range(lo.y, hi.y + 1):
			result.append(Vector2i(x,y))
	return result

func reserve(rect: Rect2) -> void:
	var clipped: Rect2 = rect.intersection(_bounds)
	if not clipped.has_area(): return
	for cell: Vector2i in _cells(clipped):
		if not _buckets.has(cell): _buckets[cell] = []
		_buckets[cell].append(clipped)

func _free(rect: Rect2) -> bool:
	if not _bounds.encloses(rect): return false
	for cell: Vector2i in _cells(rect):
		for other: Rect2 in _buckets.get(cell, []):
			if rect.intersects(other): return false
	return true

# Index short stroke pieces rather than the bounding box of an entire diagonal.
# Only visible linework participates; filled faces are not obstacles.
func reserve_segment(a: Vector2, b: Vector2, width: float = 1.0, is_leader: bool = false) -> void:
	if a.distance_squared_to(b)<0.001 or _stroke_id>=MAX_STROKE_PIECES: return
	var radius: float=maxf(1.0,width*0.5+_pad*0.4)
	var steps: int=clampi(ceili(a.distance_to(b)/(_cell*0.75)),1,96)
	for i: int in range(steps):
		if _stroke_id>=MAX_STROKE_PIECES: break
		var p: Vector2=a.lerp(b,float(i)/steps)
		var q: Vector2=a.lerp(b,float(i+1)/steps)
		var box: Rect2=Rect2(p,Vector2.ZERO).expand(q).grow(radius).intersection(_bounds)
		if not box.has_area(): continue
		_stroke_id+=1
		var item: Dictionary={"id":_stroke_id,"a":p,"b":q,"radius":radius,"box":box,"leader":is_leader}
		for cell: Vector2i in _cells(box):
			if not _strokes.has(cell): _strokes[cell]=[]
			_strokes[cell].append(item)

func reserve_path(vertices: PackedVector2Array, width: float = 1.0) -> void:
	for i: int in range(vertices.size()-1): reserve_segment(vertices[i],vertices[i+1],width)

func _segment_hits_rect(a: Vector2,b: Vector2,box: Rect2) -> bool:
	# Slab clipping avoids four edge intersections and temporary arrays per test.
	var lo: float=0.0
	var hi: float=1.0
	var delta: Vector2=b-a
	for axis: int in range(2):
		if absf(delta[axis])<0.000001:
			if a[axis]<box.position[axis] or a[axis]>box.end[axis]: return false
			continue
		var t0: float=(box.position[axis]-a[axis])/delta[axis]
		var t1: float=(box.end[axis]-a[axis])/delta[axis]
		lo=maxf(lo,minf(t0,t1)); hi=minf(hi,maxf(t0,t1))
		if hi<lo: return false
	return true

func _stroke_free(box: Rect2) -> bool:
	var seen: Dictionary={}
	for cell: Vector2i in _cells(box):
		for item: Dictionary in _strokes.get(cell,[]):
			if seen.has(item["id"]): continue
			seen[item["id"]]=true
			var broad: Rect2=item["box"]
			if broad.intersects(box) and _segment_hits_rect(item["a"],item["b"],box.grow(item["radius"])): return false
	return true

func _leader_free(a: Vector2,b: Vector2) -> bool:
	var bounds: Rect2=Rect2(a,Vector2.ZERO).expand(b).grow(1.0).intersection(_bounds)
	# Existing labels/markers are obstacles, but the originating point is allowed.
	for cell: Vector2i in _cells(bounds):
		for other: Rect2 in _buckets.get(cell,[]):
			if other.has_point(a): continue
			if _segment_hits_rect(a,b,other): return false
		for item: Dictionary in _strokes.get(cell,[]):
			if item["leader"] and Geometry2D.segment_intersects_segment(a,b,item["a"],item["b"])!=null: return false
	return true

func _edge_of_box(box: Rect2,anchor: Vector2) -> Vector2:
	var center: Vector2=box.get_center()
	var d: Vector2=anchor-center
	var factor: float=minf(box.size.x*0.5/maxf(absf(d.x),0.0001),box.size.y*0.5/maxf(absf(d.y),0.0001))
	return center+d*minf(1.0,factor)

func _draw_leader(canvas: CanvasItem,anchor: Vector2,edge: Vector2,color: Color) -> void:
	var d: Vector2=(edge-anchor).normalized()
	if d==Vector2.ZERO: return
	var tip: Vector2=anchor+d*maxf(2.0,_fs*0.14)
	var ink: Color=Color(color,0.82)
	var width: float=maxf(0.9,_fs*0.065)
	canvas.draw_line(tip,edge,ink,width,true)
	var head: float=clampf(_fs*0.34,2.5,12.0)
	canvas.draw_polyline(PackedVector2Array([tip+d*head+d.orthogonal()*head*0.43,tip,tip+d*head-d.orthogonal()*head*0.43]),ink,width,true)
	# Subsequent labels avoid the connector as well.
	reserve_segment(tip,edge,width,true)

func place(canvas: CanvasItem, anchor: Vector2, preferred: Vector2, value: String, color: Color, feature: PackedVector2Array = PackedVector2Array()) -> bool:
	if value.is_empty() or not _bounds.grow(_fs*2.0).has_point(anchor): return false
	var width: float = _font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,_fs).x
	var extent: Vector2 = Vector2(width, _font.get_height(_fs)) + Vector2.ONE * _pad * 2.0
	if extent.x > _bounds.size.x or extent.y > _bounds.size.y: return false
	var direction: Vector2 = preferred.normalized()
	if direction == Vector2.ZERO: direction = Vector2(1,-1).normalized()
	# For dimension labels slide along the *same* edge before using a distant callout.
	var anchors: Array[Vector2]=[anchor]
	if feature.size()==2:
		for t: float in [0.28,0.72,0.14,0.86]: anchors.append(feature[0].lerp(feature[1],t))
	var best: Rect2=Rect2()
	var best_anchor: Vector2=anchor
	var best_leader: bool=false
	var best_score: float=INF
	# Deterministic bounded search: close normal positions, then wider callouts.
	for ring: int in range(7):
		for origin: Vector2 in anchors:
			for turn: int in [0,4,1,-1,2,-2,3,-3]:
				var d: Vector2=direction.rotated(float(turn)*PI/4.0)
				var distance: float=absf(d.x)*extent.x*0.5+absf(d.y)*extent.y*0.5+_pad+float(ring)*float(_fs)*0.85
				var center: Vector2=origin+d*distance
				var box: Rect2=Rect2(center-extent*0.5,extent)
				if not _free(box) or not _stroke_free(box): continue
				var leader: bool=ring>=2 or (feature.size()==2 and absf(direction.dot(d))<0.85)
				var edge: Vector2=_edge_of_box(box,origin)
				if edge.distance_to(origin)>_max_leader: continue
				if leader and not _leader_free(origin,edge): continue
				var score: float=float(ring)*12.0+origin.distance_to(anchor)/maxf(1.0,_fs)*1.5+float(absi(turn) if absi(turn)!=4 else 1)*2.0+(4.0 if leader else 0.0)
				if score<best_score:
					best_score=score; best=box; best_anchor=origin; best_leader=leader
		if best.has_area() and best_score<float(ring+1)*12.0: break
	# No distant margin fallback: an ambiguous label is less useful than an
	# omitted one. Try additional local directions, preserving collision rules.
	if not best.has_area():
		for origin: Vector2 in anchors:
			for turn: int in range(16):
				var d: Vector2=direction.rotated(float(turn)*TAU/16.0)
				var distance: float=absf(d.x)*extent.x*0.5+absf(d.y)*extent.y*0.5+_max_leader*0.75
				var box: Rect2=Rect2(origin+d*distance-extent*0.5,extent)
				var edge: Vector2=_edge_of_box(box,origin)
				if edge.distance_to(origin)>_max_leader or not _free(box) or not _stroke_free(box): continue
				if not _leader_free(origin,edge): continue
				var score: float=edge.distance_to(origin)+origin.distance_to(anchor)*0.25
				if score<best_score: best_score=score; best=box; best_anchor=origin; best_leader=true
	if not best.has_area(): return false
	if best_leader: _draw_leader(canvas,best_anchor,_edge_of_box(best,best_anchor),color)
	reserve(best)
	canvas.draw_string(_font,best.position+Vector2(_pad,_pad+_font.get_ascent(_fs)),value,HORIZONTAL_ALIGNMENT_LEFT,-1,_fs,color)
	return true
