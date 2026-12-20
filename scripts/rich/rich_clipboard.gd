# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightRichClipboard
extends RefCounted

# Returns canonical Markdown only on strong evidence. No HTML execution and
# no change to the existing native/image/formula paste precedence.
static func detect(source: String) -> String:
	if source.length() > NotLightRichContent.MAX_SOURCE:
		return ""
	var clean: String = source.strip_edges()
	var doc: NotLightRichContent = NotLightRichContent.from_source(clean)
	if doc != null and doc.has_table():
		return clean
	var tabular: String = _latex_table(clean)
	if not tabular.is_empty():
		return tabular
	if source.contains("\t") and source.contains("\n"):
		var tsv: String = _delimited(source, "\t")
		if not tsv.is_empty():
			return tsv
	# CSV is intentionally explicit via editor import, not guessed from prose.
	var has_prose: bool = false
	var has_math: bool = false
	for piece: Dictionary in NotLightRichMarkup.segments(clean):
		if piece["kind"] == &"formula":
			has_math = true
		elif piece["kind"] == &"text" and not str(piece["content"]).strip_edges().is_empty():
			has_prose = true
	if has_prose and has_math and clean.contains("\n"):
		return clean
	for line: String in clean.split("\n"):
		if line.begins_with("# ") or line.begins_with("## ") or line.begins_with("### "):
			return clean if clean.contains("\n") else ""
	return ""

static func _delimited(source: String, separator: String) -> String:
	if source.length() > NotLightRichContent.MAX_SOURCE:
		return ""
	var rows: Array[PackedStringArray] = []
	var row: PackedStringArray = PackedStringArray()
	var cell: String = ""
	var quoted: bool = false
	var i: int = 0
	var clean: String = source.replace("\r\n", "\n").replace("\r", "\n").trim_suffix("\n")
	while i < clean.length():
		var c: String = clean.substr(i, 1)
		if c == '"' and (quoted or cell.is_empty()):
			if quoted and clean.substr(i + 1, 1) == '"':
				cell += '"'
				i += 2
				continue
			quoted = not quoted
		elif not quoted and c == separator:
			row.append(cell)
			cell = ""
		elif not quoted and c == "\n":
			row.append(cell)
			rows.append(row)
			row = PackedStringArray()
			cell = ""
		else:
			cell += c
		i += 1
	if quoted:
		return ""
	row.append(cell)
	rows.append(row)
	return NotLightRichContent.markdown_table(rows) if rows.size() >= 2 else ""

static func _latex_table(source: String) -> String:
	# Only tabular, not array/matrix (mathematical objects retain their meaning).
	var pattern: RegEx = RegEx.new()
	pattern.compile("(?s)^\\\\begin\\{tabular\\}\\{([lcr| ]+)\\}(.*?)\\\\end\\{tabular\\}$")
	var match_result: RegExMatch = pattern.search(source)
	if match_result == null:
		return ""
	var body: String = match_result.get_string(2).replace("\\hline", "").strip_edges()
	if body.contains("\\multicolumn") or body.contains("\\multirow"):
		return ""
	var rows: Array[PackedStringArray] = []
	var row: PackedStringArray = PackedStringArray()
	var cell: String = ""
	var depth: int = 0
	var math_mode: bool = false
	var i: int = 0
	while i < body.length():
		var c: String = body.substr(i, 1)
		var pair: String = body.substr(i, 2)
		if pair == "\\\\" and depth == 0 and not math_mode:
			row.append(cell.strip_edges())
			rows.append(row)
			row = PackedStringArray()
			cell = ""
			i += 2
			continue
		if c == "\\" and i + 1 < body.length():
			cell += pair
			i += 2
			continue
		if c == "{":
			depth += 1
		elif c == "}":
			depth -= 1
		elif c == "$":
			math_mode = not math_mode
		elif c == "&" and depth == 0 and not math_mode:
			row.append(cell.strip_edges())
			cell = ""
			i += 1
			continue
		cell += c
		i += 1
	if depth != 0 or math_mode:
		return ""
	if not cell.strip_edges().is_empty() or not row.is_empty():
		row.append(cell.strip_edges())
		rows.append(row)
	var alignment: PackedInt32Array = PackedInt32Array()
	for c: String in match_result.get_string(1):
		if c in ["l", "c", "r"]:
			alignment.append(1 if c == "c" else (2 if c == "r" else 0))
	if rows.is_empty() or rows[0].size() != alignment.size():
		return ""
	return NotLightRichContent.markdown_table(rows, alignment)
