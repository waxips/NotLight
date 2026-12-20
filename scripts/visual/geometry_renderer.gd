# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightGeometryRenderer
extends RefCounted

static var _grid_texture: Texture2D

static func content_rect(rect: Rect2) -> Rect2:
	var inset: float = maxf(8.0, minf(rect.size.x, rect.size.y) * 0.04)
	return Rect2(rect.position + Vector2.ONE * inset, (rect.size - Vector2.ONE * inset * 2.0).max(Vector2.ONE))

static func bounds(state: Dictionary, points: Dictionary) -> Rect2:
	var area: Rect2 = Rect2(-1,-1,2,2)
	if not points.is_empty():
		area = Rect2(points.values()[0],Vector2.ZERO)
		for p: Vector2 in points.values(): area = area.expand(p)
	for item: Dictionary in state.get("elements",[]):
		var refs: Array = item["refs"]
		if item["kind"] in ["circle","arc","sector"] and points.has(refs[0]) and points.has(refs[1]):
			var center: Vector2 = points[refs[0]]
			var radius: float = center.distance_to(points[refs[1]])
			area = area.expand(center-Vector2.ONE*radius).expand(center+Vector2.ONE*radius)
	var extent: Vector2 = area.size.max(Vector2(0.5,0.5))
	return Rect2(area.get_center()-extent*0.5,extent)

static func mapping(rect: Rect2, area: Rect2) -> Dictionary:
	var inset: float = minf(rect.size.x,rect.size.y)*0.13
	var inner: Vector2 = (rect.size-Vector2.ONE*inset*2).max(Vector2.ONE)
	var factor: float = minf(inner.x/area.size.x,inner.y/area.size.y)
	return {"center":rect.get_center(),"world":area.get_center(),"scale":factor}

static func project(p: Vector2, map: Dictionary) -> Vector2:
	return map["center"]+(p-map["world"])*Vector2(1,-1)*float(map["scale"])

static func unproject(p: Vector2, map: Dictionary) -> Vector2:
	return map["world"]+(p-map["center"])*Vector2(1,-1)/float(map["scale"])

static func line(canvas: CanvasItem, a: Vector2, b: Vector2, color: Color, width: float, dashed: bool) -> void:
	if a.distance_squared_to(b)<0.001: return
	if dashed: canvas.draw_dashed_line(a,b,color,width,maxf(3.0,width*3.0),true)
	else: canvas.draw_line(a,b,color,width,true)

static func path(canvas: CanvasItem, vertices: PackedVector2Array, color: Color, width: float, dashed: bool) -> void:
	if vertices.size() < 2: return
	if dashed:
		for i: int in range(vertices.size()-1): line(canvas,vertices[i],vertices[i+1],color,width,true)
	else:
		canvas.draw_polyline(vertices,color,width,true)

# Shared, palette-neutral texture for the decorative grid. Mathematical primitives
# remain vectors; a grid on any geometry card costs one textured quad.
static func draw_grid(canvas: CanvasItem, rect: Rect2, color: Color) -> void:
	if _grid_texture==null:
		var image: Image=Image.create_empty(400,300,false,Image.FORMAT_RGBA8)
		image.fill(Color.TRANSPARENT)
		for x: int in range(1,20):
			for y: int in range(1,15):
				for dx: int in range(-1,2):
					for dy: int in range(-1,2):
						image.set_pixel(x*20+dx,y*20+dy,Color(1,1,1,1.0 if dx==0 and dy==0 else 0.45))
		_grid_texture=ImageTexture.create_from_image(image)
	canvas.draw_texture_rect(_grid_texture,rect,false,color)

# Right-only annotations are conditional assertions, not generic angle arcs.
# Measured angles remain live when the vertex moves. Screen-space geometry is
# shared by drawing and picking; degenerate rays never create phantom marks.
static func angle_geometry(ps: PackedVector2Array, item: Dictionary, ui: float) -> Dictionary:
	var center: Vector2=ps[1]
	var u: Vector2=ps[0]-center
	var v: Vector2=ps[2]-center
	var shortest: float=minf(u.length(),v.length())
	if shortest<maxf(0.75,2.0*ui): return {}
	var start: float=u.angle()
	var sweep: float=atan2(u.normalized().cross(v.normalized()),u.normalized().dot(v.normalized()))
	if absf(sweep)<0.008: return {}
	# Canonical semicircle for exactly opposite rays.
	if absf(absf(sweep)-PI)<0.000001: sweep=PI
	var only_right: bool=NotLightGeometryModel.angle_right_only(item)
	var right: bool=(only_right or bool(item.get("right",false))) and absf(absf(sweep)-PI/2.0)<0.01
	var measured: bool=bool(item.get("measure",false))
	var label: String=str(item.get("label",""))
	if only_right and not right: return {}
	if measured: label="%.1f°" % rad_to_deg(absf(sweep))
	var marks: int=clampi(int(item.get("marks",0)),0,3)
	var radius: float=minf(26.0*ui,shortest*0.4)
	if radius<maxf(2.0,4.0*ui): return {}
	var paths: Array[PackedVector2Array]=[]
	if right:
		var a: Vector2=u.normalized()*radius*0.65
		var b: Vector2=v.normalized()*radius*0.65
		paths.append(PackedVector2Array([center+a,center+a+b,center+b]))
	else:
		for j: int in range(maxi(1,marks)):
			var arc_radius: float=radius+float(j)*minf(4.0*ui,radius*0.15)
			if arc_radius>shortest*0.52: break
			var arc: PackedVector2Array=[]
			var steps: int=clampi(ceili(absf(sweep)*sqrt(maxf(arc_radius,1.0))),8,96)
			for k: int in range(steps+1): arc.append(center+Vector2.from_angle(start+sweep*float(k)/steps)*arc_radius)
			paths.append(arc)
	var direction: Vector2=Vector2.from_angle(start+sweep*0.5)
	return {"paths":paths,"label":label,"anchor":center+direction*radius,"direction":direction,"right":right}

static func draw(canvas: CanvasItem, rect: Rect2, state: Dictionary, points: Dictionary, area: Rect2, selected: Array[String] = [], selected_element: int = -1) -> void:
	if rect.size.x < 2 or rect.size.y < 2: return
	var bg: Color = NotLightTheme.semantic_color("surface_alt")
	var border: Color = NotLightTheme.semantic_color("border_strong")
	var fg: Color = NotLightTheme.semantic_color("text")
	NotLightVisualRenderer.rounded_card(canvas, rect, bg, Color(border, 0.95), minf(rect.size.x, rect.size.y) * 0.028)
	if rect.size.x < 50 or rect.size.y < 40: return
	var content: Rect2 = content_rect(rect)
	var map: Dictionary = mapping(content,area)
	var ui: float = clampf(minf(rect.size.x,rect.size.y)/300.0,0.25,4.0)
	var fs: int = clampi(roundi(15*ui),6,60)
	if bool(state.get("grid",true)):
		draw_grid(canvas,content,Color(fg,0.18))
	var labels: Array[Dictionary] = []
	var diagram: Rect2=bounds(state,points)
	var layout: NotLightDiagramLabelLayout = NotLightDiagramLabelLayout.new(rect.grow(-3*ui),fs,minf(diagram.size.x,diagram.size.y)*float(map["scale"]))
	for point: Vector2 in points.values():
		var pp: Vector2 = project(point,map)
		layout.reserve(Rect2(pp-Vector2.ONE*5*ui,Vector2.ONE*10*ui))
	var elements: Array=state.get("elements",[])
	for index: int in range(elements.size()):
		var item: Dictionary=elements[index]
		var ps: PackedVector2Array = []
		for ref: String in item["refs"]:
			if points.has(ref): ps.append(project(points[ref],map))
		if ps.size() != item["refs"].size(): continue
		var color: Color = Color.from_string(str(item.get("color","237f52ff")),Color("237f52"))
		var fill: Color = Color.from_string(str(item.get("fill","00000000")),Color.TRANSPARENT)
		var width: float = float(item.get("width",2.0))*ui
		if index==selected_element:
			width=maxf(width+1.5,3.0)
			color=color.lerp(NotLightTheme.semantic_color("accent"),0.35)
		var dashed: bool = bool(item.get("dashed",false))
		var kind: String = item["kind"]
		var label: String = str(item.get("label",""))
		match kind:
			"polygon":
				if fill.a > 0 and not Geometry2D.triangulate_polygon(ps).is_empty(): canvas.draw_colored_polygon(ps,fill)
				ps.append(ps[0])
				path(canvas,ps,color,width,dashed)
				layout.reserve_path(ps,width)
			"segment", "line", "ray":
				var a: Vector2 = ps[0]
				var b: Vector2 = ps[1]
				var d: Vector2 = (b-a).normalized()
				if d == Vector2.ZERO: continue
				if kind != "segment":
					# Clip infinite lines to the padded drawing rectangle.
					var clip: Rect2 = content.grow(-4*ui)
					var lo: float = 0.0 if kind == "ray" else -INF
					var hi: float = INF
					for axis: int in range(2):
						if absf(d[axis])<1e-8: continue
						var t0: float = (clip.position[axis]-a[axis])/d[axis]
						var t1: float = (clip.end[axis]-a[axis])/d[axis]
						lo=maxf(lo,minf(t0,t1)); hi=minf(hi,maxf(t0,t1))
					if hi < lo: continue
					b=a+d*hi; a+=d*lo
				line(canvas,a,b,color,width,dashed)
				layout.reserve_segment(a,b,width)
				var mid: Vector2 = (ps[0]+ps[1])*0.5
				for i: int in range(int(item.get("marks",0))):
					var pos: Vector2 = mid+d*(i-(int(item.get("marks",0))-1)*0.5)*5*ui
					line(canvas,pos-d.orthogonal()*5*ui,pos+d.orthogonal()*5*ui,color,width,false)
					layout.reserve_segment(pos-d.orthogonal()*5*ui,pos+d.orthogonal()*5*ui,width)
				for i: int in range(int(item.get("parallel",0))):
					var pos: Vector2 = mid+d*(i-(int(item.get("parallel",0))-1)*0.5)*7*ui
					var chevron: PackedVector2Array=PackedVector2Array([pos-d*4*ui+d.orthogonal()*4*ui,pos,pos-d*4*ui-d.orthogonal()*4*ui])
					canvas.draw_polyline(chevron,color,width,true)
					layout.reserve_path(chevron,width)
				if bool(item.get("measure",false)): label = ("%.3f" % (ps[0].distance_to(ps[1])/float(map["scale"]))).rstrip("0").rstrip(".")
				if not label.is_empty():
					var normal: Vector2=d.orthogonal()
					if normal.y>0.05 or (absf(normal.y)<=0.05 and normal.x<0): normal=-normal
					labels.append({"anchor":mid,"direction":normal,"text":label,"color":color,"feature":PackedVector2Array([a,b])})
			"angle":
				var angle: Dictionary=angle_geometry(ps,item,ui)
				if angle.is_empty(): continue
				for vertices: PackedVector2Array in angle["paths"]:
					path(canvas,vertices,color,width,dashed)
					layout.reserve_path(vertices,width)
				if not str(angle["label"]).is_empty():
					labels.append({"anchor":angle["anchor"],"direction":angle["direction"],"text":angle["label"],"color":color})
			"circle", "arc", "sector":
				var center: Vector2=ps[0]
				var u: Vector2=ps[1]-center
				if u.length()<0.001: continue
				var start: float=u.angle()
				var sweep: float=TAU
				if kind!="circle":
					var v: Vector2=ps[2]-center
					if v.length()<0.001: continue
					sweep=wrapf(v.angle()-start,-PI,PI)
				var radius: float=u.length()
				var arc: PackedVector2Array=[]
				var steps: int=clampi(ceili(absf(sweep)*sqrt(maxf(radius,1.0))),8,96)
				for i: int in range(steps+1): arc.append(center+Vector2.from_angle(start+sweep*i/float(steps))*radius)
				if fill.a>0 and kind in ["circle","sector"]:
					var poly: PackedVector2Array=arc.duplicate()
					if kind=="circle": poly.resize(steps)
					else: poly.append(center)
					if not Geometry2D.triangulate_polygon(poly).is_empty(): canvas.draw_colored_polygon(poly,fill)
				path(canvas,arc,color,width,dashed)
				layout.reserve_path(arc,width)
				if kind=="sector":
					line(canvas,center,arc[0],color,width,dashed); line(canvas,center,arc[-1],color,width,dashed)
					layout.reserve_segment(center,arc[0],width); layout.reserve_segment(center,arc[-1],width)
				if not label.is_empty():
					var direction: Vector2=Vector2.from_angle(start+sweep*0.5)
					labels.append({"anchor":center+direction*radius,"direction":direction,"text":label,"color":color})
	for id: String in points:
		var pos: Vector2 = project(points[id],map)
		var color: Color = Color("527b9e") if selected.has(id) or state["points"][id] is Dictionary else Color("237f52")
		if selected.has(id): canvas.draw_arc(pos,maxf(7.0,7.5*ui),0,TAU,24,NotLightTheme.semantic_color("accent"),1.5,true)
		canvas.draw_circle(pos,3.8*ui,color,true,-1,true)
		labels.append({"anchor":pos,"direction":Vector2(1,-1),"text":id,"color":fg})
	for item: Dictionary in labels:
		layout.place(canvas,item["anchor"],item["direction"],item["text"],item["color"],item.get("feature",PackedVector2Array()))

# Screen-space picking for editor strokes (reverse paint order on ties).
static func hit_element(state: Dictionary, points: Dictionary, map: Dictionary, cursor: Vector2, extent: Vector2) -> int:
	var elements: Array=state.get("elements",[])
	var best: int=-1
	var distance: float=12.0
	var ui: float=clampf(minf(extent.x,extent.y)/300.0,0.25,4.0)
	for index: int in range(elements.size()-1,-1,-1):
		var item: Dictionary=elements[index]
		var ps: PackedVector2Array=[]
		for ref: String in item["refs"]:
			if points.has(ref): ps.append(project(points[ref],map))
		if ps.size()!=item["refs"].size(): continue
		var d: float=INF
		var kind: String=item["kind"]
		match kind:
			"polygon":
				for i: int in range(ps.size()): d=minf(d,cursor.distance_to(Geometry2D.get_closest_point_to_segment(cursor,ps[i],ps[(i+1)%ps.size()])))
			"segment": d=cursor.distance_to(Geometry2D.get_closest_point_to_segment(cursor,ps[0],ps[1]))
			"line", "ray":
				var axis: Vector2=(ps[1]-ps[0]).normalized()
				if axis==Vector2.ZERO: continue
				var t: float=(cursor-ps[0]).dot(axis)
				if kind=="ray": t=maxf(0,t)
				d=cursor.distance_to(ps[0]+axis*t)
			"angle":
				var angle: Dictionary=angle_geometry(ps,item,ui)
				if angle.is_empty(): continue
				for vertices: PackedVector2Array in angle["paths"]:
					for j: int in range(vertices.size()-1):
						d=minf(d,cursor.distance_to(Geometry2D.get_closest_point_to_segment(cursor,vertices[j],vertices[j+1])))
			"circle", "arc", "sector":
				var center: Vector2=ps[0]
				var u: Vector2=ps[1]-center
				if u.length_squared()<0.0001: continue
				var radius: float=u.length()
				if kind=="circle": d=absf(cursor.distance_to(center)-radius)
				else:
					var v: Vector2=ps[2]-center
					if v.length_squared()<0.0001: continue
					var sweep: float=wrapf(v.angle()-u.angle(),-PI,PI)
					var offset: float=wrapf((cursor-center).angle()-u.angle(),-PI,PI)
					if offset>=minf(0,sweep) and offset<=maxf(0,sweep): d=absf(cursor.distance_to(center)-radius)
					if kind=="sector":
						d=minf(d,cursor.distance_to(Geometry2D.get_closest_point_to_segment(cursor,center,center+u.normalized()*radius)))
						d=minf(d,cursor.distance_to(Geometry2D.get_closest_point_to_segment(cursor,center,center+v.normalized()*radius)))
		if d<distance: best=index; distance=d
	return best
