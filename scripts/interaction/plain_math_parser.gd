# SPDX-License-Identifier: GPL-3.0-or-later
class_name PlainMathParser
extends RefCounted

const MAX_CANDIDATE_LENGTH: int = 12000
const FUNCTION_NAMES: PackedStringArray = [
	"sqrt", "sin", "cos", "tan", "cot", "sec", "csc", "asin", "acos", "atan", "acot",
	"log", "lg", "ln", "exp", "abs", "sign", "factorial", "binomial", "root", "min", "max",
]
const NAMED_CALL_NAMES: PackedStringArray = ["f", "g", "h"]
const FUNCTION_ALIASES: Dictionary = {"tg": "tan", "ctg": "cot", "arctg": "atan", "arcctg": "acot", "sgn": "sign"}
const _SUPERSCRIPT_MAP: Dictionary = {
	"⁰": "0", "¹": "1", "²": "2", "³": "3", "⁴": "4",
	"⁵": "5", "⁶": "6", "⁷": "7", "⁸": "8", "⁹": "9", "⁻": "-",
}
const GREEK_NAMES: Dictionary = {
	"alpha": "\\alpha", "beta": "\\beta", "gamma": "\\gamma", "delta": "\\delta",
	"theta": "\\theta", "lambda": "\\lambda", "mu": "\\mu", "pi": "\\pi",
	"rho": "\\rho", "sigma": "\\sigma", "phi": "\\phi", "omega": "\\omega",
}

var _tokens: Array[PlainMathToken] = []
var _index: int = 0
var _failed: bool = false
var _saw_strong_signal: bool = false


static func parse(source: String) -> FormulaTextInterpretation:
	var parser: PlainMathParser = PlainMathParser.new()
	return parser._parse_source(source)


func _parse_source(source: String) -> FormulaTextInterpretation:
	var text: String = _normalize_plain_surface(source).strip_edges()
	if text.is_empty() or text.length() > MAX_CANDIDATE_LENGTH:
		return FormulaTextInterpretation.rejected(source)
	var raw_lines: PackedStringArray = text.split("\n", false)
	var latex_lines: PackedStringArray = PackedStringArray()
	var expressions: Array[Dictionary] = []
	var any_signal: bool = false
	for raw_line: String in raw_lines:
		var line: String = raw_line.strip_edges()
		if line.is_empty():
			continue
		var parsed: PlainMathNode = _parse_line(line)
		if _failed or parsed == null or parsed.math_node.is_empty():
			return FormulaTextInterpretation.rejected(source)
		latex_lines.append(parsed.latex)
		expressions.append(parsed.math_node)
		any_signal = any_signal or _saw_strong_signal
	if latex_lines.is_empty() or not any_signal:
		return FormulaTextInterpretation.rejected(source)
	var math_document: Dictionary = MathContractV1.make_document(expressions)
	if not MathContractV1.is_valid_document(math_document):
		return FormulaTextInterpretation.rejected(source)
	if latex_lines.size() == 1:
		return FormulaTextInterpretation.accepted(source, latex_lines[0], FormulaTextInterpretation.Kind.PLAIN_MATH, false, math_document)
	var rows: String = " \\\\ ".join(latex_lines)
	return FormulaTextInterpretation.accepted(source, "\\begin{aligned}%s\\end{aligned}" % rows, FormulaTextInterpretation.Kind.PLAIN_MATH, true, math_document)


func _parse_line(line: String) -> PlainMathNode:
	_tokens = _tokenize(line)
	_index = 0
	_failed = _tokens.is_empty()
	_saw_strong_signal = false
	if _failed:
		return null
	var node: PlainMathNode = _parse_logic_or()
	if _failed or node == null or _peek().kind != PlainMathToken.Kind.EOF:
		_failed = true
		return null
	return node


func _tokenize(text: String) -> Array[PlainMathToken]:
	var result: Array[PlainMathToken] = []
	var cursor: int = 0
	while cursor < text.length():
		var ch: String = text.substr(cursor, 1)
		if ch in [" ", "\t", "\r"]:
			cursor += 1
			continue
		if _is_digit(ch) or ((ch == "." or ch == ",") and cursor + 1 < text.length() and _is_digit(text.substr(cursor + 1, 1))):
			var start: int = cursor
			var decimal_seen: bool = false
			while cursor < text.length():
				var number_ch: String = text.substr(cursor, 1)
				if _is_digit(number_ch):
					cursor += 1
					continue
				if (number_ch == "." or number_ch == ",") and not decimal_seen:
					decimal_seen = true
					cursor += 1
					continue
				break
			var number_text: String = text.substr(start, cursor - start).replace(",", ".")
			result.append(PlainMathToken.make(PlainMathToken.Kind.NUMBER, number_text))
			continue
		if _is_letter(ch):
			var ident_start: int = cursor
			while cursor < text.length() and _is_letter(text.substr(cursor, 1)):
				cursor += 1
			var word: String = text.substr(ident_start, cursor - ident_start)
			# Multi-letter uppercase adjacency is far more likely to be a geometry label
			# (AB, ABC) than an intended implicit product. Geometry has no typed Math
			# Contract node yet, so fail closed; users can still write A*B explicitly.
			if word.length() > 1 and word == word.to_upper():
				return []
			var lower_word: String = word.to_lower()
			if FUNCTION_ALIASES.has(lower_word):
				word = str(FUNCTION_ALIASES[lower_word])
				lower_word = word
			# Named functions/constants stay atomic. Ordinary juxtaposed letters are
			# school-style implicit multiplication (xy -> x*y), while indexed symbols
			# such as x_1 / a_n stay one semantic symbol.
			if FUNCTION_NAMES.has(lower_word) or GREEK_NAMES.has(lower_word) or lower_word == "e":
				result.append(PlainMathToken.make(PlainMathToken.Kind.IDENTIFIER, word))
				continue
			if cursor < text.length() and text.substr(cursor, 1) == "_":
				var indexed_end: int = cursor + 1
				while indexed_end < text.length():
					var indexed_ch: String = text.substr(indexed_end, 1)
					if _is_letter(indexed_ch) or _is_digit(indexed_ch):
						indexed_end += 1
						continue
					break
				if indexed_end == cursor + 1:
					return []
				word += text.substr(cursor, indexed_end - cursor)
				cursor = indexed_end
				result.append(PlainMathToken.make(PlainMathToken.Kind.IDENTIFIER, word))
				continue
			if word.length() > 3:
				return []
			for letter_index: int in range(word.length()):
				result.append(PlainMathToken.make(PlainMathToken.Kind.IDENTIFIER, word.substr(letter_index, 1)))
			continue
		if ch in ["√", "∛", "∜"]:
			result.append(PlainMathToken.make(PlainMathToken.Kind.SQRT, ch))
			cursor += 1
			continue
		if cursor + 1 < text.length():
			var pair: String = text.substr(cursor, 2)
			if pair == "<=":
				result.append(PlainMathToken.make(PlainMathToken.Kind.LE, pair)); cursor += 2; continue
			if pair == ">=":
				result.append(PlainMathToken.make(PlainMathToken.Kind.GE, pair)); cursor += 2; continue
			if pair == "!=":
				result.append(PlainMathToken.make(PlainMathToken.Kind.NE, pair)); cursor += 2; continue
			if pair == "&&":
				result.append(PlainMathToken.make(PlainMathToken.Kind.AND, pair)); cursor += 2; continue
			if pair == "||":
				result.append(PlainMathToken.make(PlainMathToken.Kind.OR, pair)); cursor += 2; continue
		match ch:
			"+": result.append(PlainMathToken.make(PlainMathToken.Kind.PLUS, ch))
			"-": result.append(PlainMathToken.make(PlainMathToken.Kind.MINUS, ch))
			"*": result.append(PlainMathToken.make(PlainMathToken.Kind.STAR, ch))
			"/": result.append(PlainMathToken.make(PlainMathToken.Kind.SLASH, ch))
			"^": result.append(PlainMathToken.make(PlainMathToken.Kind.POWER, ch))
			"(": result.append(PlainMathToken.make(PlainMathToken.Kind.LPAREN, ch))
			")": result.append(PlainMathToken.make(PlainMathToken.Kind.RPAREN, ch))
			",": result.append(PlainMathToken.make(PlainMathToken.Kind.COMMA, ch))
			";": result.append(PlainMathToken.make(PlainMathToken.Kind.SEMICOLON, ch))
			"=": result.append(PlainMathToken.make(PlainMathToken.Kind.EQUAL, ch))
			"<": result.append(PlainMathToken.make(PlainMathToken.Kind.LT, ch))
			">": result.append(PlainMathToken.make(PlainMathToken.Kind.GT, ch))
			"!": result.append(PlainMathToken.make(PlainMathToken.Kind.BANG, ch))
			"∧": result.append(PlainMathToken.make(PlainMathToken.Kind.AND, ch))
			"∨": result.append(PlainMathToken.make(PlainMathToken.Kind.OR, ch))
			_:
				return []
		cursor += 1
	result.append(PlainMathToken.make(PlainMathToken.Kind.EOF))
	return result


func _parse_logic_or() -> PlainMathNode:
	var first: PlainMathNode = _parse_logic_and()
	if first == null:
		return null
	var arguments: Array[PlainMathNode] = [first]
	while not _failed and _peek().kind == PlainMathToken.Kind.OR:
		_advance()
		var next_argument: PlainMathNode = _parse_logic_and()
		if next_argument == null:
			return null
		arguments.append(next_argument)
		_saw_strong_signal = true
	if arguments.size() == 1:
		return first
	var math_arguments: Array[Dictionary] = []
	var latex_arguments: PackedStringArray = PackedStringArray()
	for argument: PlainMathNode in arguments:
		math_arguments.append(argument.math_node)
		latex_arguments.append(argument.wrapped_for(PlainMathNode.PREC_COMPARE))
	return PlainMathNode.make(" \\lor ".join(latex_arguments), PlainMathNode.PREC_COMPARE, false, MathContractV1.logic(MathContractV1.LOGIC_OR, math_arguments))


func _parse_logic_and() -> PlainMathNode:
	var first: PlainMathNode = _parse_comparison()
	if first == null:
		return null
	var arguments: Array[PlainMathNode] = [first]
	while not _failed and _peek().kind == PlainMathToken.Kind.AND:
		_advance()
		var next_argument: PlainMathNode = _parse_comparison()
		if next_argument == null:
			return null
		arguments.append(next_argument)
		_saw_strong_signal = true
	if arguments.size() == 1:
		return first
	var math_arguments: Array[Dictionary] = []
	var latex_arguments: PackedStringArray = PackedStringArray()
	for argument: PlainMathNode in arguments:
		math_arguments.append(argument.math_node)
		latex_arguments.append(argument.wrapped_for(PlainMathNode.PREC_COMPARE))
	return PlainMathNode.make(" \\land ".join(latex_arguments), PlainMathNode.PREC_COMPARE, false, MathContractV1.logic(MathContractV1.LOGIC_AND, math_arguments))


func _parse_comparison() -> PlainMathNode:
	var first: PlainMathNode = _parse_sum()
	if first == null:
		return null
	var operands: Array[PlainMathNode] = [first]
	var operators: Array[PlainMathToken] = []
	while not _failed and _peek().kind in [PlainMathToken.Kind.EQUAL, PlainMathToken.Kind.LT, PlainMathToken.Kind.GT, PlainMathToken.Kind.LE, PlainMathToken.Kind.GE, PlainMathToken.Kind.NE]:
		operators.append(_advance())
		var right: PlainMathNode = _parse_sum()
		if right == null:
			return null
		operands.append(right)
		_saw_strong_signal = true
	if operators.is_empty():
		return first

	var relation_nodes: Array[Dictionary] = []
	var latex_parts: PackedStringArray = PackedStringArray([operands[0].wrapped_for(PlainMathNode.PREC_COMPARE)])
	for index: int in range(operators.size()):
		var operator: PlainMathToken = operators[index]
		var symbol_text: String = {PlainMathToken.Kind.EQUAL: "=", PlainMathToken.Kind.LT: "<", PlainMathToken.Kind.GT: ">", PlainMathToken.Kind.LE: "\\le", PlainMathToken.Kind.GE: "\\ge", PlainMathToken.Kind.NE: "\\ne"}.get(operator.kind, "=") as String
		var relation_op: String = {PlainMathToken.Kind.EQUAL: MathContractV1.RELATION_EQ, PlainMathToken.Kind.LT: MathContractV1.RELATION_LT, PlainMathToken.Kind.GT: MathContractV1.RELATION_GT, PlainMathToken.Kind.LE: MathContractV1.RELATION_LE, PlainMathToken.Kind.GE: MathContractV1.RELATION_GE, PlainMathToken.Kind.NE: MathContractV1.RELATION_NE}.get(operator.kind, MathContractV1.RELATION_EQ) as String
		var left_operand: PlainMathNode = operands[index]
		var right_operand: PlainMathNode = operands[index + 1]
		relation_nodes.append(MathContractV1.relation(relation_op, left_operand.math_node, right_operand.math_node))
		latex_parts.append(symbol_text)
		latex_parts.append(right_operand.wrapped_for(PlainMathNode.PREC_COMPARE))

	var semantic_node: Dictionary = relation_nodes[0]
	if relation_nodes.size() > 1:
		# A school-style chain such as 1 < x < 3 is a conjunction of adjacent
		# relations, never a comparison whose left operand is itself a boolean.
		semantic_node = MathContractV1.logic(MathContractV1.LOGIC_AND, relation_nodes)
	return PlainMathNode.make(" ".join(latex_parts), PlainMathNode.PREC_COMPARE, false, semantic_node)


func _parse_sum() -> PlainMathNode:
	var left: PlainMathNode = _parse_product()
	while not _failed and _peek().kind in [PlainMathToken.Kind.PLUS, PlainMathToken.Kind.MINUS]:
		var operator: PlainMathToken = _advance()
		var right: PlainMathNode = _parse_product()
		if right == null:
			return null
		_saw_strong_signal = true
		var symbol_text: String = "+" if operator.kind == PlainMathToken.Kind.PLUS else "-"
		var math_node: Dictionary = MathContractV1.add(left.math_node, right.math_node) if operator.kind == PlainMathToken.Kind.PLUS else MathContractV1.subtract(left.math_node, right.math_node)
		left = PlainMathNode.make("%s %s %s" % [left.wrapped_for(PlainMathNode.PREC_SUM), symbol_text, right.wrapped_for(PlainMathNode.PREC_SUM)], PlainMathNode.PREC_SUM, false, math_node)
	return left


func _parse_product() -> PlainMathNode:
	var left: PlainMathNode = _parse_unary()
	while not _failed:
		var kind: PlainMathToken.Kind = _peek().kind
		if kind == PlainMathToken.Kind.STAR:
			_advance()
			var explicit_right: PlainMathNode = _parse_unary()
			if explicit_right == null:
				return null
			_saw_strong_signal = true
			left = PlainMathNode.make("%s \\cdot %s" % [left.wrapped_for(PlainMathNode.PREC_PRODUCT), explicit_right.wrapped_for(PlainMathNode.PREC_PRODUCT)], PlainMathNode.PREC_PRODUCT, false, MathContractV1.multiply(left.math_node, explicit_right.math_node))
			continue
		if kind == PlainMathToken.Kind.SLASH:
			_advance()
			var denominator: PlainMathNode = _parse_unary()
			if denominator == null:
				return null
			_saw_strong_signal = true
			left = PlainMathNode.make("\\frac{%s}{%s}" % [left.latex, denominator.latex], PlainMathNode.PREC_ATOM, false, MathContractV1.divide(left.math_node, denominator.math_node))
			continue
		if _begins_primary(kind):
			var implicit_right: PlainMathNode = _parse_unary()
			if implicit_right == null:
				return null
			if left.numeric_atom and implicit_right.numeric_atom:
				_failed = true
				return null
			_saw_strong_signal = true
			left = PlainMathNode.make("%s%s" % [left.wrapped_for(PlainMathNode.PREC_PRODUCT), implicit_right.wrapped_for(PlainMathNode.PREC_PRODUCT)], PlainMathNode.PREC_PRODUCT, false, MathContractV1.multiply(left.math_node, implicit_right.math_node))
			continue
		break
	return left


func _parse_power() -> PlainMathNode:
	var base: PlainMathNode = _parse_postfix()
	if _failed or base == null:
		return base
	if _peek().kind == PlainMathToken.Kind.POWER:
		_advance()
		# Exponents accept unary signs while recursion remains right-associative:
		# -x^2 -> -(x^2), x^-2 -> x^(-2), x^2^3 -> x^(2^3).
		var exponent: PlainMathNode = _parse_unary()
		if exponent == null:
			return null
		_saw_strong_signal = true
		return PlainMathNode.make("%s^{%s}" % [base.wrapped_for(PlainMathNode.PREC_POWER), exponent.latex], PlainMathNode.PREC_POWER, false, MathContractV1.power(base.math_node, exponent.math_node))
	return base


func _parse_postfix() -> PlainMathNode:
	var node: PlainMathNode = _parse_primary()
	if node == null:
		return null
	while not _failed and _peek().kind == PlainMathToken.Kind.BANG:
		_advance()
		_saw_strong_signal = true
		node = PlainMathNode.make("\\left(%s\\right)!" % node.latex, PlainMathNode.PREC_ATOM, false, MathContractV1.function_call("factorial", node.math_node))
	return node


func _parse_unary() -> PlainMathNode:
	if _peek().kind == PlainMathToken.Kind.PLUS:
		_advance()
		return _parse_unary()
	if _peek().kind == PlainMathToken.Kind.MINUS:
		_advance()
		var operand: PlainMathNode = _parse_unary()
		if operand == null:
			return null
		_saw_strong_signal = true
		return PlainMathNode.make("-%s" % operand.wrapped_for(PlainMathNode.PREC_UNARY), PlainMathNode.PREC_UNARY, false, MathContractV1.neg(operand.math_node))
	return _parse_power()


func _parse_primary() -> PlainMathNode:
	var token: PlainMathToken = _peek()
	if token.kind == PlainMathToken.Kind.NUMBER:
		_advance()
		return PlainMathNode.make(token.text, PlainMathNode.PREC_ATOM, true, MathContractV1.number(token.text))
	if token.kind == PlainMathToken.Kind.SQRT:
		_advance()
		var radicand: PlainMathNode = _parse_unary()
		if radicand == null:
			return null
		var degree: int = 2
		if token.text == "∛":
			degree = 3
		elif token.text == "∜":
			degree = 4
		_saw_strong_signal = true
		var root_latex: String = "\\sqrt{%s}" % radicand.latex if degree == 2 else "\\sqrt[%d]{%s}" % [degree, radicand.latex]
		return PlainMathNode.make(root_latex, PlainMathNode.PREC_ATOM, false, MathContractV1.root(radicand.math_node, degree))
	if token.kind == PlainMathToken.Kind.IDENTIFIER:
		_advance()
		var lower: String = token.text.to_lower()
		if FUNCTION_NAMES.has(lower):
			return _parse_named_function(lower)
		if NAMED_CALL_NAMES.has(lower) and _peek().kind == PlainMathToken.Kind.LPAREN:
			return _parse_named_call(token.text)
		if GREEK_NAMES.has(lower):
			var greek_math: Dictionary = MathContractV1.constant("pi") if lower == "pi" else MathContractV1.symbol(lower)
			return PlainMathNode.make(str(GREEK_NAMES[lower]), PlainMathNode.PREC_ATOM, false, greek_math)
		if lower == "e":
			return PlainMathNode.make("e", PlainMathNode.PREC_ATOM, false, MathContractV1.constant("e"))
		if not MathContractV1.is_valid_symbol(token.text):
			_failed = true
			return null
		return PlainMathNode.make(token.text, PlainMathNode.PREC_ATOM, false, MathContractV1.symbol(token.text))
	if token.kind == PlainMathToken.Kind.LPAREN:
		_advance()
		var grouped: PlainMathNode = _parse_logic_or()
		if grouped == null or not _consume(PlainMathToken.Kind.RPAREN):
			return null
		return PlainMathNode.make("\\left(%s\\right)" % grouped.latex, PlainMathNode.PREC_ATOM, false, grouped.math_node)
	_failed = true
	return null


func _parse_named_function(name: String) -> PlainMathNode:
	var arguments: Array[PlainMathNode] = []
	if _peek().kind == PlainMathToken.Kind.LPAREN:
		_advance()
		var first_argument: PlainMathNode = _parse_logic_or()
		if first_argument == null:
			return null
		arguments.append(first_argument)
		# In the Ukrainian/European school context comma is a decimal separator. Use
		# semicolon for multi-argument functions: log(8; 2), binomial(5; 2).
		while _peek().kind == PlainMathToken.Kind.SEMICOLON:
			_advance()
			var next_argument: PlainMathNode = _parse_logic_or()
			if next_argument == null:
				return null
			arguments.append(next_argument)
		if not _consume(PlainMathToken.Kind.RPAREN):
			return null
	else:
		# Textbook notation such as `sin x` is accepted only for single-argument
		# functions. Multi-argument operations stay explicit to avoid guessing.
		if name in ["log", "binomial", "root", "min", "max"]:
			_failed = true
			return null
		var argument: PlainMathNode = _parse_unparenthesized_function_argument()
		if argument == null:
			return null
		arguments.append(argument)
	var math_arguments: Array[Dictionary] = []
	for argument: PlainMathNode in arguments:
		math_arguments.append(argument.math_node)
	var math_node: Dictionary = {}
	if name == "sqrt":
		math_node = MathContractV1.root(math_arguments[0], 2)
	elif name == "root":
		if math_arguments.size() != 2:
			_failed = true
			return null
		var degree_node: Dictionary = math_arguments[1]
		if str(degree_node.get("type", "")) != MathContractV1.NODE_NUMBER:
			_failed = true
			return null
		var degree_text: String = str(degree_node.get("value", ""))
		if not degree_text.is_valid_int():
			_failed = true
			return null
		var degree: int = int(degree_text)
		if degree < 2 or degree > 64:
			_failed = true
			return null
		math_node = MathContractV1.root(math_arguments[0], degree)
	else:
		math_node = MathContractV1.function_call_args(name, math_arguments)
	var probe: Dictionary = MathContractV1.make_document([math_node])
	if not MathContractV1.is_valid_document(probe):
		_failed = true
		return null
	_saw_strong_signal = true
	if name == "sqrt":
		return PlainMathNode.make("\\sqrt{%s}" % arguments[0].latex, PlainMathNode.PREC_ATOM, false, math_node)
	if name == "abs":
		return PlainMathNode.make("\\left|%s\\right|" % arguments[0].latex, PlainMathNode.PREC_ATOM, false, math_node)
	if name == "factorial":
		return PlainMathNode.make("\\left(%s\\right)!" % arguments[0].latex, PlainMathNode.PREC_ATOM, false, math_node)
	if name == "binomial":
		return PlainMathNode.make("\\binom{%s}{%s}" % [arguments[0].latex, arguments[1].latex], PlainMathNode.PREC_ATOM, false, math_node)
	if name == "root":
		return PlainMathNode.make("\\sqrt[%s]{%s}" % [arguments[1].latex, arguments[0].latex], PlainMathNode.PREC_ATOM, false, math_node)
	if name == "log" and arguments.size() == 2:
		return PlainMathNode.make("\\log_{%s}\\left(%s\\right)" % [arguments[1].latex, arguments[0].latex], PlainMathNode.PREC_ATOM, false, math_node)
	if name == "lg":
		return PlainMathNode.make("\\lg\\left(%s\\right)" % arguments[0].latex, PlainMathNode.PREC_ATOM, false, math_node)
	var latex_arguments: PackedStringArray = PackedStringArray()
	for argument: PlainMathNode in arguments:
		latex_arguments.append(argument.latex)
	var command_names: Dictionary = {
		"ln": "\\ln",
		"cot": "\\operatorname{cot}",
		"asin": "\\arcsin",
		"acos": "\\arccos",
		"atan": "\\arctan",
		"acot": "\\operatorname{arccot}",
		"sign": "\\operatorname{sgn}",
		"min": "\\operatorname{min}",
		"max": "\\operatorname{max}",
	}
	var command: String = str(command_names.get(name, "\\%s" % name))
	return PlainMathNode.make("%s\\left(%s\\right)" % [command, "; ".join(latex_arguments)], PlainMathNode.PREC_ATOM, false, math_node)


func _parse_unparenthesized_function_argument() -> PlainMathNode:
	var left: PlainMathNode = _parse_unary()
	if left == null:
		return null
	# `sin 2x` is one school-style argument. Stop before another named function so
	# `sin x cos x` remains sin(x) * cos(x), not sin(x*cos(x)).
	while not _failed and _begins_primary(_peek().kind):
		if _peek().kind == PlainMathToken.Kind.IDENTIFIER and FUNCTION_NAMES.has(_peek().text.to_lower()):
			break
		var right: PlainMathNode = _parse_unary()
		if right == null:
			return null
		if left.numeric_atom and right.numeric_atom:
			_failed = true
			return null
		left = PlainMathNode.make("%s%s" % [left.wrapped_for(PlainMathNode.PREC_PRODUCT), right.wrapped_for(PlainMathNode.PREC_PRODUCT)], PlainMathNode.PREC_PRODUCT, false, MathContractV1.multiply(left.math_node, right.math_node))
	return left


func _parse_named_call(name: String) -> PlainMathNode:
	if not _consume(PlainMathToken.Kind.LPAREN):
		return null
	var arguments: Array[PlainMathNode] = []
	var first_argument: PlainMathNode = _parse_logic_or()
	if first_argument == null:
		return null
	arguments.append(first_argument)
	while _peek().kind == PlainMathToken.Kind.SEMICOLON:
		_advance()
		var next_argument: PlainMathNode = _parse_logic_or()
		if next_argument == null:
			return null
		arguments.append(next_argument)
	if not _consume(PlainMathToken.Kind.RPAREN):
		return null
	var math_arguments: Array[Dictionary] = []
	var latex_arguments: PackedStringArray = PackedStringArray()
	for argument: PlainMathNode in arguments:
		math_arguments.append(argument.math_node)
		latex_arguments.append(argument.latex)
	var math_node: Dictionary = MathContractV1.named_call(name, math_arguments)
	var probe: Dictionary = MathContractV1.make_document([math_node])
	if not MathContractV1.is_valid_document(probe):
		_failed = true
		return null
	_saw_strong_signal = true
	return PlainMathNode.make("%s\\left(%s\\right)" % [name, "; ".join(latex_arguments)], PlainMathNode.PREC_ATOM, false, math_node)


func _consume(kind: PlainMathToken.Kind) -> bool:
	if _peek().kind != kind:
		_failed = true
		return false
	_advance()
	return true


func _peek() -> PlainMathToken:
	if _index < 0 or _index >= _tokens.size():
		return PlainMathToken.make(PlainMathToken.Kind.EOF)
	return _tokens[_index]


func _advance() -> PlainMathToken:
	var token: PlainMathToken = _peek()
	_index = mini(_index + 1, _tokens.size())
	return token


func _begins_primary(kind: PlainMathToken.Kind) -> bool:
	return kind in [PlainMathToken.Kind.NUMBER, PlainMathToken.Kind.IDENTIFIER, PlainMathToken.Kind.LPAREN, PlainMathToken.Kind.SQRT]


static func _normalize_plain_surface(source: String) -> String:
	var normalized: String = _normalize_symbols(source)
	normalized = _normalize_root_glyphs(normalized)
	normalized = _normalize_superscripts(normalized)
	normalized = _normalize_absolute_bars(normalized)
	return normalized


static func _normalize_root_glyphs(source: String) -> String:
	# Common Unicode textbook/clipboard variants. Handle these before generic
	# superscript normalization so `³√x` does not become the invalid `^(3)√x`.
	return source.replace("³√", "∛").replace("⁴√", "∜").replace("²√", "√")


static func _normalize_symbols(source: String) -> String:
	return source.replace("−", "-").replace("–", "-").replace("×", "*").replace("·", "*").replace("÷", "/").replace(":", "/").replace("≤", "<=").replace("≥", ">=").replace("≠", "!=").replace("π", "pi").replace("α", "alpha").replace("β", "beta").replace("γ", "gamma").replace("δ", "delta").replace("θ", "theta").replace("λ", "lambda").replace("μ", "mu").replace("ρ", "rho").replace("σ", "sigma").replace("φ", "phi").replace("ω", "omega").replace("%", "/100")


static func _normalize_superscripts(source: String) -> String:
	var out: String = ""
	var cursor: int = 0
	while cursor < source.length():
		var ch: String = source.substr(cursor, 1)
		if not _SUPERSCRIPT_MAP.has(ch):
			out += ch
			cursor += 1
			continue
		var exponent: String = ""
		while cursor < source.length() and _SUPERSCRIPT_MAP.has(source.substr(cursor, 1)):
			exponent += str(_SUPERSCRIPT_MAP[source.substr(cursor, 1)])
			cursor += 1
		if exponent.is_empty() or exponent == "-":
			return ""
		out += "^(%s)" % exponent
	return out


static func _normalize_absolute_bars(source: String) -> String:
	if not source.contains("|"):
		return source
	var out: String = ""
	var inside_absolute: bool = false
	var cursor: int = 0
	while cursor < source.length():
		var ch: String = source.substr(cursor, 1)
		if ch != "|":
			out += ch
			cursor += 1
			continue
		# Preserve the explicit boolean-OR spelling `||`; tokenization owns that
		# operator. Ambiguous doubled bars such as `||x||` therefore fail closed
		# instead of being guessed as nested absolute values.
		if not inside_absolute and cursor + 1 < source.length() and source.substr(cursor + 1, 1) == "|":
			out += "||"
			cursor += 2
			continue
		if inside_absolute:
			out += ")"
			inside_absolute = false
		else:
			out += "abs("
			inside_absolute = true
		cursor += 1
	return "" if inside_absolute else out


static func _is_digit(ch: String) -> bool:
	return ch.length() == 1 and "0123456789".contains(ch)


static func _is_letter(ch: String) -> bool:
	if ch.length() != 1:
		return false
	var lower: String = ch.to_lower()
	return "abcdefghijklmnopqrstuvwxyz".contains(lower)
