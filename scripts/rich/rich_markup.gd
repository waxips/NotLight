# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightRichMarkup
extends RefCounted

# One scanner for presentation and export. Code is opaque, and model output
# never becomes raw BBCode, a resource path, or a clickable command.
static func segments(source: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var pattern: RegEx = RegEx.new()
	if pattern.compile("(?s)!\\[timeline\\]\\(notlight://timeline/[0-9a-f]{2,16000}\\)|!\\[chart\\]\\(notlight://chart/[0-9a-f]{2,16000}\\)|!\\[geometry\\]\\(notlight://geometry/[0-9a-f]{2,16000}\\)|!\\[graph\\]\\(notlight://graph/[0-9a-f]{2,4096}\\)|!\\[[^\\]\\n|$`]{0,100}\\]\\(notlight://asset/[A-Za-z0-9_-]{1,80}\\)|```.*?(?:```|$)|~~~.*?(?:~~~|$)|`[^`\\n]*`|(?<!\\\\)\\$\\$(.+?)(?<!\\\\)\\$\\$|\\\\\\[(.+?)\\\\\\]|\\\\\\((.+?)\\\\\\)|(?<![\\\\$])\\$([^$\\n]+?)(?<!\\\\)\\$(?!\\$)|(\\\\begin\\{(aligned|align\\*?|gathered|gather\\*?|equation\\*?|matrix|pmatrix|bmatrix|vmatrix|Vmatrix|cases|split)\\}.*?\\\\end\\{\\6\\})") != OK:
		result.append({"kind": &"text", "content": source})
		return result
	var cursor: int = 0
	for found: RegExMatch in pattern.search_all(source):
		var latex: String = ""
		var group_id: int = 0
		for group: int in range(1, 6):
			if found.get_start(group) >= 0:
				group_id = group
				latex = found.get_string(group).strip_edges()
				break
		var raw: String = found.get_string()
		var code: bool = raw.begins_with("`") or raw.begins_with("~~~")
		if raw.begins_with("![timeline](notlight://timeline/"):
			if found.get_start() > cursor: _append_plain_segments(result,source,cursor,found.get_start())
			result.append({"kind": &"timeline", "content":raw.trim_prefix("![timeline](notlight://timeline/").trim_suffix(")"),"raw":raw})
			cursor=found.get_end()
			continue
		if raw.begins_with("![chart](notlight://chart/"):
			if found.get_start() > cursor:
				_append_plain_segments(result, source, cursor, found.get_start())
			result.append({"kind": &"chart", "content": raw.trim_prefix("![chart](notlight://chart/").trim_suffix(")"), "raw": raw})
			cursor = found.get_end()
			continue
		if raw.begins_with("![geometry](notlight://geometry/"):
			if found.get_start() > cursor:
				_append_plain_segments(result, source, cursor, found.get_start())
			result.append({"kind": &"geometry", "content": raw.trim_prefix("![geometry](notlight://geometry/").trim_suffix(")"), "raw": raw})
			cursor = found.get_end()
			continue
		if raw.begins_with("![graph](notlight://graph/"):
			if found.get_start() > cursor:
				_append_plain_segments(result, source, cursor, found.get_start())
			var encoded: String = raw.trim_prefix("![graph](notlight://graph/").trim_suffix(")")
			result.append({"kind": &"graph", "content": encoded, "raw": raw})
			cursor = found.get_end()
			continue
		if raw.begins_with("!["):
			if found.get_start() > cursor:
				_append_plain_segments(result, source, cursor, found.get_start())
			var marker: int = raw.find("](notlight://asset/")
			result.append({"kind": &"image", "content": raw.substr(marker + "](notlight://asset/".length()).trim_suffix(")"), "alt": raw.substr(2, marker - 2), "raw": raw})
			cursor = found.get_end()
			continue
		if not code and (latex.is_empty() or latex.length() > 1800):
			continue
		# A closing dollar immediately followed by a digit can be the next price.
		if group_id == 4 and raw.substr(1, 1).is_valid_int() and source.substr(found.get_end(), 1).is_valid_int() and not looks_like_math(latex):
			continue
		if found.get_start() > cursor:
			_append_plain_segments(result, source, cursor, found.get_start())
		if code:
			var fenced_math: String = _fenced_math(raw)
			if fenced_math.is_empty():
				result.append({"kind": &"code", "content": raw})
			else:
				result.append({"kind": &"formula", "content": fenced_math, "inline": false, "raw": raw})
		else:
			result.append({"kind": &"formula", "content": latex, "inline": group_id in [3, 4], "raw": raw})
		cursor = found.get_end()
	if cursor < source.length():
		_append_plain_segments(result, source, cursor, source.length())
	return result


static func _append_plain_segments(result: Array[Dictionary], source: String, start: int, finish: int) -> void:
	# Only infer math from complete standalone lines, never from a prose
	# fragment adjacent to an explicitly delimited inline expression.
	var chunk: String = source.substr(start, finish - start)
	var lines: PackedStringArray = chunk.split("\n", true)
	var pending: String = ""
	for index: int in range(lines.size()):
		var line: String = lines[index]
		var full_start: bool = index > 0 or start == 0 or source.substr(start - 1, 1) == "\n"
		var full_end: bool = index < lines.size() - 1 or finish == source.length() or source.substr(finish, 1) == "\n"
		if full_start and full_end and is_standalone_math(line.strip_edges()):
			if not pending.is_empty():
				result.append({"kind": &"text", "content": pending})
				pending = ""
			result.append({"kind": &"formula", "content": line.strip_edges(), "inline": false, "raw": line})
		else:
			pending += line
		if index < lines.size() - 1:
			pending += "\n"
	if not pending.is_empty():
		result.append({"kind": &"text", "content": pending})


static func is_standalone_math(value: String) -> bool:
	if value.length() < 3 or value.length() > 1800 or value.begins_with("#") or value.begins_with(">") or value.begins_with("- ") or value.begins_with("* ") or value.contains("`") or value.begins_with("**") or value.begins_with("__") or value.begins_with("~~"):
		return false
	# Strong indicators, followed by a conservative alphabet check. Dates,
	# prose, URLs, currencies, headings and programming statements stay text.
	if value.contains(":") or value.contains("$") or value.contains("//") or value.contains(";") or value.contains("=="):
		return false
	var command: RegEx = RegEx.new()
	command.compile("\\\\(?:frac|dfrac|tfrac|sqrt|int|sum|prod|lim|cdot|times|div|pm|mp|leq|geq|neq|approx|sin|cos|tan|log|ln|alpha|beta|gamma|theta|pi|infty|left|right|quad|qquad|mathbf|mathrm|text|overline|vec|partial|nabla|begin|end)\\b")
	var has_command: bool = command.search(value) != null
	var relation: bool = value.contains("=") or value.contains("≈") or value.contains("≤") or value.contains("≥") or value.contains("≠")
	var operator: bool = value.contains("+") or value.contains("-") or value.contains("−") or value.contains("^") or value.contains("*") or value.contains("·") or value.contains("/") or value.contains("²") or value.contains("³") or value.contains("∫") or value.contains("√") or value.contains("×") or value.contains("÷")
	if not has_command and not relation and not operator:
		return false
	var words: RegEx = RegEx.new()
	words.compile("[A-Za-z]{3,}")
	var stripped: String = command.sub(value, "", true)
	for word: RegExMatch in words.search_all(stripped):
		if word.get_string() not in ["sin", "cos", "tan", "cot", "log", "lim", "sqrt", "exp", "max", "min", "det", "mod"]:
			return false
	var valid: RegEx = RegEx.new()
	valid.compile("^[0-9A-Za-zα-ωΑ-Ω\\s+−\\-*/=^_.,(){}\\[\\]|!<>≤≥≠≈·×÷√∫∑∞±∓²³′’✓\\\\]+$")
	if valid.search(stripped) == null:
		return false
	# Numeric slash/plus expressions without equality can be dates or phone
	# numbers. Require an actual relation, TeX command, or a variable.
	var variable: RegEx = RegEx.new()
	variable.compile("[A-Za-zα-ωΑ-Ω]")
	return has_command or relation or variable.search(stripped) != null


static func _fenced_math(raw: String) -> String:
	if not raw.begins_with("```") or not raw.ends_with("```") or raw.length() < 7:
		return ""
	var first_line: int = raw.find("\n")
	if first_line < 0:
		return ""
	var language: String = raw.substr(3, first_line - 3).strip_edges().to_lower()
	var content: String = code_content(raw).strip_edges()
	if language not in ["math", "latex", "tex", ""] or content.is_empty() or content.length() > 1800:
		return ""
	var wrapped: bool = (content.begins_with("$$") and content.ends_with("$$")) or (content.begins_with("\\[") and content.ends_with("\\]"))
	if language.is_empty() and not wrapped and not (content.contains("\\") and is_standalone_math(content)):
		return ""
	if content.begins_with("$$") and content.ends_with("$$"):
		content = content.substr(2, content.length() - 4).strip_edges()
	elif content.begins_with("\\[") and content.ends_with("\\]"):
		content = content.substr(2, content.length() - 4).strip_edges()
	return content


static func looks_like_math(value: String) -> bool:
	if value.contains("\\") or value.contains("^") or value.contains("_") or value.contains("=") or value.contains("+") or value.contains("-") or value.contains("/") or value.contains("*"):
		return true
	var coefficient: RegEx = RegEx.new()
	coefficient.compile("^[0-9]+(?:[.,][0-9]+)?[a-zA-Z]$")
	return coefficient.search(value) != null or value.length() == 1 or value.is_valid_float() or (value.contains("(") and value.contains(")") and value.length() <= 32 and not value.contains(" "))


static func code_content(raw: String) -> String:
	if raw.begins_with("```") or raw.begins_with("~~~"):
		var fence: String = raw.left(3)
		var first_line: int = raw.find("\n")
		if first_line < 0:
			return raw.trim_prefix(fence).trim_suffix(fence)
		return raw.substr(first_line + 1).trim_suffix(fence).trim_suffix("\n")
	return raw.trim_prefix("`").trim_suffix("`")


static func markdown_text(source: String, rich: bool) -> String:
	var lines: PackedStringArray = source.split("\n", true)
	var output: PackedStringArray = PackedStringArray()
	var emphasis: RegEx = RegEx.new()
	emphasis.compile("\\*\\*([^*\\n]+)\\*\\*|__([^_\\n]+)__|(?<!\\*)\\*([^*\\n]+)\\*(?!\\*)|~~([^~\\n]+)~~")
	for raw_line: String in lines:
		var line: String = raw_line
		var clean: String = line.strip_edges()
		var heading: bool = false
		var marker: int = 0
		while marker < mini(6, clean.length()) and clean.substr(marker, 1) == "#":
			marker += 1
		if marker > 0 and clean.substr(marker, 1) == " ":
			line = clean.substr(marker + 1)
			heading = true
		elif clean in ["---", "***", "___"]:
			output.append("" if not rich else "[color=%s]────────────[/color]" % NotLightTheme.semantic_color("border_strong").to_html())
			continue
		elif clean.begins_with("- ") or clean.begins_with("* ") or clean.begins_with("+ "):
			line = "• " + clean.substr(2)
		elif clean.begins_with("> "):
			line = "│ " + clean.substr(2)
		var formatted: String = ""
		var cursor: int = 0
		for found: RegExMatch in emphasis.search_all(line):
			formatted += _literal(line.substr(cursor, found.get_start() - cursor), rich)
			for group: int in range(1, 5):
				if found.get_start(group) < 0:
					continue
				var inner: String = _literal(found.get_string(group), rich)
				var tag: String = "b" if group <= 2 else ("i" if group == 3 else "s")
				formatted += ("[%s]%s[/%s]" % [tag, inner, tag]) if rich and not (heading and tag == "b") else inner
				break
			cursor = found.get_end()
		formatted += _literal(line.substr(cursor), rich)
		if rich and heading:
			formatted = "[font_size=18][b]%s[/b][/font_size]" % formatted
		output.append(formatted)
	return "\n".join(output)


static func _literal(value: String, rich: bool) -> String:
	return NoteInlineMarkup.escape_bbcode(value) if rich else value


static func plain_board_text(source: String) -> String:
	var output: String = ""
	for segment: Dictionary in segments(source):
		var content: String = str(segment["content"])
		match StringName(segment["kind"]):
			&"code":
				output += code_content(content)
			&"formula":
				output += content
			&"image", &"graph", &"geometry", &"chart", &"timeline":
				output += str(segment.get("raw", content))
			_:
				output += markdown_text(content, false)
	return output


# Board objects retain native text styling rather than literal Markdown stars.
# Offsets are Godot character offsets, matching TextBlockStore style runs.
static func board_record(source: String) -> Dictionary:
	var output: String = ""
	var runs: Array[Dictionary] = []
	var emphasis: RegEx = RegEx.new()
	emphasis.compile("\\*\\*([^*\\n]+)\\*\\*|__([^_\\n]+)__|(?<!\\*)\\*([^*\\n]+)\\*(?!\\*)|~~([^~\\n]+)~~")
	for segment: Dictionary in segments(source):
		var content: String = str(segment["content"])
		if segment["kind"] == &"code":
			output += code_content(content)
			continue
		if segment["kind"] == &"formula":
			output += content
			continue
		if segment["kind"] in [&"image", &"graph", &"geometry", &"chart", &"timeline"]:
			output += str(segment.get("raw", content))
			continue
		var lines: PackedStringArray = content.split("\n", true)
		for index: int in range(lines.size()):
			if index > 0:
				output += "\n"
			var line: String = lines[index]
			var clean: String = line.strip_edges()
			var heading: bool = false
			var marker: int = 0
			while marker < mini(6, clean.length()) and clean.substr(marker, 1) == "#":
				marker += 1
			if marker > 0 and clean.substr(marker, 1) == " ":
				line = clean.substr(marker + 1)
				heading = true
			elif clean in ["---", "***", "___"]:
				continue
			elif clean.begins_with("- ") or clean.begins_with("* ") or clean.begins_with("+ "):
				line = "• " + clean.substr(2)
			elif clean.begins_with("> "):
				line = "│ " + clean.substr(2)
			var line_start: int = output.length()
			var cursor: int = 0
			for found: RegExMatch in emphasis.search_all(line):
				output += line.substr(cursor, found.get_start() - cursor)
				for group: int in range(1, 5):
					if found.get_start(group) < 0:
						continue
					var inner: String = found.get_string(group)
					var flags: int = TextBlockStore.FONT_STYLE_BOLD if group <= 2 else (TextBlockStore.FONT_STYLE_ITALIC if group == 3 else TextBlockStore.FONT_STYLE_STRIKETHROUGH)
					if not heading:
						runs.append({"start": output.length(), "length": inner.length(), "flags": flags})
					output += inner
					break
				cursor = found.get_end()
			output += line.substr(cursor)
			if heading and output.length() > line_start:
				runs.append({"start": line_start, "length": output.length() - line_start, "flags": TextBlockStore.FONT_STYLE_BOLD})
	return {"text": output, "style_runs": runs}


# Style the complete logical line, with math/code protected as opaque tokens.
# The raw lexer remains the source of truth for extraction and clipboard roundtrip.
const STYLE_HIGHLIGHT: int = 16
const TOKEN_BASE: int = 0xF0000

static func styled_segments(pieces: Array[Dictionary]) -> Array[Dictionary]:
	var opaque: Array[Dictionary] = []
	var joined: String = ""
	for piece: Dictionary in pieces:
		if piece["kind"] == &"text":
			joined += str(piece["content"])
		else:
			joined += String.chr(TOKEN_BASE + opaque.size())
			opaque.append(piece)
	var result: Array[Dictionary] = []
	var lines: PackedStringArray = joined.split("\n", true)
	var heading_pattern: RegEx = RegEx.new()
	heading_pattern.compile("^(#{1,6})[ \\t]+(.*)$")
	for i: int in range(lines.size()):
		var line: String = lines[i]
		var flags: int = 0
		var heading: int = 0
		var matched: RegExMatch = heading_pattern.search(line)
		if matched != null:
			heading = matched.get_string(1).length()
			flags |= TextBlockStore.FONT_STYLE_BOLD
			line = matched.get_string(2)
		elif line.strip_edges() in ["---", "***", "___"]:
			line = "────────"
		elif line.begins_with("- ") or line.begins_with("* ") or line.begins_with("+ "):
			line = "• " + line.substr(2)
		elif line.begins_with("> "):
			line = "│ " + line.substr(2)
		_append_emphasis(result, line, opaque, flags, heading, 0)
		if i < lines.size() - 1:
			result.append({"kind": &"text", "content": "\n", "flags": 0, "heading": 0, "styled": true})
	return result

static func _append_emphasis(output: Array[Dictionary], line: String, opaque: Array[Dictionary], flags: int, heading: int, depth: int) -> void:
	if depth >= 5:
		_append_style_tokens(output, line, opaque, flags, heading)
		return
	var pattern: RegEx = RegEx.new()
	pattern.compile("(?<!\\\\)(\\*\\*\\*|___|\\*\\*|__|~~|==|\\*|(?<![A-Za-z0-9])_)(.+?)\\1")
	var cursor: int = 0
	for match_result: RegExMatch in pattern.search_all(line):
		_append_style_tokens(output, line.substr(cursor, match_result.get_start() - cursor), opaque, flags, heading)
		var marker: String = match_result.get_string(1)
		var extra: int = TextBlockStore.FONT_STYLE_BOLD if marker in ["**", "__"] else TextBlockStore.FONT_STYLE_ITALIC
		if marker in ["***", "___"]:
			extra = TextBlockStore.FONT_STYLE_BOLD | TextBlockStore.FONT_STYLE_ITALIC
		elif marker == "~~":
			extra = TextBlockStore.FONT_STYLE_STRIKETHROUGH
		elif marker == "==":
			extra = STYLE_HIGHLIGHT
		_append_emphasis(output, match_result.get_string(2), opaque, flags | extra, heading, depth + 1)
		cursor = match_result.get_end()
	_append_style_tokens(output, line.substr(cursor), opaque, flags, heading)

static func _append_style_tokens(output: Array[Dictionary], value: String, opaque: Array[Dictionary], flags: int, heading: int) -> void:
	var start: int = 0
	for i: int in range(value.length()):
		var index: int = value.unicode_at(i) - TOKEN_BASE
		if index < 0 or index >= opaque.size():
			continue
		if i > start:
			output.append({"kind": &"text", "content": value.substr(start, i - start), "flags": flags, "heading": heading, "styled": true})
		var piece: Dictionary = opaque[index].duplicate()
		piece["flags"] = flags
		piece["heading"] = heading
		output.append(piece)
		start = i + 1
	if start < value.length():
		output.append({"kind": &"text", "content": value.substr(start), "flags": flags, "heading": heading, "styled": true})

static func styled_bbcode(value: String, flags: int, heading: int, scale_value: float = 1.0) -> String:
	var text: String = NoteInlineMarkup.escape_bbcode(value)
	if (flags & TextBlockStore.FONT_STYLE_BOLD) != 0:
		text = "[b]%s[/b]" % text
	if (flags & TextBlockStore.FONT_STYLE_ITALIC) != 0:
		text = "[i]%s[/i]" % text
	if (flags & TextBlockStore.FONT_STYLE_STRIKETHROUGH) != 0:
		text = "[s]%s[/s]" % text
	if (flags & STYLE_HIGHLIGHT) != 0:
		text = "[bgcolor=%s]%s[/bgcolor]" % [NotLightTheme.semantic_color("accent_soft").to_html(), text]
	if heading > 0:
		text = "[font_size=%d]%s[/font_size]" % [roundi((22.0 if heading == 1 else 18.0) * scale_value), text]
	return text

# Table-only conservative inference: mathematical function notation and simple
# subscript symbols. Explicit inline code (backticks) opts out of math inference.
static func cell_segments(source: String) -> Array[Dictionary]:
	var clean: String = source.strip_edges()
	var function_pattern: RegEx = RegEx.new()
	function_pattern.compile("^(?:[A-Za-z]\\([A-Za-z0-9]\\)|\\([A-Za-z]\\([A-Za-z0-9]\\)\\)|[A-Za-z]_[A-Za-z0-9]+|\\([A-Za-z]_[A-Za-z0-9]+\\))$")
	if function_pattern.search(clean) != null:
		if clean.begins_with("(") and clean.ends_with(")"):
			clean = clean.substr(1, clean.length() - 2)
		var inferred: Array[Dictionary] = [{"kind": &"formula", "content": clean, "inline": true, "raw": source}]
		return inferred
	return segments(source)
