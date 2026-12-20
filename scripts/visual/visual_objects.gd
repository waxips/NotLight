# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightVisualObjects
extends RefCounted

# Built-in spatial types: stored in the packed ModuleStore, never loaded as
# external module packages. All existing transforms, IDs and commands apply.
const CHESS_ID: String = "notlight.native.chess"
const SHAPE_ID: String = "notlight.vector_shape"
const STEREOMETRY_ID: String = "notlight.native.stereometry"
const GEOMETRY_ID: String = "notlight.geometry"
const TIMELINE_ID: String = "notlight.timeline"
const CHART_ID: String = "notlight.chart"
const GRAPH_ID: String = "notlight.function_graph"
const SHAPES: PackedStringArray = ["rectangle", "square", "rounded", "ellipse", "circle", "triangle", "diamond", "polygon", "star", "line", "arrow"]
const GRAPH_DEFAULT: String = "f(x)=x^3-3x"

static func is_visual(module_id: String) -> bool:
	return module_id == SHAPE_ID or module_id == GRAPH_ID or module_id == GEOMETRY_ID or module_id == CHART_ID or module_id == TIMELINE_ID or module_id == STEREOMETRY_ID or module_id == CHESS_ID

static func is_native(module_id: String) -> bool:
	return is_visual(module_id) or NotLightRichContent.is_builtin(module_id)

static func shape_icon(kind: String) -> Texture2D:
	var icons: Dictionary = {
		"rectangle": preload("res://assets/icons/shape_rectangle.svg"),
		"square": preload("res://assets/icons/shape_square.svg"),
		"rounded": preload("res://assets/icons/shape_rounded.svg"),
		"ellipse": preload("res://assets/icons/shape_ellipse.svg"),
		"circle": preload("res://assets/icons/shape_circle.svg"),
		"triangle": preload("res://assets/icons/shape_triangle.svg"),
		"diamond": preload("res://assets/icons/shape_diamond.svg"),
		"polygon": preload("res://assets/icons/shape_polygon.svg"),
		"star": preload("res://assets/icons/shape_star.svg"),
		"line": preload("res://assets/icons/shape_line.svg"),
		"arrow": preload("res://assets/icons/shape_arrow.svg"),
	}
	return icons.get(kind, icons["rectangle"]) as Texture2D

static func shape_key(kind: String) -> String:
	return "visual." + kind

static func title_key(module_id: String) -> String:
	if module_id == CHESS_ID: return "chess.title"
	if module_id == STEREOMETRY_ID: return "stereo.title"
	if module_id == GEOMETRY_ID: return "geometry.title"
	if module_id == CHART_ID: return "chart.title"
	if module_id == TIMELINE_ID: return "timeline.title"
	return "visual.graph" if module_id == GRAPH_ID else "visual.shape"

static func default_shape(kind: String) -> Dictionary:
	return {"kind": kind if SHAPES.has(kind) else "rectangle", "fill": "dcebe0ff", "stroke": "237f52ff", "filled": kind not in ["line", "arrow"], "width": 3.0, "opacity": 1.0, "sides": 6, "radius": 0.15, "label": "", "reverse_x": false, "reverse_y": false, "line_span_x": 1.0, "line_span_y": 1.0}

static func default_graph() -> Dictionary:
	return {"expression": GRAPH_DEFAULT, "x_min": -6.0, "x_max": 6.0, "y_min": -4.0, "y_max": 4.0, "color": "237f52ff", "grid": true, "show_formula": true}

static func normalized(module_id: String, state: Dictionary) -> Dictionary:
	if module_id == CHESS_ID: return NotLightChessModel.normalize(state)
	if module_id == STEREOMETRY_ID: return NotLightStereometryModel.normalize(state)
	if module_id == TIMELINE_ID: return NotLightTimelineModel.normalize(state)
	if module_id == GEOMETRY_ID: return NotLightGeometryModel.normalize(state)
	if module_id == CHART_ID:
		var chart: Dictionary = NotLightChartModel.normalize(state)
		return chart if NotLightChartModel.problem(chart).is_empty() else {}
	if module_id == SHAPE_ID:
		var kind: String = str(state.get("kind", "rectangle"))
		if not SHAPES.has(kind): return {}
		return {"kind": kind, "fill": _color_text(state.get("fill", "dcebe0ff"), "dcebe0ff"), "stroke": _color_text(state.get("stroke", "237f52ff"), "237f52ff"), "filled": bool(state.get("filled", true)), "width": _bounded(state.get("width", 3.0), 0.5, 40.0, 3.0), "opacity": _bounded(state.get("opacity", 1.0), 0.05, 1.0, 1.0), "sides": int(_bounded(state.get("sides", 6), 3, 32, 6)), "radius": _bounded(state.get("radius", 0.15), 0.0, 0.5, 0.15), "label": str(state.get("label", "")).left(240), "reverse_x": bool(state.get("reverse_x", false)), "reverse_y": bool(state.get("reverse_y", false)), "line_span_x": _bounded(state.get("line_span_x", 1.0), 0.0, 1.0, 1.0), "line_span_y": _bounded(state.get("line_span_y", 1.0), 0.0, 1.0, 1.0)}
	if module_id == GRAPH_ID:
		var expression: String = str(state.get("expression", "")).strip_edges()
		if expression.is_empty() or expression.length() > 384 or expression.contains("\n"): return {}
		var x0: float = _bounded(state.get("x_min", -6.0), -1000000.0, 1000000.0, -6.0)
		var x1: float = _bounded(state.get("x_max", 6.0), -1000000.0, 1000000.0, 6.0)
		var y0: float = _bounded(state.get("y_min", -4.0), -1000000.0, 1000000.0, -4.0)
		var y1: float = _bounded(state.get("y_max", 4.0), -1000000.0, 1000000.0, 4.0)
		if x1 - x0 < 0.0001 or y1 - y0 < 0.0001: return {}
		return {"expression": expression, "x_min": x0, "x_max": x1, "y_min": y0, "y_max": y1, "color": _color_text(state.get("color", "237f52ff"), "237f52ff"), "grid": bool(state.get("grid", true)), "show_formula": bool(state.get("show_formula", true))}
	return {}

static func _color_text(value: Variant, fallback: String) -> String:
	return Color.from_string(str(value), Color.from_string(fallback, Color.WHITE)).to_html(true)

static func _bounded(value: Variant, low: float, high: float, fallback: float) -> float:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT: return fallback
	var number: float = float(value)
	return clampf(number, low, high) if is_finite(number) else fallback

static func graph_limits(state: Dictionary) -> Rect2:
	var checked: Dictionary = normalized(GRAPH_ID, state)
	if checked.is_empty(): return Rect2(-6, -4, 12, 8)
	return Rect2(float(checked["x_min"]), float(checked["y_min"]), float(checked["x_max"]) - float(checked["x_min"]), float(checked["y_max"]) - float(checked["y_min"]))

static func default_size(module_id: String, state: Dictionary) -> Vector2:
	if module_id == CHESS_ID: return Vector2(400,420)
	if module_id == TIMELINE_ID: return NotLightTimelineModel.extent(state)
	if module_id in [GRAPH_ID, GEOMETRY_ID, CHART_ID, STEREOMETRY_ID]: return Vector2(560, 400)
	var kind: String = str(state.get("kind", ""))
	if kind in ["square", "circle"]: return Vector2(220, 220)
	return Vector2(280, 100) if kind in ["line", "arrow"] else Vector2(260, 200)

static func make_create(module_id: String, state: Dictionary, center: Vector2, runtime: BoardRuntime) -> CreateModuleCommand:
	var extent: Vector2 = default_size(module_id, state)
	return CreateModuleCommand.new(Rect2(center - extent * 0.5, extent), module_id, 1, state, NotLightL10n.text(title_key(module_id)), PackedStringArray(), runtime.model.get_max_z_order() + 1)

# Local plot camera; its ranges are independent of spatial object transforms.
static func with_limits(state: Dictionary, limits: Rect2) -> Dictionary:
	if not limits.position.is_finite() or not limits.size.is_finite() or limits.size.x < 0.0001 or limits.size.y < 0.0001: return {}
	if limits.position.x < -1000000.0 or limits.position.y < -1000000.0 or limits.end.x > 1000000.0 or limits.end.y > 1000000.0: return {}
	var next: Dictionary = state.duplicate(true)
	next["x_min"] = limits.position.x
	next["x_max"] = limits.end.x
	next["y_min"] = limits.position.y
	next["y_max"] = limits.end.y
	return normalized(GRAPH_ID, next)

static func centered_graph(state: Dictionary) -> Dictionary:
	var limits: Rect2 = graph_limits(state)
	return with_limits(state, Rect2(-limits.size * 0.5, limits.size))

static func shape_drag_delta(start: Vector2, finish: Vector2, state: Dictionary, proportional: bool) -> Vector2:
	var delta: Vector2 = finish - start
	var kind: String = str(state.get("kind", ""))
	if kind in ["line", "arrow"]:
		if proportional: delta = Vector2.from_angle(snappedf(delta.angle(), PI / 4.0)) * delta.length()
		return delta
	if proportional or kind in ["square", "circle"]:
		var side: float = maxf(absf(delta.x), absf(delta.y))
		delta = Vector2(side if delta.x >= 0 else -side, side if delta.y >= 0 else -side)
	return delta

static func shape_drag(start: Vector2, finish: Vector2, state: Dictionary, proportional: bool, from_center: bool) -> Rect2:
	var delta: Vector2 = shape_drag_delta(start, finish, state, proportional)
	var bounds: Rect2 = Rect2(start - delta if from_center else start, delta * (2.0 if from_center else 1.0)).abs()
	var extent: Vector2 = bounds.size.max(Vector2(16, 16))
	return Rect2(bounds.get_center() - extent * 0.5, extent)

# A bounded, self-contained graph definition. Hex encoding keeps Markdown table
# separators, parentheses and LaTeX escapes out of the transport token.
static func graph_token(state: Dictionary) -> String:
	var checked: Dictionary = normalized(GRAPH_ID, state)
	if checked.is_empty(): return ""
	var encoded: String = JSON.stringify(checked).to_utf8_buffer().hex_encode()
	return "![graph](notlight://graph/" + encoded + ")" if encoded.length() <= 4096 else ""

static func graph_from_token(encoded: String, table_default: bool = false) -> Dictionary:
	if encoded.is_empty() or encoded.length() > 4096 or encoded.length() % 2 != 0: return {}
	for index: int in range(encoded.length()):
		if not "0123456789abcdef".contains(encoded.substr(index, 1)): return {}
	var value: Variant = NotLightJsonInput.parse(encoded.hex_decode().get_string_from_utf8())
	if not value is Dictionary: return {}
	var state: Dictionary = value as Dictionary
	if table_default and not state.has("show_formula"):
		state["show_formula"] = false
	return normalized(GRAPH_ID, state)


static func clipboard_object(source: String) -> Dictionary:
	var clean: String = source.strip_edges()
	if clean.length() > 131072: return {}
	if clean.begins_with("![timeline](notlight://timeline/") and clean.ends_with(")"):
		var timeline: Dictionary = NotLightTimelineModel.from_token(clean.trim_prefix("![timeline](notlight://timeline/").trim_suffix(")"))
		return {"module_id": TIMELINE_ID, "state": timeline} if not timeline.is_empty() else {}
	if clean.begins_with("![chart](notlight://chart/") and clean.ends_with(")"):
		var chart: Dictionary = NotLightChartModel.from_token(clean.trim_prefix("![chart](notlight://chart/").trim_suffix(")"))
		return {"module_id": CHART_ID, "state": chart} if not chart.is_empty() else {}
	if clean.begins_with("![geometry](notlight://geometry/") and clean.ends_with(")"):
		var geometry: Dictionary = NotLightGeometryModel.from_token(clean.trim_prefix("![geometry](notlight://geometry/").trim_suffix(")"))
		return {"module_id": GEOMETRY_ID, "state": geometry} if not geometry.is_empty() else {}
	if clean.begins_with("![graph](notlight://graph/") and clean.ends_with(")"):
		var graph: Dictionary = graph_from_token(clean.trim_prefix("![graph](notlight://graph/").trim_suffix(")"))
		if not graph.is_empty() and NotLightFunctionGraph.new().compile(str(graph["expression"])):
			return {"module_id": GRAPH_ID, "state": graph}
		return {}
	if not clean.begins_with("{"): return {}
	var parsed: Variant = NotLightJsonInput.parse(clean)
	if parsed is not Dictionary or parsed.get("schema", "") != "notlight.object" or parsed.get("version", 0) != 1: return {}
	var module_id: String = str(parsed.get("module_id", ""))
	if not is_visual(module_id) or parsed.get("state") is not Dictionary: return {}
	var state: Dictionary = normalized(module_id, parsed["state"])
	if state.is_empty(): return {}
	if module_id == GRAPH_ID and not NotLightFunctionGraph.new().compile(str(state["expression"])): return {}
	return {"module_id": module_id, "state": state}

# Batch JSON is deliberately a separate, bounded transport. Ordinary text,
# existing single-object tokens and third-party module IDs keep their behavior.
const MAX_CLIPBOARD_BATCH: int = 32
const MAX_CLIPBOARD_BATCH_CHARS: int = 1048576

static func looks_like_object_batch(source: String) -> bool:
	var clean: String=source.strip_edges()
	if not (clean.begins_with("{") or clean.begins_with("[")): return false
	# Only our explicit schemas opt into batch handling; ordinary JSON remains text.
	return clean.contains('"notlight.objects"') or clean.contains('"notlight.object"')

static func clipboard_objects(source: String) -> Array[Dictionary]:
	var output: Array[Dictionary]=[]
	var clean: String=source.strip_edges()
	if clean.length()>MAX_CLIPBOARD_BATCH_CHARS or not looks_like_object_batch(clean): return output
	var values: Array=[]
	if clean.begins_with("["):
		var stream: Array=_split_object_stream(clean,true)
		if stream.size()!=1 or not stream[0] is Array: return output
		values=stream[0]
	else:
		values=_split_object_stream(clean)
		if values.size()==1 and values[0].get("schema","")=="notlight.objects":
			var bundle: Dictionary=values[0]
			if bundle.get("version",0)!=1 or not bundle.get("objects") is Array: return output
			values=bundle["objects"]
	if values.is_empty() or values.size()>MAX_CLIPBOARD_BATCH: return output
	for raw: Variant in values:
		if not raw is Dictionary or JSON.stringify(raw).length()>131072: return []
		if raw.get("schema","")!="notlight.object" or raw.get("version",0)!=1 or not raw.get("state") is Dictionary: return []
		var item: Dictionary=_batch_entry(raw)
		if item.is_empty(): return []
		output.append(item)
	return output

static func _batch_entry(raw: Dictionary) -> Dictionary:
	var state: Dictionary=raw["state"]
	if raw.get("type","")=="formula":
		var latex: Variant=state.get("source_latex")
		if not latex is String or latex.strip_edges().is_empty() or latex.length()>FormulaStore.MAX_SOURCE_LENGTH: return {}
		var normalized_latex: String=FormulaStore.normalize_source(latex)
		return {"type":"formula","state":{"source_latex":normalized_latex}} if not normalized_latex.strip_edges().is_empty() else {}
	var module_id: String=str(raw.get("module_id",""))
	if NotLightRichContent.is_builtin(module_id):
		var source: String=NotLightRichContent.source_from_state(state)
		var doc: NotLightRichContent=NotLightRichContent.from_source(source)
		if doc==null or doc.is_table()!=(module_id==NotLightRichContent.TABLE_ID): return {}
		# JSON carries no asset payload; avoid dangling asset references.
		if not NotLightRichContent.asset_references(source).is_empty(): return {}
		doc.apply_dimensions(state)
		return {"module_id":module_id,"state":NotLightRichContent.state_for(doc.source,doc.column_widths,doc.row_heights)}
	if not is_visual(module_id): return {}
	var clean: Dictionary=normalized(module_id,state)
	if clean.is_empty(): return {}
	if module_id==GRAPH_ID and not NotLightFunctionGraph.new().compile(str(clean["expression"])): return {}
	return {"module_id":module_id,"state":clean}

static func _split_object_stream(source: String,allow_array: bool=false) -> Array:
	var values: Array=[]
	var start: int=-1
	var depth: int=0
	var quoted: bool=false
	var escaped: bool=false
	for i: int in range(source.length()):
		var ch: String=source[i]
		if start<0:
			if ch in [" ","\t","\r","\n"]: continue
			if ch!="{" and not (allow_array and ch=="["): return []
			start=i; depth=1; continue
		if quoted:
			if escaped: escaped=false
			elif ch=="\\": escaped=true
			elif ch=='"': quoted=false
			continue
		if ch=='"': quoted=true
		elif ch in ["{","["]:
			depth+=1
			if depth>32: return []
		elif ch in ["}","]"]:
			depth-=1
			if depth==0:
				var raw: Variant=NotLightJsonInput.parse(source.substr(start,i-start+1))
				if not raw is Dictionary and not (allow_array and raw is Array): return []
				values.append(raw); start=-1
				if values.size()>MAX_CLIPBOARD_BATCH: return []
	return values if start<0 and not quoted and depth==0 else []
