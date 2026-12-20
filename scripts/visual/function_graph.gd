# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightFunctionGraph
extends RefCounted

# A bounded real-valued evaluator for the existing school mathematics AST.
# No Expression.execute(), script evaluation, or external provider is involved.
const MAX_SOURCE: int = 384
const MAX_OPERATIONS: int = 128
const SAMPLES: int = 512
var latex: String = ""
var error: String = ""
var _node: Dictionary = {}
var _compiled_source: String = ""
var _sample_run: PackedVector2Array = PackedVector2Array()
var _budget: int = 0
var curves: Array[PackedVector2Array] = []
var limits: Rect2 = Rect2(-6, -4, 12, 8)
var _formula_texture: Texture2D
var _formula_requested: bool = false

func compile(source: String) -> bool:
	if _compiled_source == source and not _node.is_empty() and error.is_empty(): return true
	_compiled_source = ""
	_formula_texture = null
	_formula_requested = false
	_node.clear()
	latex = ""
	error = "visual.graph_invalid"
	var input: String = LatexClipboardHeuristics.normalized_source(source)
	if input.is_empty() or input.length() > MAX_SOURCE or input.contains("\n"):
		return false
	# The school parser deliberately rejects bare numbers/symbols in clipboard
	# detection. A synthetic assignment makes graph input unambiguous.
	if not input.contains("="):
		input = "y=" + input
	var parsed: FormulaTextInterpretation = SchoolMathLatexParser.parse(input) if input.contains("\\") or input.contains("{") else PlainMathParser.parse(input)
	if not parsed.recognized or not parsed.has_semantic_math():
		return false
	var root_node: Dictionary = MathContractV1.single_expression(parsed.math)
	if str(root_node.get("type", "")) != "relation" or str(root_node.get("op", "")) != "eq":
		return false
	var left: Dictionary = root_node.get("left", {})
	var args: Array = left.get("args", [])
	var valid_left: bool = str(left.get("type", "")) == "symbol" and str(left.get("name", "")) == "y"
	if str(left.get("type", "")) == "call" and str(left.get("name", "")) in ["f", "g", "h"] and args.size() == 1:
		var arg: Dictionary = args[0]
		valid_left = str(arg.get("type", "")) == "symbol" and str(arg.get("name", "")) == "x"
	if not valid_left:
		return false
	var right: Dictionary = root_node.get("right", {})
	_budget = MAX_OPERATIONS
	if not _supported(right):
		return false
	_node = right
	_compiled_source = source
	latex = parsed.latex
	error = ""
	return true

func _supported(node: Dictionary) -> bool:
	_budget -= 1
	if _budget < 0:
		return false
	match str(node.get("type", "")):
		"number", "constant":
			return true
		"symbol":
			return str(node.get("name", "")) == "x"
		"neg":
			return _supported(node["arg"])
		"root":
			return _supported(node["radicand"])
		"div":
			return _supported(node["numerator"]) and _supported(node["denominator"])
		"pow":
			return _supported(node["base"]) and _supported(node["exponent"])
		"add", "mul", "function":
			for child: Dictionary in node.get("args", []):
				if not _supported(child):
					return false
			return true
	return false

func evaluate(x: float) -> float:
	return _eval(_node, x) if not _node.is_empty() else NAN

func _eval(node: Dictionary, x: float) -> float:
	match str(node.get("type", "")):
		"number": return float(node["value"])
		"constant": return PI if node["name"] == "pi" else exp(1.0)
		"symbol": return x
		"neg": return -_eval(node["arg"], x)
		"root":
			var a: float = _eval(node["radicand"], x)
			var degree: int = int(node["degree"])
			return -pow(-a, 1.0 / degree) if a < 0.0 and degree % 2 == 1 else pow(a, 1.0 / degree) if a >= 0.0 else NAN
		"div":
			var denominator: float = _eval(node["denominator"], x)
			return _eval(node["numerator"], x) / denominator if denominator != 0.0 else NAN
		"pow": return pow(_eval(node["base"], x), _eval(node["exponent"], x))
		"add", "mul":
			var adding: bool = node["type"] == "add"
			var value: float = 0.0 if adding else 1.0
			for child: Dictionary in node["args"]:
				var part: float = _eval(child, x)
				value = value + part if adding else value * part
			return value
		"function":
			return _eval_function(str(node["name"]), node["args"], x)
	return NAN

func _eval_function(name: String, args: Array, x: float) -> float:
	var a: float = _eval(args[0], x)
	if not is_finite(a):
		return NAN
	match name:
		"sin": return sin(a)
		"cos": return cos(a)
		"tan": return tan(a) if absf(cos(a)) > 1e-12 else NAN
		"cot": return cos(a) / sin(a) if absf(sin(a)) > 1e-12 else NAN
		"sec": return 1.0 / cos(a) if absf(cos(a)) > 1e-12 else NAN
		"csc": return 1.0 / sin(a) if absf(sin(a)) > 1e-12 else NAN
		"asin": return asin(a) if absf(a) <= 1.0 else NAN
		"acos": return acos(a) if absf(a) <= 1.0 else NAN
		"atan": return atan(a)
		"acot": return atan2(1.0, a)
		"sqrt": return sqrt(a) if a >= 0.0 else NAN
		"exp": return exp(a)
		"abs": return absf(a)
		"sign": return signf(a)
		"ln": return log(a) if a > 0.0 else NAN
		"lg": return log(a) / log(10.0) if a > 0.0 else NAN
		"log":
			var base: float = _eval(args[1], x) if args.size() == 2 else exp(1.0)
			return log(a) / log(base) if a > 0.0 and base > 0.0 and base != 1.0 else NAN
		"min", "max":
			for index: int in range(1, args.size()):
				var b: float = _eval(args[index], x)
				if not is_finite(b): return NAN
				a = minf(a, b) if name == "min" else maxf(a, b)
			return a
		"factorial":
			if a < 0 or a > 170 or a != floor(a): return NAN
			var result: float = 1.0
			for i: int in range(2, int(a) + 1): result *= i
			return result
		"binomial":
			var b: float = _eval(args[1], x)
			if not is_finite(b) or a < 0 or a > 170 or b < 0 or b > a or a != floor(a) or b != floor(b): return NAN
			var result: float = 1.0
			for i: int in range(1, int(minf(b, a - b)) + 1): result *= (a - i + 1.0) / i
			return result
	return NAN

func build(state: Dictionary, interactive: bool = false) -> bool:
	curves.clear()
	_sample_run = PackedVector2Array()
	if NotLightVisualObjects.normalized(NotLightVisualObjects.GRAPH_ID, state).is_empty():
		error = "visual.graph_range"
		_node.clear()
		return false
	limits = NotLightVisualObjects.graph_limits(state)
	if not compile(str(state.get("expression", ""))): return false
	_sample_budget = 384 if interactive else 3072
	var samples: int = 192 if interactive else SAMPLES
	var previous: float = _normalized_y(0.0)
	for i: int in range(1, samples + 1):
		var u: float = float(i) / samples
		var y: float = _normalized_y(u)
		_sample_interval(float(i - 1) / samples, previous, u, y, 0)
		previous = y
	_finish_run()
	return true

var _sample_budget: int = 0

func _normalized_y(u: float) -> float:
	return (evaluate(limits.position.x + u * limits.size.x) - limits.position.y) / limits.size.y

func _sample_interval(a: float, ya: float, b: float, yb: float, depth: int) -> void:
	var m: float = (a + b) * 0.5
	var mid: float = _normalized_y(m)
	var finite: bool = is_finite(ya) and is_finite(yb) and is_finite(mid)
	var straight: bool = finite and absf(mid - (ya + yb) * 0.5) <= 0.003 and absf(yb - ya) <= 0.35
	# A sign change alone does not establish a zero: a pole also changes sign.
	var zero: float = -limits.position.y / limits.size.y
	var crosses_zero: bool = finite and (ya - zero) * (yb - zero) < 0.0
	var zero_verified: bool = not crosses_zero or absf(yb - ya) <= 0.025
	if not zero_verified and (straight or depth >= 6) and _sample_budget > 0:
		_sample_budget -= 1
		var candidate: float = lerpf(a, b, (zero - ya) / (yb - ya))
		var at_candidate: float = _normalized_y(candidate)
		zero_verified = is_finite(at_candidate) and absf(at_candidate - zero) <= 0.003
	straight = straight and zero_verified
	if straight:
		_append_segment(_clip_segment(Vector2(a, ya), Vector2(b, yb)))
		return
	if not is_finite(ya) and not is_finite(yb) and not is_finite(mid):
		_finish_run()
		return
	if depth < 6 and _sample_budget >= 2:
		_sample_budget -= 2
		_sample_interval(a, ya, m, mid, depth + 1)
		_sample_interval(m, mid, b, yb, depth + 1)
	elif finite and zero_verified and absf(yb - ya) < 1.5 and absf(mid - (ya + yb) * 0.5) < 0.025:
		_append_segment(_clip_segment(Vector2(a, ya), Vector2(b, yb)))
	else:
		_finish_run()

func _append_segment(segment: PackedVector2Array) -> void:
	if segment.size() != 2:
		_finish_run()
		return
	if not _sample_run.is_empty() and not _sample_run[-1].is_equal_approx(segment[0]): _finish_run()
	if _sample_run.is_empty(): _sample_run.append(segment[0])
	_sample_run.append(segment[1])

func _finish_run() -> void:
	if _sample_run.size() >= 2: curves.append(_sample_run)
	_sample_run = PackedVector2Array()

static func _clip_segment(a: Vector2, b: Vector2) -> PackedVector2Array:
	if (a.y < 0.0 and b.y < 0.0) or (a.y > 1.0 and b.y > 1.0): return PackedVector2Array()
	var dy: float = b.y - a.y
	if a.y < 0.0 or a.y > 1.0: a = a.lerp(b, (clampf(a.y, 0, 1) - a.y) / dy)
	if b.y < 0.0 or b.y > 1.0: b = b.lerp(a, (clampf(b.y, 0, 1) - b.y) / (a.y - b.y))
	return PackedVector2Array([a, b])

func formula_texture(service: FormulaRenderService) -> Texture2D:
	if _formula_texture != null or service == null or latex.is_empty() or not service.backend_available(): return _formula_texture
	var record: Dictionary = {"source_latex": latex, "display_mode": FormulaStore.DISPLAY_BLOCK, "font_scale": 1.0}
	var texture: Texture2D = service.get_cached_texture(record, 768)
	if texture == null and not _formula_requested:
		_formula_requested = true
		texture = service.request_texture(record, 768)
	if texture != null: _formula_texture = NotLightRichMathTexture.compact(texture)
	return _formula_texture

func reset_formula_texture() -> void:
	_formula_texture = null
	_formula_requested = false

func set_embedded_formula_texture(texture: Texture2D) -> void:
	_formula_texture = texture
