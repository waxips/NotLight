# SPDX-License-Identifier: GPL-3.0-or-later
class_name SchoolMathLatexParser
extends RefCounted

# Conservative LaTeX -> NotLight school-math semantics adapter.
#
# This is deliberately not a general TeX parser. It recognizes the mathematical
# notation routinely produced by NotLight's Formula pipeline / OCR / school-level
# editors, converts that notation into the compact PlainMathParser language, and
# then lets the existing typed parser build Math Contract v1. Unsupported TeX
# remains presentation-only instead of leaking arbitrary strings into SymPy.

const MAX_CANDIDATE_LENGTH: int = PlainMathParser.MAX_CANDIDATE_LENGTH
const MAX_RECURSION_DEPTH: int = 32
const _FUNCTION_COMMANDS: Dictionary = {
	"sin": "sin",
	"cos": "cos",
	"tan": "tan",
	"tg": "tan",
	"cot": "cot",
	"ctg": "cot",
	"sec": "sec",
	"csc": "csc",
	"arcsin": "asin",
	"arccos": "acos",
	"arctan": "atan",
	"arctg": "atan",
	"arccot": "acot",
	"arcctg": "acot",
	"ln": "ln",
	"lg": "lg",
	"log": "log",
	"exp": "exp",
	"sign": "sign",
	"sgn": "sign",
	"min": "min",
	"max": "max",
}
const _SYMBOL_COMMANDS: Dictionary = {
	"pi": "pi",
	"alpha": "alpha",
	"beta": "beta",
	"gamma": "gamma",
	"delta": "delta",
	"theta": "theta",
	"lambda": "lambda",
	"mu": "mu",
	"rho": "rho",
	"sigma": "sigma",
	"phi": "phi",
	"omega": "omega",
}

var _failed: bool = false


static func parse(source: String) -> FormulaTextInterpretation:
	var parser: SchoolMathLatexParser = SchoolMathLatexParser.new()
	return parser._parse_source(source)


func _parse_source(source: String) -> FormulaTextInterpretation:
	var latex: String = LatexClipboardHeuristics.normalized_source(source)
	if latex.is_empty() or latex.length() > MAX_CANDIDATE_LENGTH:
		return FormulaTextInterpretation.rejected(source)
	if _has_unsupported_structure(latex):
		return FormulaTextInterpretation.rejected(source)
	var prepared: String = _prepare_environments(latex)
	var plain: String = _convert_fragment(prepared, 0).strip_edges()
	if _failed or plain.is_empty():
		return FormulaTextInterpretation.rejected(source)
	var semantic: FormulaTextInterpretation = PlainMathParser.parse(plain)
	if not semantic.recognized or not semantic.has_semantic_math():
		return FormulaTextInterpretation.rejected(source)
	return FormulaTextInterpretation.accepted(
		source,
		latex,
		FormulaTextInterpretation.Kind.LATEX,
		semantic.multiline,
		semantic.math
	)


func _has_unsupported_structure(source: String) -> bool:
	# Matrix/table syntax cannot be flattened into a scalar Math Contract document
	# without changing meaning. Keep it presentation-only until matrix nodes exist.
	for environment: String in ["matrix", "smallmatrix", "pmatrix", "bmatrix", "Bmatrix", "vmatrix", "Vmatrix"]:
		if source.contains("\\begin{%s}" % environment):
			return true
	# An array is accepted only when it is explicitly used as the rows of a
	# school-style system. A naked array is a table/matrix and must fail closed.
	if source.contains("\\begin{array}") and not source.contains("\\left\\{"):
		return true
	# `cases` after an existing expression usually denotes a piecewise function,
	# not a system. Math Contract v1 does not have a piecewise node yet.
	var cases_index: int = source.find("\\begin{cases}")
	if cases_index >= 0:
		var prefix: String = source.substr(0, cases_index).replace("\\left\\{", "").strip_edges()
		if not prefix.is_empty():
			return true
	return false


func _prepare_environments(source: String) -> String:
	var text: String = source
	# Normalize absolute-value delimiter commands before the character-level pass so
	# they enter the same bounded abs(...) path as literal |...|.
	text = text.replace("\\lvert", "|").replace("\\rvert", "|").replace("\\vert", "|")
	var has_multiline_environment: bool = false
	for environment: String in ["aligned", "aligned*", "cases", "gathered", "split", "array"]:
		if text.contains("\\begin{%s}" % environment):
			has_multiline_environment = true
			break
	var system_environment: bool = text.contains("\\begin{cases}") or text.contains("\\begin{array}") or (has_multiline_environment and text.contains("\\left\\{"))
	if system_environment:
		# A leading TeX brace is presentation for a system, not a grouping node.
		text = text.replace("\\left\\{", "")
		text = text.replace("\\right.", "")
	text = _strip_row_spacing(text)
	text = _strip_array_environment_markers(text)
	for environment: String in ["aligned", "aligned*", "cases", "gathered", "split"]:
		text = text.replace("\\begin{%s}" % environment, "")
		text = text.replace("\\end{%s}" % environment, "")
	# TeX alignment markers have no semantic role for the school-math document.
	text = text.replace("&", "")
	# A TeX row separator becomes one expression in a Math Contract document.
	text = text.replace("\\\\", "\n")
	return text


func _strip_row_spacing(source: String) -> String:
	# TeX allows presentation-only row spacing: `\\[4pt]`. Keep the semantic row
	# break while discarding the visual spacing annotation.
	var text: String = source
	var marker: String = "\\\\["
	var search_from: int = 0
	while true:
		var marker_index: int = text.find(marker, search_from)
		if marker_index < 0:
			break
		var bracket_index: int = marker_index + 2
		var spacing_group: Dictionary = _read_group(text, bracket_index, "[", "]")
		if spacing_group.is_empty():
			break
		var end_index: int = int(spacing_group.get("end", bracket_index + 1))
		text = text.substr(0, marker_index + 2) + text.substr(end_index)
		search_from = marker_index + 2
	return text


func _strip_array_environment_markers(source: String) -> String:
	var text: String = source
	var marker: String = "\\begin{array}"
	while true:
		var begin_index: int = text.find(marker)
		if begin_index < 0:
			break
		var after_marker: int = begin_index + marker.length()
		var next: int = _skip_spaces(text, after_marker)
		var erase_end: int = after_marker
		if next < text.length() and text.substr(next, 1) == "{":
			var spec: Dictionary = _read_group(text, next, "{", "}")
			if not spec.is_empty():
				erase_end = int(spec.get("end", after_marker))
		text = text.erase(begin_index, erase_end - begin_index)
	text = text.replace("\\end{array}", "")
	return text


func _convert_fragment(source: String, depth: int) -> String:
	if depth > MAX_RECURSION_DEPTH:
		_failed = true
		return ""
	var out: String = ""
	var cursor: int = 0
	while cursor < source.length() and not _failed:
		var ch: String = source.substr(cursor, 1)
		if ch == "\\":
			if _command_name_at(source, cursor) == "overline":
				var repeating_result: Dictionary = _convert_repeating_decimal_suffix(source, cursor, out)
				if repeating_result.is_empty():
					_failed = true
					break
				out = str(repeating_result.get("text", out))
				cursor = int(repeating_result.get("next", cursor + 1))
				continue
			var command_result: Dictionary = _convert_command(source, cursor, depth)
			if command_result.is_empty():
				_failed = true
				break
			out += str(command_result.get("text", ""))
			cursor = int(command_result.get("next", cursor + 1))
			continue
		if ch in ["C", "A"]:
			var combinatorics_result: Dictionary = _convert_combinatorics_notation(source, cursor, depth)
			if not combinatorics_result.is_empty():
				out += str(combinatorics_result.get("text", ""))
				cursor = int(combinatorics_result.get("next", cursor + 1))
				continue
		if ch == "^":
			var exponent_result: Dictionary = _convert_power_suffix(source, cursor, depth)
			if exponent_result.is_empty():
				_failed = true
				break
			out += str(exponent_result.get("text", ""))
			cursor = int(exponent_result.get("next", cursor + 1))
			continue
		if ch == "_":
			var subscript_result: Dictionary = _convert_subscript_suffix(source, cursor, depth)
			if subscript_result.is_empty():
				_failed = true
				break
			out += str(subscript_result.get("text", ""))
			cursor = int(subscript_result.get("next", cursor + 1))
			continue
		if ch == "{":
			var brace_group: Dictionary = _read_group(source, cursor, "{", "}")
			if brace_group.is_empty():
				_failed = true
				break
			out += "(" + _convert_fragment(str(brace_group.get("content", "")), depth + 1) + ")"
			cursor = int(brace_group.get("end", cursor + 1))
			continue
		if ch == "[":
			var square_group: Dictionary = _read_group(source, cursor, "[", "]")
			if square_group.is_empty():
				_failed = true
				break
			out += "(" + _convert_fragment(str(square_group.get("content", "")), depth + 1) + ")"
			cursor = int(square_group.get("end", cursor + 1))
			continue
		if ch == "|":
			var abs_result: Dictionary = _convert_absolute(source, cursor, depth)
			if abs_result.is_empty():
				_failed = true
				break
			out += str(abs_result.get("text", ""))
			cursor = int(abs_result.get("next", cursor + 1))
			continue
		if ch == "°":
			out += "*pi/180"
			cursor += 1
			continue
		if ch == "!":
			# PlainMathParser owns postfix factorial semantics. Keeping it as a token
			# here avoids reconstructing the left operand in this adapter.
			out += "!"
			cursor += 1
			continue
		if ch in ["~"]:
			out += " "
			cursor += 1
			continue
		out += ch
		cursor += 1
	return out


func _convert_command(source: String, slash_index: int, depth: int) -> Dictionary:
	var cursor: int = slash_index + 1
	if cursor >= source.length():
		return {}
	var first: String = source.substr(cursor, 1)
	if not _is_ascii_letter(first):
		match first:
			",", ";", ":", "!":
				return {"text": " ", "next": cursor + 1}
			"%":
				return {"text": "/100", "next": cursor + 1}
			"{":
				return {"text": "(", "next": cursor + 1}
			"}":
				return {"text": ")", "next": cursor + 1}
			"|":
				return {"text": "|", "next": cursor + 1}
			".":
				return {"text": "", "next": cursor + 1}
			_:
				return {}
	var start: int = cursor
	while cursor < source.length() and _is_ascii_letter(source.substr(cursor, 1)):
		cursor += 1
	var command: String = source.substr(start, cursor - start).to_lower()
	match command:
		"left", "right":
			# `\left.` / `\right.` use an invisible delimiter. Consume the dot
			# here so it cannot leak into the mathematical token stream.
			var delimiter_next: int = cursor + 1 if cursor < source.length() and source.substr(cursor, 1) == "." else cursor
			return {"text": "", "next": delimiter_next}
		"cdot", "times", "cdotp", "ast":
			return {"text": "*", "next": cursor}
		"div", "colon":
			return {"text": "/", "next": cursor}
		"land", "wedge":
			return {"text": "∧", "next": cursor}
		"lor", "vee":
			return {"text": "∨", "next": cursor}
		"not":
			var not_next: int = _skip_spaces(source, cursor)
			if not_next < source.length() and source.substr(not_next, 1) == "=":
				return {"text": "!=", "next": not_next + 1}
			return {}
		"le", "leq", "leqslant":
			return {"text": "<=", "next": cursor}
		"ge", "geq", "geqslant":
			return {"text": ">=", "next": cursor}
		"ne", "neq":
			return {"text": "!=", "next": cursor}
		"lvert", "rvert", "vert":
			return {"text": "|", "next": cursor}
		"quad", "qquad", "enspace", "thinspace":
			return {"text": " ", "next": cursor}
		"displaystyle", "textstyle", "scriptstyle", "scriptscriptstyle", "big", "bigl", "bigr", "bigg", "biggl", "biggr":
			return {"text": "", "next": cursor}
		"circ":
			return {"text": "circ", "next": cursor}
		"text":
			# `\\text{...}` is semantic prose/units in school material, not a math
			# identifier wrapper. Math Contract v1 has no units/condition-text node, so
			# fail closed instead of silently turning words into products of symbols.
			return {}
		"mathrm", "mathbf", "mathit", "mathsf", "mathtt", "boldsymbol", "underline", "boxed", "operatorname":
			var wrapped: Dictionary = _read_required_group(source, cursor, "{", "}")
			if wrapped.is_empty():
				return {}
			var raw_content: String = str(wrapped.get("content", ""))
			var wrapped_text: String = _convert_fragment(raw_content, depth + 1)
			var normalized_word: String = _normalize_wrapped_function_name(wrapped_text.strip_edges().to_lower())
			if command == "operatorname":
				if PlainMathParser.FUNCTION_NAMES.has(normalized_word):
					return _convert_function(source, int(wrapped.get("end", cursor)), normalized_word, normalized_word, depth)
				return {}
			# Font wrappers around an actual mathematical fragment preserve semantics.
			# A multi-letter prose/unit token such as \mathrm{cm} is intentionally
			# rejected instead of becoming c*m. Known functions/constants are safe.
			if _is_plain_word(raw_content):
				if PlainMathParser.FUNCTION_NAMES.has(normalized_word):
					return _convert_function(source, int(wrapped.get("end", cursor)), normalized_word, normalized_word, depth)
				if normalized_word in ["pi", "e"]:
					return {"text": normalized_word, "next": int(wrapped.get("end", cursor))}
				if normalized_word.length() == 1:
					return {"text": normalized_word, "next": int(wrapped.get("end", cursor))}
				return {}
			return {"text": wrapped_text, "next": int(wrapped.get("end", cursor))}
		"frac", "dfrac", "tfrac", "cfrac":
			return _convert_fraction(source, cursor, depth)
		"sqrt":
			return _convert_root(source, cursor, depth)
		"binom", "binomial":
			return _convert_binomial(source, cursor, depth)
		"overline":
			# For school arithmetic a finite overline often denotes repeating decimal,
			# which needs dedicated semantics; do not silently reinterpret it.
			return {}
	if _SYMBOL_COMMANDS.has(command):
		return {"text": str(_SYMBOL_COMMANDS[command]), "next": cursor}
	if _FUNCTION_COMMANDS.has(command):
		return _convert_function(source, cursor, command, str(_FUNCTION_COMMANDS[command]), depth)
	return {}


func _normalize_wrapped_function_name(name: String) -> String:
	return {
		"tg": "tan", "ctg": "cot",
		"arcsin": "asin", "arccos": "acos",
		"arctan": "atan", "arctg": "atan",
		"arccot": "acot", "arcctg": "acot",
		"sgn": "sign",
	}.get(name, name) as String


func _convert_fraction(source: String, cursor: int, depth: int) -> Dictionary:
	var numerator: Dictionary = _read_math_argument(source, cursor, depth)
	if numerator.is_empty():
		return {}
	var denominator: Dictionary = _read_math_argument(source, int(numerator.get("next", cursor)), depth)
	if denominator.is_empty():
		return {}
	return {
		"text": "((%s)/(%s))" % [str(numerator.get("text", "")), str(denominator.get("text", ""))],
		"next": int(denominator.get("next", cursor)),
	}


func _convert_root(source: String, cursor: int, depth: int) -> Dictionary:
	var next: int = _skip_spaces(source, cursor)
	var degree: String = ""
	if next < source.length() and source.substr(next, 1) == "[":
		var degree_group: Dictionary = _read_group(source, next, "[", "]")
		if degree_group.is_empty():
			return {}
		degree = _convert_fragment(str(degree_group.get("content", "")), depth + 1).strip_edges()
		if _failed or degree.is_empty():
			return {}
		next = int(degree_group.get("end", next))
	var radicand: Dictionary = _read_math_argument(source, next, depth)
	if radicand.is_empty():
		return {}
	var radicand_text: String = str(radicand.get("text", "")).strip_edges()
	if _failed or radicand_text.is_empty():
		return {}
	var text: String = "sqrt(%s)" % radicand_text if degree.is_empty() else "root(%s;%s)" % [radicand_text, degree]
	return {"text": text, "next": int(radicand.get("next", next))}


func _convert_binomial(source: String, cursor: int, depth: int) -> Dictionary:
	var top: Dictionary = _read_math_argument(source, cursor, depth)
	if top.is_empty():
		return {}
	var bottom: Dictionary = _read_math_argument(source, int(top.get("next", cursor)), depth)
	if bottom.is_empty():
		return {}
	return {
		"text": "binomial(%s;%s)" % [str(top.get("text", "")), str(bottom.get("text", ""))],
		"next": int(bottom.get("next", cursor)),
	}


func _convert_function(source: String, cursor: int, command: String, function_name: String, depth: int) -> Dictionary:
	var next: int = _skip_spaces(source, cursor)
	var log_base: String = ""
	if command == "log" and next < source.length() and source.substr(next, 1) == "_":
		var base_result: Dictionary = _read_suffix_value(source, next + 1, depth)
		if base_result.is_empty():
			return {}
		log_base = str(base_result.get("text", ""))
		next = int(base_result.get("next", next + 1))
	next = _skip_spaces(source, next)
	var function_power: String = ""
	if next < source.length() and source.substr(next, 1) == "^":
		var power_result: Dictionary = _read_suffix_value(source, next + 1, depth)
		if power_result.is_empty():
			return {}
		function_power = str(power_result.get("text", ""))
		next = int(power_result.get("next", next + 1))
		# `\sin^{-1}x` is genuinely ambiguous: some textbooks mean arcsin(x),
		# others mean 1/sin(x). Never choose a meaning silently. Explicit
		# `\arcsin x` and reciprocal notation remain fully supported.
		if function_power.replace("(", "").replace(")", "").strip_edges() == "-1" and function_name in ["sin", "cos", "tan", "cot", "sec", "csc"]:
			return {}
	next = _skip_spaces(source, next)
	var argument_result: Dictionary = _read_function_argument(source, next, depth)
	if argument_result.is_empty():
		return {}
	var argument: String = str(argument_result.get("text", ""))
	var call: String = ""
	if function_name == "lg":
		call = "log(%s;10)" % argument
	elif function_name == "log" and not log_base.is_empty():
		call = "log(%s;%s)" % [argument, log_base]
	else:
		call = "%s(%s)" % [function_name, argument]
	if not function_power.is_empty():
		call = "(%s)^(%s)" % [call, function_power]
	return {"text": call, "next": int(argument_result.get("next", next))}


func _read_function_argument(source: String, cursor: int, depth: int) -> Dictionary:
	var next: int = _skip_spaces(source, cursor)
	if next >= source.length():
		return {}
	var ch: String = source.substr(next, 1)
	if ch == "{":
		var group: Dictionary = _read_group(source, next, "{", "}")
		if group.is_empty():
			return {}
		return {"text": _convert_fragment(str(group.get("content", "")), depth + 1), "next": int(group.get("end", next))}
	if ch == "(":
		var group: Dictionary = _read_group(source, next, "(", ")")
		if group.is_empty():
			return {}
		return {"text": _convert_fragment(str(group.get("content", "")), depth + 1), "next": int(group.get("end", next))}
	# TeX commonly permits \sin x. Consume a single multiplicative school term
	# until a top-level additive/relation delimiter. This accepts \sin 2x while
	# still making \sin x + 1 mean sin(x) + 1.
	var end: int = _find_term_end(source, next)
	if end <= next:
		return {}
	return {"text": _convert_fragment(source.substr(next, end - next), depth + 1).strip_edges(), "next": end}


func _find_term_end(source: String, start: int) -> int:
	var cursor: int = start
	var brace_depth: int = 0
	var paren_depth: int = 0
	while cursor < source.length():
		var ch: String = source.substr(cursor, 1)
		if ch == "{":
			brace_depth += 1
		elif ch == "}":
			brace_depth = maxi(0, brace_depth - 1)
		elif ch == "(":
			paren_depth += 1
		elif ch == ")":
			if paren_depth == 0 and brace_depth == 0:
				break
			paren_depth = maxi(0, paren_depth - 1)
		elif brace_depth == 0 and paren_depth == 0 and ch in ["+", "=", "<", ">", ";", "\n", "*", "/"]:
			break
		elif brace_depth == 0 and paren_depth == 0 and ch == "-" and cursor > start:
			break
		elif brace_depth == 0 and paren_depth == 0 and ch == "\\" and cursor > start:
			var command_name: String = _command_name_at(source, cursor)
			if _FUNCTION_COMMANDS.has(command_name) or command_name in ["operatorname", "cdot", "times", "cdotp", "ast", "div", "colon"]:
				break
		cursor += 1
	return cursor


func _convert_repeating_decimal_suffix(source: String, slash_index: int, converted_prefix: String) -> Dictionary:
	var command_end: int = slash_index + "\\overline".length()
	var digits_group: Dictionary = _read_required_group(source, command_end, "{", "}")
	if digits_group.is_empty():
		return {}
	var repeating_digits: String = str(digits_group.get("content", "")).strip_edges()
	if repeating_digits.is_empty() or repeating_digits.length() > 12:
		return {}
	for index: int in range(repeating_digits.length()):
		if not _is_digit(repeating_digits.substr(index, 1)):
			return {}
	var tail_end: int = converted_prefix.length()
	var tail_start: int = tail_end
	while tail_start > 0:
		var ch: String = converted_prefix.substr(tail_start - 1, 1)
		if _is_digit(ch) or ch in [".", ","]:
			tail_start -= 1
			continue
		break
	var decimal_prefix: String = converted_prefix.substr(tail_start, tail_end - tail_start)
	var separator: String = ""
	if decimal_prefix.contains(","):
		separator = ","
	elif decimal_prefix.contains("."):
		separator = "."
	if separator.is_empty() or decimal_prefix.count(separator) != 1:
		return {}
	var pieces: PackedStringArray = decimal_prefix.split(separator, true, 1)
	if pieces.size() != 2 or pieces[0].is_empty():
		return {}
	var whole: String = pieces[0]
	var non_repeating: String = pieces[1]
	for index: int in range(whole.length()):
		if not _is_digit(whole.substr(index, 1)):
			return {}
	for index: int in range(non_repeating.length()):
		if not _is_digit(non_repeating.substr(index, 1)):
			return {}
	var terms: PackedStringArray = PackedStringArray([whole])
	var decimal_power: int = non_repeating.length()
	if not non_repeating.is_empty():
		terms.append("((%s)/(10^(%d)))" % [non_repeating, decimal_power])
	var repeat_power: int = repeating_digits.length()
	var scale: String = "1" if decimal_power == 0 else "10^(%d)" % decimal_power
	terms.append("((%s)/((%s)*((10^(%d))-1)))" % [repeating_digits, scale, repeat_power])
	var exact_expression: String = "(" + "+".join(terms) + ")"
	return {
		"text": converted_prefix.substr(0, tail_start) + exact_expression,
		"next": int(digits_group.get("end", command_end)),
	}


func _command_name_at(source: String, slash_index: int) -> String:
	if slash_index < 0 or slash_index + 1 >= source.length() or source.substr(slash_index, 1) != "\\":
		return ""
	var cursor: int = slash_index + 1
	var start: int = cursor
	while cursor < source.length() and _is_ascii_letter(source.substr(cursor, 1)):
		cursor += 1
	return source.substr(start, cursor - start).to_lower()


func _convert_combinatorics_notation(source: String, symbol_index: int, depth: int) -> Dictionary:
	if symbol_index < 0 or symbol_index >= source.length():
		return {}
	var notation: String = source.substr(symbol_index, 1)
	if notation not in ["C", "A"]:
		return {}
	var next: int = _skip_spaces(source, symbol_index + 1)
	if next >= source.length() or source.substr(next, 1) != "_":
		return {}
	var lower: Dictionary = _read_suffix_value(source, next + 1, depth)
	if lower.is_empty():
		return {}
	next = _skip_spaces(source, int(lower.get("next", next + 1)))
	if next >= source.length() or source.substr(next, 1) != "^":
		return {}
	var upper: Dictionary = _read_suffix_value(source, next + 1, depth)
	if upper.is_empty():
		return {}
	var n_value: String = str(lower.get("text", "")).strip_edges()
	var k_value: String = str(upper.get("text", "")).strip_edges()
	if n_value.is_empty() or k_value.is_empty():
		return {}
	var converted: String = "binomial(%s;%s)" % [n_value, k_value]
	if notation == "A":
		converted = "((factorial(%s))/(factorial((%s)-(%s))))" % [n_value, n_value, k_value]
	return {"text": converted, "next": int(upper.get("next", next + 1))}


func _convert_power_suffix(source: String, caret_index: int, depth: int) -> Dictionary:
	var value: Dictionary = _read_suffix_value(source, caret_index + 1, depth)
	if value.is_empty():
		return {}
	var raw: String = str(value.get("raw", "")).strip_edges()
	if raw in ["\\circ", "°"]:
		# a^\circ is a degree suffix in school trigonometry, not exponentiation.
		return {"text": "*pi/180", "next": int(value.get("next", caret_index + 1))}
	return {"text": "^(%s)" % str(value.get("text", "")), "next": int(value.get("next", caret_index + 1))}


func _convert_subscript_suffix(source: String, underscore_index: int, depth: int) -> Dictionary:
	var value: Dictionary = _read_suffix_value(source, underscore_index + 1, depth)
	if value.is_empty():
		return {}
	var text: String = str(value.get("text", "")).strip_edges()
	if text.is_empty() or not _is_safe_subscript(text):
		return {}
	return {"text": "_" + text, "next": int(value.get("next", underscore_index + 1))}


func _read_suffix_value(source: String, cursor: int, depth: int) -> Dictionary:
	var next: int = _skip_spaces(source, cursor)
	if next >= source.length():
		return {}
	var ch: String = source.substr(next, 1)
	if ch == "{":
		var group: Dictionary = _read_group(source, next, "{", "}")
		if group.is_empty():
			return {}
		var raw: String = str(group.get("content", ""))
		return {"raw": raw, "text": _convert_fragment(raw, depth + 1), "next": int(group.get("end", next))}
	if ch == "\\":
		var command: Dictionary = _convert_command(source, next, depth + 1)
		if command.is_empty():
			return {}
		return {"raw": source.substr(next, int(command.get("next", next + 1)) - next), "text": str(command.get("text", "")), "next": int(command.get("next", next + 1))}
	var end: int = next + 1
	while end < source.length() and (_is_ascii_letter(source.substr(end, 1)) or _is_digit(source.substr(end, 1))):
		end += 1
	var raw_atom: String = source.substr(next, end - next)
	return {"raw": raw_atom, "text": raw_atom, "next": end}


func _convert_absolute(source: String, bar_index: int, depth: int) -> Dictionary:
	var cursor: int = bar_index + 1
	var brace_depth: int = 0
	var paren_depth: int = 0
	while cursor < source.length():
		var ch: String = source.substr(cursor, 1)
		if ch == "{":
			brace_depth += 1
		elif ch == "}":
			brace_depth = maxi(0, brace_depth - 1)
		elif ch == "(":
			paren_depth += 1
		elif ch == ")":
			paren_depth = maxi(0, paren_depth - 1)
		elif ch == "|" and brace_depth == 0 and paren_depth == 0:
			var inner: String = _convert_fragment(source.substr(bar_index + 1, cursor - bar_index - 1), depth + 1)
			return {"text": "abs(%s)" % inner, "next": cursor + 1}
		cursor += 1
	return {}


func _read_math_argument(source: String, cursor: int, depth: int) -> Dictionary:
	var next: int = _skip_spaces(source, cursor)
	if next >= source.length():
		return {}
	var ch: String = source.substr(next, 1)
	if ch == "{":
		var group: Dictionary = _read_group(source, next, "{", "}")
		if group.is_empty():
			return {}
		return {
			"text": _convert_fragment(str(group.get("content", "")), depth + 1),
			"next": int(group.get("end", next)),
		}
	if ch == "(":
		var parens: Dictionary = _read_group(source, next, "(", ")")
		if parens.is_empty():
			return {}
		return {
			"text": "(" + _convert_fragment(str(parens.get("content", "")), depth + 1) + ")",
			"next": int(parens.get("end", next)),
		}
	if ch == "\\":
		var command: Dictionary = _convert_command(source, next, depth + 1)
		if command.is_empty():
			return {}
		return {"text": str(command.get("text", "")), "next": int(command.get("next", next + 1))}
	# TeX macro arguments may be a single token (`\frac12`, `\sqrt x`). Keep
	# that rule bounded to one alphanumeric/decimal atom; larger expressions need
	# braces and therefore cannot be swallowed accidentally.
	if _is_ascii_letter(ch) or _is_digit(ch) or ch in [".", ","]:
		return {"text": ch, "next": next + 1}
	return {}


func _is_plain_word(source: String) -> bool:
	var text: String = source.strip_edges()
	if text.is_empty():
		return false
	for index: int in range(text.length()):
		if not _is_ascii_letter(text.substr(index, 1)):
			return false
	return true


func _read_required_group(source: String, cursor: int, open: String, close: String) -> Dictionary:
	var next: int = _skip_spaces(source, cursor)
	if next >= source.length() or source.substr(next, 1) != open:
		return {}
	return _read_group(source, next, open, close)


func _read_group(source: String, open_index: int, open: String, close: String) -> Dictionary:
	if open_index < 0 or open_index >= source.length() or source.substr(open_index, 1) != open:
		return {}
	var depth: int = 1
	var cursor: int = open_index + 1
	while cursor < source.length():
		var ch: String = source.substr(cursor, 1)
		if ch == open:
			depth += 1
		elif ch == close:
			depth -= 1
			if depth == 0:
				return {
					"content": source.substr(open_index + 1, cursor - open_index - 1),
					"end": cursor + 1,
				}
		cursor += 1
	return {}


func _skip_spaces(source: String, cursor: int) -> int:
	var next: int = cursor
	while next < source.length() and source.substr(next, 1) in [" ", "\t", "\r"]:
		next += 1
	return next


func _is_safe_subscript(value: String) -> bool:
	if value.is_empty() or value.length() > 12:
		return false
	for index: int in range(value.length()):
		var ch: String = value.substr(index, 1).to_lower()
		if not "abcdefghijklmnopqrstuvwxyz0123456789".contains(ch):
			return false
	return true


func _is_ascii_letter(ch: String) -> bool:
	return ch.length() == 1 and "abcdefghijklmnopqrstuvwxyz".contains(ch.to_lower())


func _is_digit(ch: String) -> bool:
	return ch.length() == 1 and "0123456789".contains(ch)
