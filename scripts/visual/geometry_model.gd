# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightGeometryModel
extends RefCounted

const MAX_POINTS: int = 64
const MAX_ELEMENTS: int = 96
const MAX_HEX: int = 16000
const ID: String = "notlight.geometry"

static func empty() -> Dictionary:
	return {"version":1,"grid":true,"points":{},"elements":[]}

static func example() -> Dictionary:
	return {"version": 1, "grid": true, "points": {"A": [0,0], "B": [4,3], "C": [6,0], "M": {"kind":"midpoint","refs":["A","C"]}}, "elements": [{"kind":"polygon","refs":["A","B","C"],"fill":"237f5220"},{"kind":"segment","refs":["B","M"],"color":"527b9eff"},{"kind":"segment","refs":["A","M"],"marks":1,"color":"527b9eff"},{"kind":"segment","refs":["M","C"],"marks":1,"color":"527b9eff"},{"kind":"angle","refs":["B","A","C"],"measure":true},{"kind":"angle","refs":["A","B","C"],"measure":true},{"kind":"angle","refs":["A","C","B"],"measure":true}]}

static func valid_id(id: String) -> bool:
	if id.is_empty() or id.length() > 16: return false
	for i: int in range(id.length()):
		if not "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_".contains(id.substr(i,1)): return false
	return true

static func number(v: Variant) -> bool:
	return (v is float or v is int) and is_finite(float(v)) and absf(float(v)) <= 100000.0

static func valid_refs(value: Variant, points: Dictionary, low: int, high: int) -> bool:
	if not value is Array or value.size() < low or value.size() > high: return false
	for ref: Variant in value:
		if not ref is String or not points.has(ref): return false
	return true

static func normalize(state: Dictionary) -> Dictionary:
	if state.get("version", 1) != 1 or not state.has("points") or not state.has("elements"): return {}
	var p: Variant = state.get("points", {})
	var e: Variant = state.get("elements", [])
	if not p is Dictionary or not e is Array or p.size() > MAX_POINTS or e.size() > MAX_ELEMENTS: return {}
	var points: Dictionary = {}
	for key: Variant in p:
		if not key is String or not valid_id(key): return {}
		var value: Variant = p[key]
		if value is Array and value.size() == 2 and number(value[0]) and number(value[1]):
			points[key] = [float(value[0]),float(value[1])]
		elif value is Dictionary:
			var kind: String = str(value.get("kind", ""))
			var count: int = int({"midpoint":2,"projection":3,"intersection":4,"bisector":3}.get(kind,0))
			if count == 0 or not valid_refs(value.get("refs"),p,count,count): return {}
			points[key] = {"kind":kind,"refs":value["refs"].duplicate()}
		else: return {}
	var elements: Array = []
	for value: Variant in e:
		if not value is Dictionary: return {}
		var kind: String = str(value.get("kind", ""))
		var count: int = int({"segment":2,"line":2,"ray":2,"polygon":3,"circle":2,"arc":3,"sector":3,"angle":3}.get(kind,0))
		if count == 0 or not valid_refs(value.get("refs"),points,count,MAX_POINTS if kind == "polygon" else count): return {}
		var item: Dictionary = {"kind":kind,"refs":value["refs"].duplicate()}
		for key: String in ["color","fill"]:
			if value.has(key): item[key] = Color.from_string(str(value[key]),Color.TRANSPARENT if key == "fill" else Color("237f52")).to_html(true)
		for key: String in ["dashed","measure","right","right_only"]:
			if value.has(key): item[key] = bool(value[key])
		if value.has("label"): item["label"] = str(value["label"]).left(40)
		if value.has("width") and number(value["width"]): item["width"] = clampf(float(value["width"]),0.5,8.0)
		for key: String in ["marks","parallel"]:
			if value.has(key) and number(value[key]): item[key] = clampi(int(value[key]),0,3)
		elements.append(item)
	return {"version":1,"grid":bool(state.get("grid",true)),"points":points,"elements":elements}

# Legacy JSON commonly uses an unmeasured right marker to assert perpendicularity.
# Explicit right_only=false allows ordinary unlabeled arcs in new constructions.
static func angle_right_only(item: Dictionary) -> bool:
	if item.has("right_only"): return bool(item["right_only"])
	var label: String=str(item.get("label","")).strip_edges()
	return bool(item.get("right",false)) and not bool(item.get("measure",false)) and label in ["","90","90°","90.0°"]

# Bounded fixed-point evaluation: unresolved references, cycles and degenerate
# constructions are omitted, never replaced with fabricated coordinates.
static func resolve(state: Dictionary) -> Dictionary:
	var source: Dictionary = state.get("points", {})
	var result: Dictionary = {}
	for id: String in source:
		var p: Variant = source[id]
		if p is Array: result[id] = Vector2(p[0],p[1])
	for iteration: int in range(source.size()):
		var changed: bool = false
		for id: String in source:
			if result.has(id) or not source[id] is Dictionary: continue
			var rule: Dictionary = source[id]
			var args: Array[Vector2] = []
			for ref: String in rule["refs"]:
				if result.has(ref): args.append(result[ref])
			if args.size() != rule["refs"].size(): continue
			var v: Variant = null
			match str(rule["kind"]):
				"midpoint": v = (args[0]+args[1])*0.5
				"projection":
					var d: Vector2 = args[2]-args[1]
					if d.length_squared() > 1e-12: v = args[1]+d*((args[0]-args[1]).dot(d)/d.length_squared())
				"intersection":
					var d: Vector2 = args[1]-args[0]
					var f: Vector2 = args[3]-args[2]
					if absf(d.cross(f)) > 1e-10: v = args[0]+d*((args[2]-args[0]).cross(f)/d.cross(f))
				"bisector":
					var a: float = args[0].distance_to(args[1])
					var b: float = args[2].distance_to(args[1])
					if a > 1e-6 and b > 1e-6: v = (args[0]*b+args[2]*a)/(a+b)
			if v is Vector2 and v.is_finite() and absf(v.x) <= 100000.0 and absf(v.y) <= 100000.0:
				result[id] = v
				changed = true
		if not changed: break
	return result

static func token(state: Dictionary) -> String:
	var clean: Dictionary = normalize(state)
	if clean.is_empty(): return ""
	var hex: String = JSON.stringify(clean).to_utf8_buffer().hex_encode()
	return "![geometry](notlight://geometry/"+hex+")" if hex.length() <= MAX_HEX else ""

static func from_token(hex: String) -> Dictionary:
	if hex.is_empty() or hex.length() > MAX_HEX or hex.length()%2 != 0: return {}
	for i: int in range(hex.length()):
		if not "0123456789abcdef".contains(hex.substr(i,1)): return {}
	var value: Variant = NotLightJsonInput.parse(hex.hex_decode().get_string_from_utf8())
	return normalize(value) if value is Dictionary else {}
