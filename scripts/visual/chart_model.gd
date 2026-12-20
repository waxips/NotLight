# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightChartModel
extends RefCounted

const KINDS: Array[String] = ["bar","horizontal","line","area","pie","donut","scatter","radar","stack","histogram","box","heatmap"]
const PALETTE: Array[String] = ["237f52ff","527b9eff","b48b2fff","a37591ff","648f8dff","a66b52ff","7881abff","81945aff"]
const MAX_ROWS: int = 120
const MAX_SERIES: int = 8
const MAX_HEX: int = 16000

static func example() -> Dictionary:
	return {"version":1,"kind":"bar","title":"","x_label":"","y_label":"","labels":["A","B","C","D","E"],"series":[{"name":"A","color":PALETTE[0],"values":[24,42,36,65,58]},{"name":"B","color":PALETTE[1],"values":[18,31,45,38,64]}],"grid":true,"legend":true,"values":false,"bins":8,"slice_colors":PALETTE.duplicate()}

static func normalize(source: Dictionary) -> Dictionary:
	if source.get("version",1) != 1: return {}
	var kind: String = str(source.get("kind","bar"))
	if kind not in KINDS: return {}
	var labels: Variant = source.get("labels",[])
	var series: Variant = source.get("series",[])
	if not labels is Array or not series is Array: return {}
	if labels.is_empty() or labels.size()>MAX_ROWS or series.is_empty() or series.size()>MAX_SERIES: return {}
	var clean_labels: Array[String] = []
	for label: Variant in labels:
		if not label is String: return {}
		clean_labels.append(label.left(64).replace("\n"," ").replace("\r"," ").replace("\t"," "))
	var clean_series: Array[Dictionary] = []
	for item: Variant in series:
		if not item is Dictionary or not item.get("values") is Array or item["values"].size()!=labels.size(): return {}
		var numbers: Array[float] = []
		for value: Variant in item["values"]:
			if not (value is float or value is int) or not is_finite(float(value)) or absf(float(value))>1e12: return {}
			numbers.append(float(value))
		clean_series.append({"name":str(item.get("name","")).left(64).replace("\n"," ").replace("\r"," ").replace("\t"," "),"color":Color.from_string(str(item.get("color","")),Color(PALETTE[clean_series.size()])).to_html(true),"values":numbers})
	var slices: Variant = source.get("slice_colors",[])
	if not slices is Array: return {}
	var colors: Array[String] = []
	for i: int in range(8):
		colors.append(Color.from_string(str(slices[i]) if i<slices.size() else PALETTE[i],Color(PALETTE[i])).to_html(true))
	var bins: Variant = source.get("bins",8)
	if not (bins is int or bins is float) or not is_finite(float(bins)): return {}
	return {"version":1,"kind":kind,"title":str(source.get("title","")).left(120),"x_label":str(source.get("x_label","")).left(64),"y_label":str(source.get("y_label","")).left(64),"labels":clean_labels,"series":clean_series,"grid":bool(source.get("grid",true)),"legend":bool(source.get("legend",true)),"values":bool(source.get("values",false)),"bins":int(clampf(float(bins),2,30)),"slice_colors":colors}

static func problem(state: Dictionary) -> String:
	if state.is_empty(): return "chart.invalid"
	var kind: String = state["kind"]
	var series: Array = state["series"]
	if kind in ["pie","donut"] and state["labels"].size()>8: return "chart.pie_count"
	if kind in ["pie","donut","radar"]:
		var total: float = 0.0
		for i: int in range(1 if kind in ["pie","donut"] else series.size()):
			for value: float in series[i]["values"]:
				if value < 0: return "chart.nonnegative"
				total += value
		if total<=0: return "chart.positive"
	if kind == "radar" and state["labels"].size()<3: return "chart.radar_count"
	if kind == "scatter":
		for label: String in state["labels"]:
			if not label.is_valid_float() or not is_finite(label.to_float()) or absf(label.to_float())>1e12: return "chart.numeric_x"
	return ""

static func slice_color(state: Dictionary, index: int) -> Color:
	var colors: Array=state.get("slice_colors",PALETTE)
	return Color.from_string(str(colors[index%8]) if index%8<colors.size() else PALETTE[index%8],Color(PALETTE[index%8]))

static func token(state: Dictionary) -> String:
	var clean: Dictionary = normalize(state)
	if not problem(clean).is_empty(): return ""
	var hex: String = JSON.stringify(clean).to_utf8_buffer().hex_encode()
	return "![chart](notlight://chart/"+hex+")" if hex.length()<=MAX_HEX else ""

static func from_token(hex: String) -> Dictionary:
	if hex.is_empty() or hex.length()>MAX_HEX or hex.length()%2!=0: return {}
	for i: int in range(hex.length()):
		if not "0123456789abcdef".contains(hex.substr(i,1)): return {}
	var raw: Variant = NotLightJsonInput.parse(hex.hex_decode().get_string_from_utf8())
	if not raw is Dictionary: return {}
	var clean: Dictionary = normalize(raw)
	return clean if problem(clean).is_empty() else {}

static func tsv(state: Dictionary) -> String:
	var header: PackedStringArray = ["X"]
	for item: Dictionary in state["series"]: header.append(item["name"])
	var lines: PackedStringArray = [_tsv_row(header)]
	for i: int in range(state["labels"].size()):
		var row: PackedStringArray = [state["labels"][i]]
		for item: Dictionary in state["series"]: row.append(str(item["values"][i]))
		lines.append(_tsv_row(row))
	return "\n".join(lines)

static func _tsv_row(row: PackedStringArray) -> String:
	var escaped: PackedStringArray = []
	for cell: String in row:
		escaped.append("\""+cell.replace("\"","\"\"")+"\"" if cell.contains("\"") else cell)
	return "\t".join(escaped)

# Excel/Sheets TSV or simple quoted CSV. Newlines in cells are deliberately unsupported.
static func parse_data(text: String, previous: Dictionary) -> Dictionary:
	if text.length()>65536: return {}
	var rows: Array[PackedStringArray] = []
	var source: String = text.replace("\r\n","\n").replace("\r","\n").trim_prefix("\ufeff").trim_suffix("\n")
	var lines: PackedStringArray = source.split("\n",false)
	if source.strip_edges().begins_with("|"):
		var doc: NotLightRichContent = NotLightRichContent.from_source(source)
		if doc == null or not doc.is_table(): return {}
		var converted: PackedStringArray = []
		for row: PackedStringArray in doc.blocks[0].rows:
			var escaped: PackedStringArray = []
			for cell: String in row: escaped.append("\""+cell.replace("\"","\"\"")+"\"")
			converted.append("\t".join(escaped))
		return parse_data("\n".join(converted),previous)
	if lines.size()<2 or lines.size()>MAX_ROWS+1: return {}
	var delimiter: String = "\t" if lines[0].contains("\t") else (";" if lines[0].contains(";") and not lines[0].contains(",") else ",")
	for line: String in lines:
		var cells: PackedStringArray = []
		var cell: String = ""
		var quoted: bool = false
		var i: int = 0
		while i<line.length():
			var ch: String = line.substr(i,1)
			if ch=='"' and (quoted or cell.is_empty()):
				if quoted and line.substr(i+1,1)=='"':
					cell+='"'; i+=1
				else: quoted=not quoted
			elif ch==delimiter and not quoted:
				cells.append(cell.strip_edges()); cell=""
			else: cell+=ch
			i+=1
		if quoted: return {}
		cells.append(cell.strip_edges())
		rows.append(cells)
	var count: int = rows[0].size()-1
	if count<1 or count>MAX_SERIES: return {}
	var next: Dictionary = previous.duplicate(true)
	next["labels"] = []
	next["series"] = []
	for j: int in range(count):
		var old: Array = previous.get("series",[])
		var color: String = str(old[j].get("color",PALETTE[j])) if j<old.size() else PALETTE[j]
		next["series"].append({"name":rows[0][j+1],"color":color,"values":[]})
	for i: int in range(1,rows.size()):
		if rows[i].size()!=count+1: return {}
		next["labels"].append(rows[i][0])
		for j: int in range(count):
			var number: String = rows[i][j+1]
			if delimiter!=",": number=number.replace(",",".")
			if not number.is_valid_float(): return {}
			next["series"][j]["values"].append(number.to_float())
	return normalize(next)

static func histogram(samples: Array, bins: int) -> Dictionary:
	var lo: float = float(samples.min())
	var hi: float = float(samples.max())
	if lo==hi:
		var pad: float=maxf(0.5,absf(lo)*0.000001)
		lo-=pad; hi+=pad
	var step: float = (hi-lo)/bins
	var counts: Array[float] = []
	counts.resize(bins); counts.fill(0.0)
	for v: float in samples:
		var idx: int = clampi(floori((v-lo)/step),0,bins-1)
		counts[idx]+=1.0
	var labels: Array[String] = []
	for i: int in range(bins): labels.append("%s–%s" % [number(lo+i*step),number(lo+(i+1)*step)])
	return {"labels":labels,"values":counts}

static func quantile(values: Array, p: float) -> float:
	var sorted: Array = values.duplicate(); sorted.sort()
	var index: float = clampf(p,0,1)*(sorted.size()-1)
	return lerpf(float(sorted[floori(index)]),float(sorted[ceili(index)]),index-floorf(index))

static func number(value: float) -> String:
	if absf(value)>=100000 or (absf(value)>0 and absf(value)<0.001): return str(value)
	return str(snappedf(value,0.001))
