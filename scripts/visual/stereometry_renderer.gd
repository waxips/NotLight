# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightStereometryRenderer
extends RefCounted

static func camera(p: Vector3,yaw: float,pitch: float) -> Vector3:
	var x: float=p.x*cos(yaw)-p.y*sin(yaw)
	var y: float=p.x*sin(yaw)+p.y*cos(yaw)
	return Vector3(x,y*sin(pitch)-p.z*cos(pitch),y*cos(pitch)+p.z*sin(pitch))

# Fit the actual projected extent, not the bounding sphere of a long scene.
# Camera distance is derived from the sphere, but the fit uses screen bounds.
static func plot_rect(rect: Rect2) -> Rect2:
	var u: float=minf(rect.size.x/560.0,rect.size.y/400.0)
	return Rect2(rect.position+Vector2(12,40)*u,rect.size-Vector2(24,78)*u)

static func project(state: Dictionary,rect: Rect2) -> Dictionary:
	var center: Vector3=Vector3.ZERO
	var positions: Dictionary={}
	for key: String in state["points"]:
		var p: Vector3=NotLightStereometryModel.point(state,key)
		positions[key]=p; center+=p
	if positions.is_empty(): return {}
	center/=float(positions.size())
	var radius: float=0.0001
	for p: Vector3 in positions.values(): radius=maxf(radius,p.distance_to(center))
	var yaw: float=deg_to_rad(state["yaw"])
	var pitch: float=deg_to_rad(state["pitch"])
	var result: Dictionary={}
	var bounds: Rect2=Rect2()
	var first: bool=true
	for key: String in positions:
		var p: Vector3=camera(positions[key]-center,yaw,pitch)
		var factor: float=1.0 if not state["perspective"] else 3.5*radius/(3.5*radius-p.z)
		var q: Vector2=Vector2(p.x,p.y)*factor
		result[key]=Vector3(q.x,q.y,p.z)
		if first: bounds=Rect2(q,Vector2.ZERO); first=false
		else: bounds=bounds.expand(q)
	var minimum: float=radius*0.08
	var scale_value: float=minf(rect.size.x*0.84/maxf(bounds.size.x,minimum),rect.size.y*0.82/maxf(bounds.size.y,minimum))*float(state.get("zoom",1.0))
	for key: String in result:
		var p: Vector3=result[key]
		var q: Vector2=rect.get_center()+(Vector2(p.x,p.y)-bounds.get_center())*scale_value
		result[key]=Vector3(q.x,q.y,p.z)
	return result

static func pick(state: Dictionary,rect: Rect2,at: Vector2) -> String:
	var projected: Dictionary=project(state,plot_rect(rect))
	var nearest: String=""
	var distance: float=13.0
	var depth: float=-INF
	for key: String in projected:
		if state.get("hidden_labels",[]).has(key): continue
		var p: Vector3=projected[key]
		var d: float=at.distance_to(Vector2(p.x,p.y))
		if d<distance-0.1 or (absf(d-distance)<=0.1 and p.z>depth):
			nearest=key; distance=d; depth=p.z
	return nearest

static func pick_body(state: Dictionary,rect: Rect2,at: Vector2,groups: Array[Dictionary]) -> int:
	var projected: Dictionary=project(state,plot_rect(rect))
	var best: int=-1
	var best_depth: float=-INF
	for i: int in range(groups.size()):
		for index: int in groups[i]["faces"]:
			var poly: PackedVector2Array=PackedVector2Array()
			var depth: float=0.0
			for ref: String in state["elements"][index]["refs"]:
				var p: Vector3=projected[ref]
				poly.append(Vector2(p.x,p.y)); depth+=p.z
			depth/=float(poly.size())
			if depth>best_depth and Geometry2D.is_point_in_polygon(at,poly): best=i; best_depth=depth
	return best

static func draw(canvas: CanvasItem,rect: Rect2,state: Dictionary, selected: Array = [], selected_faces: Array = []) -> void:
	var surface: Color=NotLightTheme.semantic_color("surface")
	var border: Color=NotLightTheme.semantic_color("border_strong")
	var fg: Color=NotLightTheme.semantic_color("text")
	var muted: Color=NotLightTheme.semantic_color("text_muted")
	NotLightVisualRenderer.rounded_card(canvas,rect,surface,border,minf(rect.size.x,rect.size.y)*0.028)
	if rect.size.x<60 or rect.size.y<44 or state.is_empty() or not state.has("points"): return
	var u: float=minf(rect.size.x/560.0,rect.size.y/400.0)
	var fs: int=clampi(roundi(14*u),7,80)
	var plot: Rect2=plot_rect(rect)
	var labels: Array[Dictionary]=[]
	var hidden: Dictionary={}
	for ref: String in state["hidden_labels"]: hidden[ref]=true
	var projected: Dictionary=project(state,plot)
	var extent: Rect2=Rect2()
	var first: bool=true
	for point: Vector3 in projected.values():
		var pixel: Vector2=Vector2(point.x,point.y)
		if first:
			extent=Rect2(pixel,Vector2.ZERO)
			first=false
		else: extent=extent.expand(pixel)
	var layout: NotLightDiagramLabelLayout=NotLightDiagramLabelLayout.new(rect.grow(-6*u),fs,maxf(1.0,minf(extent.size.x,extent.size.y)))
	for ref: String in projected:
		if hidden.has(ref) and not selected.has(ref): continue
		var p: Vector3=projected[ref]
		layout.reserve(Rect2(Vector2(p.x,p.y)-Vector2.ONE*4*u,Vector2.ONE*8*u))
	layout.reserve(Rect2(rect.position,Vector2(rect.size.x,30*u)))
	layout.reserve(Rect2(rect.position+Vector2(0,rect.size.y-32*u),Vector2(rect.size.x,32*u)))
	var faces: Array=[]
	var edges: Dictionary={}
	var overlays: Array=[]
	for index: int in range(state["elements"].size()):
		var item: Dictionary=state["elements"][index]
		var refs: Array=item["refs"]
		if item["kind"]!="face": overlays.append(item); continue
		var depth: float=0.0
		var poly: PackedVector2Array=PackedVector2Array()
		for ref: String in refs:
			var p: Vector3=projected[ref]
			depth+=p.z; poly.append(Vector2(p.x,p.y))
		faces.append({"poly":poly,"depth":depth/refs.size(),"fill":item["fill"],"selected":selected_faces.has(index)})
		var normal: Vector3=Vector3.ZERO
		var origin: Vector3=NotLightStereometryModel.point(state,refs[0])
		for i: int in range(1,refs.size()-1): normal+=(NotLightStereometryModel.point(state,refs[i])-origin).cross(NotLightStereometryModel.point(state,refs[i+1])-origin)
		normal=normal.normalized()
		var winding: float=0.0
		for i: int in range(poly.size()): winding+=poly[i].cross(poly[(i+1)%poly.size()])
		for i: int in range(refs.size()):
			var a: String=refs[i]; var b: String=refs[(i+1)%refs.size()]
			var pair: String=a+":"+b if a<b else b+":"+a
			if not edges.has(pair): edges[pair]={"refs":[a,b],"color":item["color"],"dashed":item["dashed"],"measure":false,"label":"","adjacent":0,"front":false,"back":false,"smooth":true,"normal":normal,"crease":false,"selected":false}
			var edge: Dictionary=edges[pair]
			edge["adjacent"]+=1
			edge["selected"]=bool(edge["selected"]) or selected_faces.has(index)
			edge["smooth"]=bool(edge["smooth"]) and bool(item.get("mesh",false))
			if normal.dot(edge["normal"])<0.7: edge["crease"]=true
			if winding>=-0.0001: edge["front"]=true
			else: edge["back"]=true
	faces.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return float(a["depth"])<float(b["depth"]))
	if state["faces"]:
		for face: Dictionary in faces:
			var poly: PackedVector2Array=face["poly"]
			# Edge-on/degenerate polygons are skipped; outlines remain available.
			if Geometry2D.triangulate_polygon(poly).size()>0:
				var fill: Color=Color.from_string(face["fill"],Color.TRANSPARENT)
				if face["selected"]: fill=fill.lerp(Color(NotLightTheme.semantic_color("accent"),0.18),0.25)
				canvas.draw_colored_polygon(poly,fill)
	for edge: Dictionary in edges.values():
		if edge["smooth"] and edge["adjacent"]==2 and not edge["crease"] and not (edge["front"] and edge["back"]): continue
		if edge["selected"]: edge["color"]=Color.from_string(edge["color"],fg).lerp(NotLightTheme.semantic_color("accent"),0.55).to_html(true)
		if state["hidden_edges"] and edge["adjacent"]==2 and not edge["front"]: edge["dashed"]=true
		_segment(canvas,projected,state,edge,u,fs,fg,labels,layout)
	for item: Dictionary in overlays:
		if item["kind"]=="segment": _segment(canvas,projected,state,item,u,fs,fg,labels,layout); continue
		var poly: PackedVector2Array=PackedVector2Array()
		var center: Vector2=Vector2.ZERO
		for ref: String in item["refs"]:
			var p: Vector3=projected[ref]; var q: Vector2=Vector2(p.x,p.y)
			poly.append(q); center+=q
		if Geometry2D.triangulate_polygon(poly).size()>0: canvas.draw_colored_polygon(poly,Color.from_string(item["fill"],Color.TRANSPARENT))
		poly.append(poly[0]); canvas.draw_polyline(poly,Color.from_string(item["color"],fg),maxf(1,2*u),true)
		layout.reserve_path(poly,maxf(1,2*u))
		var caption: String=item["label"]
		if item["measure"]: caption=(caption+"  "+str(snappedf(NotLightStereometryModel.area(state,item["refs"]),0.001))+" u²").strip_edges()
		if not caption.is_empty(): labels.append({"anchor":center/float(item["refs"].size()),"direction":Vector2(1,-1),"text":caption,"color":fg})
	if state["labels"] and rect.size.x>150 or not selected.is_empty():
		var display_names: Dictionary=NotLightStereometryModel.display_labels(state)
		for key: String in projected:
			if (hidden.has(key) or not state["labels"]) and not selected.has(key): continue
			var p: Vector3=projected[key]; var q: Vector2=Vector2(p.x,p.y)
			var color: Color=NotLightTheme.semantic_color("accent") if selected.has(key) else fg
			canvas.draw_circle(q,maxf(1.5,2.4*u),color)
			if selected.has(key): canvas.draw_arc(q,7*u,0,TAU,24,color,maxf(1.0,u),true)
			var offset: Vector2=(q-plot.get_center()).normalized()
			labels.append({"anchor":q,"direction":offset,"text":str(display_names.get(key,key)),"color":color})
	for item: Dictionary in labels:
		layout.place(canvas,item["anchor"],item["direction"],item["text"],item["color"],item.get("feature",PackedVector2Array()))

	NotLightChartRenderer.label(canvas,rect.position+Vector2(12,25)*u,state["title"],clampi(roundi(18*u),8,80),fg,rect.size.x-24*u,HORIZONTAL_ALIGNMENT_LEFT)
	NotLightChartRenderer.label(canvas,rect.position+Vector2(12,rect.size.y/u-12)*u,NotLightL10n.text("stereo.perspective" if state["perspective"] else "stereo.orthographic"),fs,muted,rect.size.x-24*u,HORIZONTAL_ALIGNMENT_RIGHT)
	if state["axes"]:
		var at: Vector2=rect.position+Vector2(32*u,rect.size.y-32*u)
		var yaw: float=deg_to_rad(state["yaw"]); var pitch: float=deg_to_rad(state["pitch"])
		for i: int in range(3):
			var direction: Vector3=camera([Vector3.RIGHT,Vector3.UP,Vector3(0,0,1)][i],yaw,pitch)
			var q: Vector2=at+Vector2(direction.x,direction.y)*20*u
			var color: Color=[Color("df6666"),Color("42a67d"),Color("6595e2")][i]
			canvas.draw_line(at,q,color,maxf(1,u),true); _label(canvas,q+Vector2(3,-2)*u,["X","Y","Z"][i],fs,color)

static func _label(canvas: CanvasItem,at: Vector2,value: String,fs: int,color: Color) -> void:
	canvas.draw_string(ThemeDB.fallback_font,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,color)

static func _segment(canvas: CanvasItem,projected: Dictionary,state: Dictionary,item: Dictionary,u: float,_fs: int,fg: Color,labels: Array[Dictionary],layout: NotLightDiagramLabelLayout) -> void:
	var a: Vector3=projected[item["refs"][0]]; var b: Vector3=projected[item["refs"][1]]
	var p: Vector2=Vector2(a.x,a.y); var q: Vector2=Vector2(b.x,b.y)
	var c: Color=Color.from_string(item["color"],fg)
	layout.reserve_segment(p,q,maxf(0.7,1.4*u))
	if item["dashed"]:
		canvas.draw_dashed_line(p,q,c,maxf(0.7,1.3*u),maxf(3,5*u),true,true)
	else: canvas.draw_line(p,q,c,maxf(0.7,1.4*u),true)
	if bool(item.get("arrow",false)) and p.distance_to(q)>5*u:
		var direction: Vector2=(q-p).normalized()
		var side: Vector2=direction.orthogonal()
		var head: PackedVector2Array=PackedVector2Array([q,q-direction*10*u+side*4*u,q-direction*10*u-side*4*u])
		canvas.draw_colored_polygon(head,c)
	var caption: String=item["label"]
	if item["measure"]:
		var length: float=NotLightStereometryModel.point(state,item["refs"][0]).distance_to(NotLightStereometryModel.point(state,item["refs"][1]))
		caption=(caption+"  "+str(snappedf(length,0.001))).strip_edges()
	if not caption.is_empty():
		var normal: Vector2=(q-p).normalized().orthogonal()
		if normal.y>0.05: normal=-normal
		labels.append({"anchor":(p+q)*0.5,"direction":normal,"text":caption,"color":c,"feature":PackedVector2Array([p,q])})
