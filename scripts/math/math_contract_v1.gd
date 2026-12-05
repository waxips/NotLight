# SPDX-License-Identifier: GPL-3.0-or-later
class_name MathContractV1
extends RefCounted

const SCHEMA: String = "notlight.math"
const VERSION: int = 1
const DEFAULT_DOMAIN: String = "real"
const MAX_EXPRESSIONS: int = 16
const MAX_NODES: int = 1024
const MAX_DEPTH: int = 48
const MAX_SYMBOL_LENGTH: int = 32
const MAX_NUMBER_LENGTH: int = 128
const MAX_FUNCTION_ARGS: int = 16
const MIN_ROOT_DEGREE: int = 2
const MAX_ROOT_DEGREE: int = 64

const NODE_NUMBER: String = "number"
const NODE_SYMBOL: String = "symbol"
const NODE_CONSTANT: String = "constant"
const NODE_ADD: String = "add"
const NODE_MUL: String = "mul"
const NODE_DIV: String = "div"
const NODE_POW: String = "pow"
const NODE_ROOT: String = "root"
const NODE_NEG: String = "neg"
const NODE_FUNCTION: String = "function"
const NODE_CALL: String = "call"
const NODE_RELATION: String = "relation"
const NODE_LOGIC: String = "logic"

const RELATION_EQ: String = "eq"
const RELATION_LT: String = "lt"
const RELATION_LE: String = "le"
const RELATION_GT: String = "gt"
const RELATION_GE: String = "ge"
const RELATION_NE: String = "ne"

const LOGIC_AND: String = "and"
const LOGIC_OR: String = "or"

# This is the school-math semantic vocabulary, not a provider API mirror. It is
# intentionally broad enough for the algebraic part of the Ukrainian school
# curriculum while keeping every constructor explicit and bounded.
const ALLOWED_FUNCTIONS: PackedStringArray = [
	"sqrt", "sin", "cos", "tan", "cot", "sec", "csc", "asin", "acos", "atan", "acot",
	"log", "lg", "ln", "exp", "abs", "sign", "factorial", "binomial", "root", "min", "max",
]
const ALLOWED_CONSTANTS: PackedStringArray = ["pi", "e"]
const ALLOWED_RELATIONS: PackedStringArray = [RELATION_EQ, RELATION_LT, RELATION_LE, RELATION_GT, RELATION_GE, RELATION_NE]
const ALLOWED_LOGIC: PackedStringArray = [LOGIC_AND, LOGIC_OR]


static func make_document(expressions: Array[Dictionary], domain: String = DEFAULT_DOMAIN) -> Dictionary:
	var copied: Array[Dictionary] = []
	for expression: Dictionary in expressions:
		copied.append(expression.duplicate(true))
	var result: Dictionary = {
		"schema": SCHEMA,
		"version": VERSION,
		"domain": domain if domain == DEFAULT_DOMAIN else DEFAULT_DOMAIN,
		"expressions": copied,
	}
	result["symbols"] = symbols_for_document(result)
	return result


static func normalize_document(value: Variant) -> Dictionary:
	if value is not Dictionary:
		return {}
	var source: Dictionary = value as Dictionary
	if str(source.get("schema", "")) != SCHEMA or int(source.get("version", -1)) != VERSION:
		return {}
	var raw_expressions: Variant = source.get("expressions", [])
	if raw_expressions is not Array:
		return {}
	var source_expressions: Array = raw_expressions as Array
	if source_expressions.is_empty() or source_expressions.size() > MAX_EXPRESSIONS:
		return {}
	var expressions: Array[Dictionary] = []
	for raw_expression: Variant in source_expressions:
		if raw_expression is not Dictionary:
			return {}
		var normalized_expression: Dictionary = _normalize_wire_node(raw_expression as Dictionary)
		if normalized_expression.is_empty():
			return {}
		expressions.append(normalized_expression)
	var result: Dictionary = make_document(expressions, str(source.get("domain", DEFAULT_DOMAIN)))
	if not is_valid_document(result):
		return {}
	return result


static func to_protocol_document(document: Dictionary) -> Dictionary:
	# Math Contract stays first-class and strongly typed inside NotLight. The
	# process protocol deliberately uses a very small, stable radical vocabulary:
	# square roots travel as function("sqrt", ...); indexed roots use arithmetic
	# carrier shapes made only from div/pow/number plus the recursively encoded
	# radicand. No indexed-root-specific function name crosses the process boundary.
	# The current compute adapter recognizes those exact carrier shapes and restores
	# NODE_ROOT before provider conversion. This keeps transport compatibility
	# separate from school-math semantics and avoids repeating the v49/v50 failures
	# where a valid root was rejected only because a wire function was unknown.
	var canonical: Dictionary = normalize_document(document)
	if canonical.is_empty():
		return {}
	var raw_expressions: Variant = canonical.get("expressions", [])
	if raw_expressions is not Array:
		return {}
	var encoded_expressions: Array[Dictionary] = []
	for raw_expression: Variant in raw_expressions as Array:
		if raw_expression is not Dictionary:
			return {}
		var encoded: Dictionary = _encode_protocol_node(raw_expression as Dictionary)
		if encoded.is_empty():
			return {}
		encoded_expressions.append(encoded)
	return {
		"schema": SCHEMA,
		"version": VERSION,
		"domain": DEFAULT_DOMAIN,
		"expressions": encoded_expressions,
		"symbols": symbols_for_document(canonical),
	}


static func _encode_protocol_node(node: Dictionary) -> Dictionary:
	var kind: String = str(node.get("type", ""))
	if kind == NODE_ROOT:
		var radicand_value: Variant = node.get("radicand")
		if radicand_value is not Dictionary:
			return {}
		var degree_value: Variant = node.get("degree")
		if typeof(degree_value) != TYPE_INT:
			return {}
		var degree: int = int(degree_value)
		if degree < MIN_ROOT_DEGREE or degree > MAX_ROOT_DEGREE:
			return {}
		var encoded_radicand: Dictionary = _encode_protocol_node(radicand_value as Dictionary)
		if encoded_radicand.is_empty():
			return {}
		if degree == 2:
			return {
				"type": NODE_FUNCTION,
				"name": "sqrt",
				"args": [encoded_radicand],
			}

		# Indexed roots deliberately avoid every dedicated helper function on the
		# process wire. Even roots use the principal rational power a^(1/n). For an
		# odd degree n we use an arithmetic carrier
		#
		#     a / (a^(n - 1))^(1/n)
		#
		# which equals the real odd root for every non-zero real a because n - 1 is
		# even. The current compute adapter recognizes this exact AST before provider
		# conversion and restores NODE_ROOT, so a = 0 keeps the school semantics.
		# The carrier's purpose is transport compatibility: it contains only the core
		# v1 arithmetic node types already required by ordinary algebra.
		var reciprocal_degree: Dictionary = divide(number("1"), number(str(degree)))
		if degree % 2 == 1:
			var even_power: Dictionary = power(encoded_radicand.duplicate(true), number(str(degree - 1)))
			var magnitude_factor: Dictionary = power(even_power, reciprocal_degree)
			return divide(encoded_radicand, magnitude_factor)
		return power(encoded_radicand, reciprocal_degree)

	var result: Dictionary = node.duplicate(true)
	for key: String in ["arg", "numerator", "denominator", "base", "exponent", "radicand", "left", "right"]:
		var raw_child: Variant = result.get(key)
		if raw_child is Dictionary:
			var child: Dictionary = _encode_protocol_node(raw_child as Dictionary)
			if child.is_empty():
				return {}
			result[key] = child
	var raw_args: Variant = result.get("args")
	if raw_args is Array:
		var encoded_args: Array[Dictionary] = []
		for raw_arg: Variant in raw_args as Array:
			if raw_arg is not Dictionary:
				return {}
			var encoded_arg: Dictionary = _encode_protocol_node(raw_arg as Dictionary)
			if encoded_arg.is_empty():
				return {}
			encoded_args.append(encoded_arg)
		result["args"] = encoded_args
	return result


static func _normalize_wire_node(node: Dictionary) -> Dictionary:
	# JSON has one numeric type. Godot may therefore decode an integer emitted by
	# a JSON peer as TYPE_FLOAT. Keep the in-memory Math Contract strict,
	# but canonicalize integral wire values before validation. This matters most
	# for first-class root degree, which is intentionally an integer field.
	var result: Dictionary = node.duplicate(true)
	for key: String in ["arg", "numerator", "denominator", "base", "exponent", "radicand", "left", "right"]:
		var raw_child: Variant = result.get(key)
		if raw_child is Dictionary:
			var child: Dictionary = _normalize_wire_node(raw_child as Dictionary)
			if child.is_empty():
				return {}
			result[key] = child
	var raw_args: Variant = result.get("args")
	if raw_args is Array:
		var normalized_args: Array[Dictionary] = []
		for raw_arg: Variant in raw_args as Array:
			if raw_arg is not Dictionary:
				return {}
			var normalized_arg: Dictionary = _normalize_wire_node(raw_arg as Dictionary)
			if normalized_arg.is_empty():
				return {}
			normalized_args.append(normalized_arg)
		result["args"] = normalized_args
	var result_type: String = str(result.get("type", ""))
	if result_type == NODE_ROOT:
		var raw_degree: Variant = result.get("degree")
		if typeof(raw_degree) == TYPE_FLOAT:
			var degree_float: float = float(raw_degree)
			if degree_float < float(MIN_ROOT_DEGREE) or degree_float > float(MAX_ROOT_DEGREE):
				return {}
			var rounded: float = roundf(degree_float)
			if not is_equal_approx(degree_float, rounded):
				return {}
			result["degree"] = int(rounded)
		elif typeof(raw_degree) == TYPE_STRING:
			# MathComputeWireV1 encodes the integer degree as decimal text so the
			# process boundary never depends on a JSON implementation's numeric
			# storage choice. Canonical Math Contract remains integer-only.
			var degree_text: String = str(raw_degree)
			if not degree_text.is_valid_int():
				return {}
			var degree_from_text: int = int(degree_text)
			if degree_from_text < MIN_ROOT_DEGREE or degree_from_text > MAX_ROOT_DEGREE:
				return {}
			result["degree"] = degree_from_text
		return result
	# Early Math Contract builds represented school roots as allow-listed function
	# calls.  Durable Formula records can therefore contain that spelling even
	# after first-class NODE_ROOT was introduced. Canonicalize it here so a Formula
	# has exactly one semantic identity whether it is computed on the Board or
	# reopened in the editor and reparsed from LaTeX.
	if result_type == NODE_FUNCTION:
		var legacy_name: String = str(result.get("name", ""))
		var legacy_args_value: Variant = result.get("args", [])
		if legacy_args_value is Array:
			var legacy_args: Array = legacy_args_value as Array
			if legacy_name == "sqrt" and legacy_args.size() == 1 and legacy_args[0] is Dictionary:
				return root(legacy_args[0] as Dictionary, 2)
			if legacy_name == "root" and legacy_args.size() == 2 and legacy_args[0] is Dictionary and legacy_args[1] is Dictionary:
				var degree_node: Dictionary = legacy_args[1] as Dictionary
				if str(degree_node.get("type", "")) != NODE_NUMBER:
					return {}
				var degree_text: String = str(degree_node.get("value", ""))
				if not degree_text.is_valid_int():
					return {}
				var degree: int = int(degree_text)
				if degree < MIN_ROOT_DEGREE or degree > MAX_ROOT_DEGREE:
					return {}
				return root(legacy_args[0] as Dictionary, degree)
	return result


static func is_valid_document(document: Dictionary) -> bool:
	if str(document.get("schema", "")) != SCHEMA or int(document.get("version", -1)) != VERSION:
		return false
	if str(document.get("domain", DEFAULT_DOMAIN)) != DEFAULT_DOMAIN:
		return false
	var raw_expressions: Variant = document.get("expressions", [])
	if raw_expressions is not Array:
		return false
	var expressions: Array = raw_expressions as Array
	if expressions.is_empty() or expressions.size() > MAX_EXPRESSIONS:
		return false
	var node_budget: Array[int] = [MAX_NODES]
	for raw_expression: Variant in expressions:
		if raw_expression is not Dictionary or not _validate_node(raw_expression as Dictionary, 0, node_budget):
			return false
	return true


static func symbols_for_document(document: Dictionary) -> PackedStringArray:
	var unique: Dictionary = {}
	var raw_expressions: Variant = document.get("expressions", [])
	if raw_expressions is Array:
		for raw_expression: Variant in raw_expressions as Array:
			if raw_expression is Dictionary:
				_collect_symbols(raw_expression as Dictionary, unique)
	var names: PackedStringArray = PackedStringArray()
	for raw_name: Variant in unique.keys():
		names.append(str(raw_name))
	names.sort()
	return names


static func is_valid_symbol(name: String) -> bool:
	return _is_safe_symbol(name)


static func contains_node_type(document: Dictionary, node_type: String) -> bool:
	if node_type.is_empty():
		return false
	var raw_expressions: Variant = document.get("expressions", [])
	if raw_expressions is not Array:
		return false
	for raw_expression: Variant in raw_expressions as Array:
		if raw_expression is Dictionary and _contains_node_type(raw_expression as Dictionary, node_type):
			return true
	return false




static func expression_count(document: Dictionary) -> int:
	var raw_expressions: Variant = document.get("expressions", [])
	return (raw_expressions as Array).size() if raw_expressions is Array else 0


static func single_expression(document: Dictionary) -> Dictionary:
	var raw_expressions: Variant = document.get("expressions", [])
	if raw_expressions is not Array:
		return {}
	var expressions: Array = raw_expressions as Array
	if expressions.size() != 1 or expressions[0] is not Dictionary:
		return {}
	return (expressions[0] as Dictionary).duplicate(true)


static func all_relations(document: Dictionary) -> bool:
	var raw_expressions: Variant = document.get("expressions", [])
	if raw_expressions is not Array or (raw_expressions as Array).is_empty():
		return false
	for raw_expression: Variant in raw_expressions as Array:
		if raw_expression is not Dictionary or str((raw_expression as Dictionary).get("type", "")) != NODE_RELATION:
			return false
	return true


static func all_relation_conditions(document: Dictionary) -> bool:
	var raw_expressions: Variant = document.get("expressions", [])
	if raw_expressions is not Array or (raw_expressions as Array).is_empty():
		return false
	for raw_expression: Variant in raw_expressions as Array:
		if raw_expression is not Dictionary or not _is_relation_condition(raw_expression as Dictionary):
			return false
	return true


static func all_equations(document: Dictionary) -> bool:
	if not all_relations(document):
		return false
	var expressions: Array = document.get("expressions", []) as Array
	for raw_expression: Variant in expressions:
		if str((raw_expression as Dictionary).get("op", "")) != RELATION_EQ:
			return false
	return true


static func is_single_equation(document: Dictionary) -> bool:
	var expression: Dictionary = single_expression(document)
	return str(expression.get("type", "")) == NODE_RELATION and str(expression.get("op", "")) == RELATION_EQ


static func is_single_relation(document: Dictionary) -> bool:
	var expression: Dictionary = single_expression(document)
	return str(expression.get("type", "")) == NODE_RELATION


static func number(value: String) -> Dictionary:
	return {"type": NODE_NUMBER, "value": value}


static func symbol(name: String) -> Dictionary:
	return {"type": NODE_SYMBOL, "name": name}


static func constant(name: String) -> Dictionary:
	return {"type": NODE_CONSTANT, "name": name}


static func add(left: Dictionary, right: Dictionary) -> Dictionary:
	return {"type": NODE_ADD, "args": [left.duplicate(true), right.duplicate(true)]}


static func subtract(left: Dictionary, right: Dictionary) -> Dictionary:
	return add(left, neg(right))


static func multiply(left: Dictionary, right: Dictionary) -> Dictionary:
	return {"type": NODE_MUL, "args": [left.duplicate(true), right.duplicate(true)]}


static func divide(numerator: Dictionary, denominator: Dictionary) -> Dictionary:
	return {"type": NODE_DIV, "numerator": numerator.duplicate(true), "denominator": denominator.duplicate(true)}


static func power(base: Dictionary, exponent: Dictionary) -> Dictionary:
	return {"type": NODE_POW, "base": base.duplicate(true), "exponent": exponent.duplicate(true)}


static func root(radicand: Dictionary, degree: int = 2) -> Dictionary:
	return {"type": NODE_ROOT, "radicand": radicand.duplicate(true), "degree": degree}


static func neg(argument: Dictionary) -> Dictionary:
	return {"type": NODE_NEG, "arg": argument.duplicate(true)}


static func function_call(name: String, argument: Dictionary) -> Dictionary:
	return function_call_args(name, [argument])


static func function_call_args(name: String, arguments: Array[Dictionary]) -> Dictionary:
	var copied: Array[Dictionary] = []
	for argument: Dictionary in arguments:
		copied.append(argument.duplicate(true))
	return {"type": NODE_FUNCTION, "name": name, "args": copied}




static func named_call(name: String, arguments: Array[Dictionary]) -> Dictionary:
	var copied: Array[Dictionary] = []
	for argument: Dictionary in arguments:
		copied.append(argument.duplicate(true))
	return {"type": NODE_CALL, "name": name, "args": copied}

static func relation(op: String, left: Dictionary, right: Dictionary) -> Dictionary:
	return {"type": NODE_RELATION, "op": op, "left": left.duplicate(true), "right": right.duplicate(true)}


static func logic(op: String, arguments: Array[Dictionary]) -> Dictionary:
	var copied: Array[Dictionary] = []
	for argument: Dictionary in arguments:
		copied.append(argument.duplicate(true))
	return {"type": NODE_LOGIC, "op": op, "args": copied}


static func _is_relation_condition(node: Dictionary) -> bool:
	var type_name: String = str(node.get("type", ""))
	if type_name == NODE_RELATION:
		return true
	if type_name != NODE_LOGIC or str(node.get("op", "")) != LOGIC_AND:
		return false
	var raw_args: Variant = node.get("args", [])
	if raw_args is not Array or (raw_args as Array).size() < 2:
		return false
	for raw_arg: Variant in raw_args as Array:
		if raw_arg is not Dictionary or not _is_relation_condition(raw_arg as Dictionary):
			return false
	return true


static func _contains_node_type(node: Dictionary, node_type: String) -> bool:
	if str(node.get("type", "")) == node_type:
		return true
	for key: String in ["arg", "numerator", "denominator", "base", "exponent", "radicand", "left", "right"]:
		var raw_child: Variant = node.get(key)
		if raw_child is Dictionary and _contains_node_type(raw_child as Dictionary, node_type):
			return true
	var raw_args: Variant = node.get("args", [])
	if raw_args is Array:
		for raw_arg: Variant in raw_args as Array:
			if raw_arg is Dictionary and _contains_node_type(raw_arg as Dictionary, node_type):
				return true
	return false


static func _validate_node(node: Dictionary, depth: int, node_budget: Array[int]) -> bool:
	if depth > MAX_DEPTH or node_budget.is_empty() or node_budget[0] <= 0:
		return false
	node_budget[0] -= 1
	var type_name: String = str(node.get("type", ""))
	match type_name:
		NODE_NUMBER:
			var number_value: String = str(node.get("value", ""))
			return not number_value.is_empty() and number_value.length() <= MAX_NUMBER_LENGTH and _is_safe_number(number_value)
		NODE_SYMBOL:
			return _is_safe_symbol(str(node.get("name", "")))
		NODE_CONSTANT:
			return ALLOWED_CONSTANTS.has(str(node.get("name", "")))
		NODE_ADD, NODE_MUL:
			return _validate_args(node.get("args", []), 2, 64, depth, node_budget)
		NODE_DIV:
			return _validate_child(node, "numerator", depth, node_budget) and _validate_child(node, "denominator", depth, node_budget)
		NODE_POW:
			return _validate_child(node, "base", depth, node_budget) and _validate_child(node, "exponent", depth, node_budget)
		NODE_ROOT:
			var raw_degree: Variant = node.get("degree")
			if typeof(raw_degree) != TYPE_INT:
				return false
			var degree: int = int(raw_degree)
			return degree >= MIN_ROOT_DEGREE and degree <= MAX_ROOT_DEGREE and _validate_child(node, "radicand", depth, node_budget)
		NODE_NEG:
			return _validate_child(node, "arg", depth, node_budget)
		NODE_FUNCTION:
			var function_name: String = str(node.get("name", ""))
			if not ALLOWED_FUNCTIONS.has(function_name):
				return false
			var raw_function_args: Variant = node.get("args", [])
			if raw_function_args is not Array:
				return false
			var function_args: Array = raw_function_args as Array
			if not _function_arity_allowed(function_name, function_args.size()):
				return false
			if function_name == "root" and not _legacy_root_args_valid(function_args):
				return false
			for raw_arg: Variant in function_args:
				if raw_arg is not Dictionary or not _validate_node(raw_arg as Dictionary, depth + 1, node_budget):
					return false
			return true
		NODE_CALL:
			var call_name: String = str(node.get("name", ""))
			if not _is_safe_call_name(call_name):
				return false
			return _validate_args(node.get("args", []), 1, 4, depth, node_budget)
		NODE_RELATION:
			return ALLOWED_RELATIONS.has(str(node.get("op", ""))) and _validate_child(node, "left", depth, node_budget) and _validate_child(node, "right", depth, node_budget)
		NODE_LOGIC:
			if not ALLOWED_LOGIC.has(str(node.get("op", ""))):
				return false
			return _validate_args(node.get("args", []), 2, MAX_FUNCTION_ARGS, depth, node_budget)
	return false


static func _legacy_root_args_valid(args: Array) -> bool:
	if args.size() != 2 or args[1] is not Dictionary:
		return false
	var degree_node: Dictionary = args[1] as Dictionary
	if str(degree_node.get("type", "")) != NODE_NUMBER:
		return false
	var degree_text: String = str(degree_node.get("value", ""))
	if not degree_text.is_valid_int():
		return false
	var degree: int = int(degree_text)
	return degree >= MIN_ROOT_DEGREE and degree <= MAX_ROOT_DEGREE


static func _validate_args(raw_args: Variant, minimum: int, maximum: int, depth: int, node_budget: Array[int]) -> bool:
	if raw_args is not Array:
		return false
	var args: Array = raw_args as Array
	if args.size() < minimum or args.size() > maximum:
		return false
	for raw_arg: Variant in args:
		if raw_arg is not Dictionary or not _validate_node(raw_arg as Dictionary, depth + 1, node_budget):
			return false
	return true


static func _function_arity_allowed(name: String, count: int) -> bool:
	match name:
		"log":
			return count == 1 or count == 2
		"binomial", "root":
			return count == 2
		"min", "max":
			return count >= 2 and count <= MAX_FUNCTION_ARGS
		_:
			return count == 1


static func _validate_child(node: Dictionary, key: String, depth: int, node_budget: Array[int]) -> bool:
	var raw_child: Variant = node.get(key)
	return raw_child is Dictionary and _validate_node(raw_child as Dictionary, depth + 1, node_budget)


static func _collect_symbols(node: Dictionary, unique: Dictionary) -> void:
	var type_name: String = str(node.get("type", ""))
	if type_name == NODE_SYMBOL:
		var name: String = str(node.get("name", ""))
		if _is_safe_symbol(name):
			unique[name] = true
		return
	match type_name:
		NODE_ADD, NODE_MUL, NODE_FUNCTION, NODE_CALL, NODE_LOGIC:
			var raw_args: Variant = node.get("args", [])
			if raw_args is Array:
				for raw_arg: Variant in raw_args as Array:
					if raw_arg is Dictionary:
						_collect_symbols(raw_arg as Dictionary, unique)
		NODE_DIV:
			_collect_child_symbols(node, "numerator", unique)
			_collect_child_symbols(node, "denominator", unique)
		NODE_POW:
			_collect_child_symbols(node, "base", unique)
			_collect_child_symbols(node, "exponent", unique)
		NODE_ROOT:
			_collect_child_symbols(node, "radicand", unique)
		NODE_NEG:
			_collect_child_symbols(node, "arg", unique)
		NODE_RELATION:
			_collect_child_symbols(node, "left", unique)
			_collect_child_symbols(node, "right", unique)


static func _collect_child_symbols(node: Dictionary, key: String, unique: Dictionary) -> void:
	var raw_child: Variant = node.get(key)
	if raw_child is Dictionary:
		_collect_symbols(raw_child as Dictionary, unique)


static func _is_safe_call_name(name: String) -> bool:
	if not _is_safe_symbol(name):
		return false
	var lower: String = name.to_lower()
	return lower in ["f", "g", "h"]


static func _is_safe_symbol(name: String) -> bool:
	if name.is_empty() or name.length() > MAX_SYMBOL_LENGTH:
		return false
	for index: int in range(name.length()):
		var ch: String = name.substr(index, 1).to_lower()
		if not "abcdefghijklmnopqrstuvwxyz_0123456789".contains(ch):
			return false
	return not _is_digit(name.substr(0, 1))


static func _is_safe_number(value: String) -> bool:
	if value.is_empty():
		return false
	var dot_seen: bool = false
	var digit_seen: bool = false
	for index: int in range(value.length()):
		var ch: String = value.substr(index, 1)
		if _is_digit(ch):
			digit_seen = true
			continue
		if ch == "." and not dot_seen:
			dot_seen = true
			continue
		return false
	return digit_seen


static func _is_digit(ch: String) -> bool:
	return ch.length() == 1 and "0123456789".contains(ch)
