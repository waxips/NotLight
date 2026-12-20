# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightStereometryModel
extends RefCounted

const ID: String = "notlight.native.stereometry"
const MAX_POINTS: int = 384
const MAX_ELEMENTS: int = 640
const MAX_SOURCE: int = 120000
const PRESETS: PackedStringArray = ["cube", "box", "prism", "pyramid", "tetrahedron", "octahedron", "cylinder", "cone", "sphere"]

static func number(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and absf(float(v)) <= 100000.0

static func vector(v: Array) -> Vector3:
	return Vector3(float(v[0]),float(v[1]),float(v[2]))

static func coords(v: Vector3) -> Array:
	return [v.x,v.y,v.z]

static func normalize(raw: Dictionary) -> Dictionary:
	if raw.get("version",1)!=1: return {}
	var p: Variant=raw.get("points")
	var e: Variant=raw.get("elements")
	if not p is Dictionary or not e is Array or p.size()>MAX_POINTS or e.size()>MAX_ELEMENTS: return {}
	var points: Dictionary={}
	for key: Variant in p:
		if not key is String or not NotLightGeometryModel.valid_id(key): return {}
		var a: Variant=p[key]
		if not a is Array or a.size()!=3: return {}
		for v: Variant in a:
			if not number(v): return {}
		points[key]=coords(vector(a))
	var elements: Array=[]
	var total_refs: int=0
	for item: Variant in e:
		if not item is Dictionary: return {}
		var kind: String=str(item.get("kind",""))
		var refs: Variant=item.get("refs")
		var limits: Vector2i=Vector2i(2,2) if kind=="segment" else (Vector2i(3,64) if kind in ["face","section"] else Vector2i(0,0))
		if limits.x==0 or not NotLightGeometryModel.valid_refs(refs,points,limits.x,limits.y): return {}
		total_refs+=refs.size()
		if total_refs>4096: return {}
		var unique: Dictionary={}
		for ref: String in refs:
			if unique.has(ref): return {}
			unique[ref]=true
		var color: String=Color.from_string(str(item.get("color","")),Color("289f85ff" if kind=="section" else "608ab8ff")).to_html(true)
		var fill: String=Color.from_string(str(item.get("fill","")),Color("289f8540" if kind=="section" else "608ab818")).to_html(true)
		elements.append({"kind":kind,"refs":refs.duplicate(),"mesh":bool(item.get("mesh",false)),"color":color,"fill":fill,"dashed":bool(item.get("dashed",false)),"arrow":bool(item.get("arrow",false)),"measure":bool(item.get("measure",false)),"label":str(item.get("label","")).left(80)})
	var angles: Array=[]
	for key: String in ["yaw","pitch"]:
		var value: Variant=raw.get(key,35.0 if key=="yaw" else 25.0)
		if not number(value): return {}
		angles.append(float(value))
	var hidden: Variant=raw.get("hidden_labels",[])
	if not hidden is Array or hidden.size()>MAX_POINTS: return {}
	var hidden_labels: Array=[]
	for ref: Variant in hidden:
		if not ref is String or not points.has(ref): return {}
		if not hidden_labels.has(ref): hidden_labels.append(ref)
	var display_names: Dictionary = {}
	var names: Variant = raw.get("point_names",{})
	if not names is Dictionary or names.size()>MAX_POINTS: return {}
	for ref: Variant in names:
		if not points.has(ref) or not names[ref] is String: return {}
		display_names[ref]=str(names[ref]).left(32)
	var body_names: Dictionary={}
	var raw_names: Variant=raw.get("body_names",{})
	if not raw_names is Dictionary or raw_names.size()>MAX_POINTS: return {}
	for ref: Variant in raw_names:
		if not points.has(ref) or not raw_names[ref] is String: return {}
		body_names[ref]=str(raw_names[ref]).left(64)
	var body_types: Dictionary={}
	var raw_types: Variant=raw.get("body_types",{})
	if not raw_types is Dictionary or raw_types.size()>MAX_POINTS: return {}
	for ref: Variant in raw_types:
		if not points.has(ref) or not raw_types[ref] is String or not PRESETS.has(raw_types[ref]): return {}
		body_types[ref]=raw_types[ref]
	var zoom: Variant=raw.get("zoom",1.0)
	if not number(zoom): return {}
	return {"point_names":display_names,"body_names":body_names,"body_types":body_types,"zoom":clampf(float(zoom),0.35,3.0),"version":1,"title":str(raw.get("title","")).left(120),"points":points,"elements":elements,"yaw":fposmod(angles[0],360.0),"pitch":clampf(angles[1],-89.0,89.0),"perspective":bool(raw.get("perspective",false)),"labels":bool(raw.get("labels",true)),"faces":bool(raw.get("faces",true)),"axes":bool(raw.get("axes",true)),"hidden_labels":hidden_labels,"hidden_edges":bool(raw.get("hidden_edges",true))}

static func token(raw: Dictionary) -> String:
	var state: Dictionary=normalize(raw)
	if state.is_empty(): return ""
	var result: String=JSON.stringify({"schema":"notlight.object","version":1,"module_id":ID,"state":state})
	return result if result.length()<=MAX_SOURCE else ""

static func point(state: Dictionary, ref: String) -> Vector3:
	return vector(state["points"][ref])

static func area(state: Dictionary, refs: Array) -> float:
	var normal: Vector3=Vector3.ZERO
	var origin: Vector3=point(state,refs[0])
	for i: int in range(1,refs.size()-1):
		normal+=(point(state,refs[i])-origin).cross(point(state,refs[i+1])-origin)
	return normal.length()*0.5

static func empty() -> Dictionary:
	return {"version":1,"points":{},"elements":[],"hidden_labels":[],"point_names":{},"body_names":{},"body_types":{},"yaw":35.0,"pitch":25.0,"labels":true,"faces":true,"axes":true}

static func example() -> Dictionary:
	return append_preset(empty(),"cube",6.0)

static func _add_point(state: Dictionary, prefix: String, name: String, p: Vector3, offset: Vector3, hide: bool=false) -> String:
	var id: String=prefix+name
	state["points"][id]=coords(p+offset)
	if hide: state["hidden_labels"].append(id)
	elif not prefix.is_empty():
		if not state.has("point_names"): state["point_names"]={}
		state["point_names"][id]=name
	return id

static func _face(state: Dictionary, refs: Array) -> void:
	state["elements"].append({"kind":"face","refs":refs})

static func _ring(state: Dictionary, prefix: String, name: String, n: int, r: float, z: float, offset: Vector3, hide: bool) -> Array:
	var refs: Array=[]
	for i: int in range(n):
		var angle: float=TAU*float(i)/float(n)
		refs.append(_add_point(state,prefix,name+str(i),Vector3(r*cos(angle),r*sin(angle),z),offset,hide))
	return refs

# Presets expand to ordinary editable XYZ vertices and polygon faces. Several
# independent bodies may share one object, without a separate scene or viewport.
static func append_preset(raw: Dictionary, kind: String, extent: float=6.0) -> Dictionary:
	if not PRESETS.has(kind) or not number(extent) or extent<=0: return {}
	var state: Dictionary=raw.duplicate(true)
	var prefix: String=""
	var offset: Vector3=Vector3.ZERO
	if not state["points"].is_empty():
		var right: float=-INF
		for value: Array in state["points"].values(): right=maxf(right,float(value[0]))
		offset.x=right+extent*0.7
		for i: int in range(1,MAX_POINTS+1):
			var candidate: String="S"+str(i)+"_"
			var used: bool=false
			for key: String in state["points"]:
				if key.begins_with(candidate): used=true; break
			if not used: prefix=candidate; break
	var first_element: int=state["elements"].size()
	var r: float=extent*0.5
	if kind in ["cube","box"]:
		var depth: float=extent if kind=="cube" else extent*0.65
		var height: float=extent if kind=="cube" else extent*0.8
		var names: Array=["A","B","C","D","A1","B1","C1","D1"]
		var positions: Array=[Vector3(-r,-depth/2,0),Vector3(r,-depth/2,0),Vector3(r,depth/2,0),Vector3(-r,depth/2,0),Vector3(-r,-depth/2,height),Vector3(r,-depth/2,height),Vector3(r,depth/2,height),Vector3(-r,depth/2,height)]
		for i: int in range(8): _add_point(state,prefix,names[i],positions[i],offset)
		for indices: Array in [[0,3,2,1],[4,5,6,7],[0,1,5,4],[1,2,6,5],[2,3,7,6],[3,0,4,7]]:
			var refs: Array=[]
			for i: int in indices: refs.append(prefix+names[i])
			_face(state,refs)
	elif kind=="sphere":
		var rings: Array=[]
		var top: String=_add_point(state,prefix,"N",Vector3(0,0,r),offset,true)
		var bottom: String=_add_point(state,prefix,"S",Vector3(0,0,-r),offset,true)
		for j: int in range(1,8):
			var angle: float=PI*float(j)/8.0
			rings.append(_ring(state,prefix,"R"+str(j)+"_",16,r*sin(angle),r*cos(angle),offset,true))
		for i: int in range(16):
			var k: int=(i+1)%16
			_face(state,[top,rings[0][i],rings[0][k]])
			_face(state,[bottom,rings[6][k],rings[6][i]])
			for j: int in range(6): _face(state,[rings[j][i],rings[j+1][i],rings[j+1][k],rings[j][k]])
	elif kind=="octahedron":
		var ring: Array=_ring(state,prefix,"P",4,r,0,offset,false)
		var top: String=_add_point(state,prefix,"T",Vector3(0,0,r),offset)
		var bottom: String=_add_point(state,prefix,"B",Vector3(0,0,-r),offset)
		for i: int in range(4):
			_face(state,[top,ring[i],ring[(i+1)%4]])
			_face(state,[bottom,ring[(i+1)%4],ring[i]])
	else:
		var n: int=24 if kind in ["cylinder","cone"] else (3 if kind in ["prism","tetrahedron"] else 4)
		var hide: bool=n>8
		var lower: Array=_ring(state,prefix,"P",n,r,0,offset,hide)
		var reversed: Array=lower.duplicate(); reversed.reverse(); _face(state,reversed)
		if kind in ["cylinder","prism"]:
			var upper: Array=_ring(state,prefix,"Q",n,r,extent,offset,hide)
			_face(state,upper)
			for i: int in range(n): _face(state,[lower[i],lower[(i+1)%n],upper[(i+1)%n],upper[i]])
		else:
			var height: float=extent if kind!="tetrahedron" else r*sqrt(2.0)
			var top: String=_add_point(state,prefix,"T",Vector3(0,0,height),offset)
			for i: int in range(n): _face(state,[lower[i],lower[(i+1)%n],top])
	if not state.has("body_types"): state["body_types"]={}
	state["body_types"][state["elements"][first_element]["refs"][0]]=kind
	if kind in ["sphere","cylinder","cone"]:
		for i: int in range(first_element,state["elements"].size()): state["elements"][i]["mesh"]=true
	return normalize(state)

# Intersect one connected convex polyhedral body with the plane through three
# named points. The first point must be a vertex of the desired body unless
# an optional fourth point identifies the body. Result is a frozen polygon.
static func cut(raw: Dictionary, plane: Array) -> Dictionary:
	var state: Dictionary=normalize(raw)
	if state.is_empty() or not NotLightGeometryModel.valid_refs(plane,state["points"],3,4): return {}
	var a: Vector3=point(state,plane[0]); var b: Vector3=point(state,plane[1]); var c: Vector3=point(state,plane[2])
	var normal: Vector3=(b-a).cross(c-a)
	if normal.length()<0.000001: return {}
	normal=normal.normalized()
	var adjacency: Dictionary={}
	var edges: Dictionary={}
	for item: Dictionary in state["elements"]:
		if item["kind"]!="face": continue
		var refs: Array=item["refs"]
		for i: int in range(refs.size()):
			var u: String=refs[i]; var v: String=refs[(i+1)%refs.size()]
			if not adjacency.has(u): adjacency[u]=[]
			if not adjacency.has(v): adjacency[v]=[]
			adjacency[u].append(v); adjacency[v].append(u)
			edges[u+":"+v if u<v else v+":"+u]=[u,v]
	var seed: String=plane[3] if plane.size()==4 else plane[0]
	if not adjacency.has(seed): return {}
	var component: Dictionary={}
	component[seed]=true
	var pending: Array=[seed]
	while not pending.is_empty():
		var current: String=pending.pop_back()
		for neighbor: String in adjacency[current]:
			if not component.has(neighbor): component[neighbor]=true; pending.append(neighbor)
	var hits: Array[Vector3]=[]
	var extent: float=1.0
	for ref: String in component: extent=maxf(extent,point(state,ref).distance_to(a))
	var epsilon: float=extent*0.00001
	# Refuse open/nonconvex or warped input rather than invent a section.
	var edge_counts: Dictionary={}
	for item: Dictionary in state["elements"]:
		if item["kind"]!="face" or not component.has(item["refs"][0]): continue
		var refs: Array=item["refs"]
		var origin: Vector3=point(state,refs[0])
		var face_normal: Vector3=Vector3.ZERO
		for i: int in range(1,refs.size()-1): face_normal+=(point(state,refs[i])-origin).cross(point(state,refs[i+1])-origin)
		if face_normal.length()<0.000001: return {}
		face_normal=face_normal.normalized()
		for ref: String in refs:
			if absf(face_normal.dot(point(state,ref)-origin))>epsilon: return {}
		var positive: bool=false; var negative: bool=false
		for ref: String in component:
			var distance: float=face_normal.dot(point(state,ref)-origin)
			positive=positive or distance>epsilon; negative=negative or distance< -epsilon
			if positive and negative: return {}
		for i: int in range(refs.size()):
			var u: String=refs[i]; var v: String=refs[(i+1)%refs.size()]
			var pair: String=u+":"+v if u<v else v+":"+u
			edge_counts[pair]=int(edge_counts.get(pair,0))+1
	for count: int in edge_counts.values():
		if count!=2: return {}
	for edge: Array in edges.values():
		if not component.has(edge[0]): continue
		var p: Vector3=point(state,edge[0]); var q: Vector3=point(state,edge[1])
		var d0: float=normal.dot(p-a); var d1: float=normal.dot(q-a)
		if absf(d0)<=epsilon: _unique_hit(hits,p,epsilon)
		if absf(d1)<=epsilon: _unique_hit(hits,q,epsilon)
		if (d0>epsilon and d1< -epsilon) or (d0< -epsilon and d1>epsilon): _unique_hit(hits,p.lerp(q,d0/(d0-d1)),epsilon)
	if hits.size()<3 or hits.size()>64: return {}
	var center: Vector3=Vector3.ZERO
	for p: Vector3 in hits: center+=p
	center/=float(hits.size())
	var axis: Vector3=(b-a).normalized(); var perpendicular: Vector3=normal.cross(axis)
	hits.sort_custom(func(p: Vector3,q: Vector3) -> bool: return atan2((p-center).dot(perpendicular),(p-center).dot(axis))<atan2((q-center).dot(perpendicular),(q-center).dot(axis)))
	var section: Array=[]
	for p: Vector3 in hits:
		var found: String=""
		for key: String in state["points"]:
			if point(state,key).distance_to(p)<=epsilon: found=key; break
		if found.is_empty():
			for i: int in range(1,MAX_POINTS+1):
				var candidate: String="Cut"+str(i)
				if not state["points"].has(candidate): found=candidate; state["points"][found]=coords(p); break
		if found.is_empty(): return {}
		section.append(found)
	state["elements"].append({"kind":"section","refs":section,"measure":true})
	return normalize(state)

static func _unique_hit(hits: Array[Vector3],p: Vector3,epsilon: float) -> void:
	for q: Vector3 in hits:
		if p.distance_to(q)<=epsilon: return
	hits.append(p)

# Face-connected components are independent bodies. Free construction points
# remain independent, so selecting one body does not silently move another.
static func bodies(state: Dictionary) -> Array[Dictionary]:
	var groups: Array[Dictionary] = []
	var adjacency: Dictionary = {}
	for item: Dictionary in state.get("elements",[]):
		if item["kind"] != "face": continue
		var refs: Array = item["refs"]
		for ref: String in refs:
			if not adjacency.has(ref): adjacency[ref] = []
			if ref != refs[0]:
				adjacency[ref].append(refs[0]); adjacency[refs[0]].append(ref)
	var visited: Dictionary = {}
	for seed: String in adjacency:
		if visited.has(seed): continue
		var members: Dictionary = {}
		members[seed]=true
		var pending: Array = [seed]
		visited[seed] = true
		while not pending.is_empty():
			var key: String = pending.pop_back()
			for ref: String in adjacency[key]:
				if not visited.has(ref):
					visited[ref]=true; members[ref]=true; pending.append(ref)
		var indices: Array[int] = []
		for i: int in range(state["elements"].size()):
			var item: Dictionary = state["elements"][i]
			if item["kind"] == "face" and members.has(item["refs"][0]): indices.append(i)
		groups.append({"seed":seed,"points":members,"faces":indices})
	return groups

static func body_center(state: Dictionary, group: Dictionary) -> Vector3:
	var minimum: Vector3=Vector3(INF,INF,INF)
	var maximum: Vector3=Vector3(-INF,-INF,-INF)
	for ref: String in group["points"]:
		var p: Vector3=point(state,ref)
		minimum=minimum.min(p); maximum=maximum.max(p)
	return (minimum+maximum)*0.5

static func transform_body(raw: Dictionary, group: Dictionary, target: Vector3, factor: float) -> Dictionary:
	return transform_body_axes(raw,group,target,Vector3.ONE*factor,0.0)

static func transform_body_axes(raw: Dictionary, group: Dictionary, target: Vector3, factors: Vector3, angle: float) -> Dictionary:
	if not target.is_finite() or not factors.is_finite() or minf(factors.x,minf(factors.y,factors.z))<=0 or not is_finite(angle): return {}
	var state: Dictionary=raw.duplicate(true)
	var center: Vector3=body_center(state,group)
	for ref: String in group["points"]:
		var delta: Vector3=(point(state,ref)-center)*factors
		state["points"][ref]=coords(target+delta.rotated(Vector3(0,0,1),deg_to_rad(angle)))
	return normalize(state)

static func delete_body(raw: Dictionary, group: Dictionary) -> Dictionary:
	var state: Dictionary=raw.duplicate(true)
	var keep: Array=[]
	for item: Dictionary in state["elements"]:
		var touches: bool=false
		for ref: String in item["refs"]:
			if group["points"].has(ref): touches=true; break
		if not touches: keep.append(item)
	state["elements"]=keep
	for ref: String in group["points"]:
		state["points"].erase(ref); state["hidden_labels"].erase(ref); state["point_names"].erase(ref); state["body_names"].erase(ref); state["body_types"].erase(ref)
	return normalize(state)


# Multiple solids may deliberately share conventional point names. Disambiguate
# display strings without changing IDs, user-entered names or saved geometry.
static func display_labels(state: Dictionary) -> Dictionary:
	var result: Dictionary={}
	var counts: Dictionary={}
	var sequence: Dictionary={}
	var names: Dictionary=state.get("point_names",{})
	var hidden: Dictionary={}
	for ref: String in state.get("hidden_labels",[]): hidden[ref]=true
	for ref: String in state.get("points",{}):
		var caption: String=str(names.get(ref,ref))
		result[ref]=caption
		if not hidden.has(ref): counts[caption]=int(counts.get(caption,0))+1
	for ref: String in result:
		var caption: String=result[ref]
		if hidden.has(ref) or int(counts.get(caption,0))<=1: continue
		sequence[caption]=int(sequence.get(caption,0))+1
		result[ref]=caption+"·"+str(sequence[caption])
	return result
