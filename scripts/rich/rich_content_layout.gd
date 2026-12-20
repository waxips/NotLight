# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightRichLayout
extends RefCounted

# Immutable logical geometry. Camera transforms do not parse or wrap the source.
# Formula masks arrive independently; their reserved boxes never reflow content.
const WIDTH: float = 640.0
const PADDING: float = 18.0
const MAX_MATH: int = 48
const EXTENT: float = 768.0
const BODY_SIZE: int = 19

class Op extends RefCounted:
	var kind: StringName
	var rect: Rect2
	var text: String = ""
	var flags: int = 0
	var font_size: int = 19
	var role: String = "text"
	var cell_row: int = -1
	var cell_column: int = -1

var extent: Vector2 = Vector2(WIDTH, 180.0)
var ops: Array[Op] = []
# Shared default/mono font resources outlive transient nested layouts and retained
# CanvasItem draw commands. Only the fixed rich-text families/styles are used.
static var _fonts: TextFontRegistry = TextFontRegistry.new()
var _records: Dictionary = {}
var _textures: Dictionary = {}
var _waiting: Dictionary = {}
var _requested: Dictionary = {}
const MAX_IMAGES: int = 24
var _image_ids: PackedStringArray = PackedStringArray()
var _image_textures: Dictionary = {}
var _image_requested: Dictionary = {}
const MAX_GRAPHS: int = 8
var _graph_states: Dictionary = {}
var _graphs: Dictionary = {}
var _geometries: Dictionary = {}
var _charts: Dictionary = {}
var _timelines: Dictionary = {}
var _timeline_plans: Dictionary = {}
var _math_sizes: Dictionary = {}
var _math_scale: float = 1.0
var _service: FormulaRenderService
var _column_widths: PackedFloat32Array
var _row_heights: PackedFloat32Array
var revision: int = 0

func build(doc: NotLightRichContent, logical_width: float = WIDTH) -> void:
	revision += 1
	ops.clear()
	_records.clear()
	_textures.clear()
	_waiting.clear()
	_requested.clear()
	_image_ids.clear()
	_image_textures.clear()
	_image_requested.clear()
	_graph_states.clear()
	_graphs.clear()
	_geometries.clear()
	_charts.clear()
	_timelines.clear()
	_timeline_plans.clear()
	_math_sizes.clear()
	var width: float = clampf(logical_width, 240.0, 3200.0)
	if doc == null:
		extent = Vector2(width, 180.0)
		return
	_column_widths = doc.column_widths
	_row_heights = doc.row_heights
	for block: NotLightRichContent.Block in doc.blocks:
		if block.kind == &"table":
			var minimum: float = 0.0
			for col: int in range(block.rows[0].size()):
				minimum += _column_widths[col] if col < _column_widths.size() and _column_widths[col] > 0.0 else 108.0
			width = maxf(width, minimum + PADDING * 2.0)
	var y: float = PADDING
	for block: NotLightRichContent.Block in doc.blocks:
		if block.kind == &"table":
			y += _table(block, Vector2(PADDING, y), width - PADDING * 2.0) + 10.0
		else:
			y += _flow(NotLightRichMarkup.styled_segments(block.segments), Vector2(PADDING, y), width - PADDING * 2.0) + 8.0
	extent = Vector2(width, maxf(180.0, y + PADDING - 8.0))

func _add(kind: StringName, rect: Rect2, value: String = "", flags: int = 0, font_size: int = BODY_SIZE, role: String = "text") -> void:
	var op: Op = Op.new()
	op.kind = kind
	op.rect = rect
	op.text = value
	op.flags = flags
	op.font_size = font_size
	op.role = role
	ops.append(op)

func _font(flags: int) -> Font:
	return _fonts.get_font(TextBlockStore.DEFAULT_FONT_FAMILY, flags)

func _flow(segments: Array[Dictionary], origin: Vector2, width: float, base_flags: int = 0, alignment: int = 0, in_table: bool = false) -> float:
	var cursor: Vector2 = origin
	var line_height: float = 27.0
	var line_start: int = ops.size()
	var previous_space: bool = false
	for segment: Dictionary in segments:
		var content: String = str(segment["content"])
		if segment["kind"] == &"timeline":
			if cursor.x>origin.x:
				_align_line(line_start,cursor.x-origin.x,width,alignment)
				cursor.y+=line_height
			cursor.x=origin.x
			if not _timelines.has(content) and _timelines.size() < MAX_GRAPHS:
				var normalized: Dictionary = NotLightTimelineModel.from_token(content)
				if not normalized.is_empty():
					normalized["mode"] = "fit"
					_timelines[content] = normalized
					_timeline_plans[content] = NotLightTimelineModel.layout(normalized)
			var extent: Vector2 = _timeline_plans.get(content, {}).get("size", Vector2(560,400))
			var tw: float=minf(width,420.0)
			var th: float=minf(1200.0,tw*extent.y/maxf(1,extent.x))
			_add(&"timeline",Rect2(cursor+Vector2((width-tw)*0.5,3),Vector2(tw,th)),content)
			cursor.y+=th+9.0; line_start=ops.size(); line_height=27.0; previous_space=false
			continue
		if segment["kind"] == &"chart":
			if cursor.x > origin.x:
				_align_line(line_start,cursor.x-origin.x,width,alignment)
				cursor.y += line_height
			cursor.x = origin.x
			var cw: float = minf(width,420.0)
			var ch: float = cw*400.0/560.0
			if _charts.size()<MAX_GRAPHS and not _charts.has(content):
				_charts[content]=NotLightChartModel.from_token(content)
			_add(&"chart",Rect2(cursor+Vector2((width-cw)*0.5,3),Vector2(cw,ch)),content)
			cursor.y += ch+9.0
			line_start=ops.size(); line_height=27.0; previous_space=false
			continue
		if segment["kind"] == &"geometry":
			if cursor.x > origin.x:
				_align_line(line_start, cursor.x - origin.x, width, alignment)
				cursor.y += line_height
			cursor.x = origin.x
			var w: float = minf(width,420.0)
			var h: float = w*400.0/560.0
			if _geometries.size() < MAX_GRAPHS and not _geometries.has(content):
				var state: Dictionary = NotLightGeometryModel.from_token(content)
				if not state.is_empty():
					var points: Dictionary = NotLightGeometryModel.resolve(state)
					_geometries[content] = {"state":state,"points":points,"area":NotLightGeometryRenderer.bounds(state,points)}
			_add(&"geometry",Rect2(cursor+Vector2((width-w)*0.5,3),Vector2(w,h)),content)
			cursor.y += h+9.0
			line_start=ops.size()
			line_height=27.0
			previous_space=false
			continue
		if segment["kind"] == &"graph":
			if cursor.x > origin.x:
				_align_line(line_start, cursor.x - origin.x, width, alignment)
				cursor.y += line_height
			cursor.x = origin.x
			var graph_width: float = minf(width, 420.0)
			var graph_height: float = graph_width * 400.0 / 560.0
			var graph_key: String = ("t:" + content) if in_table else content
			if _graph_states.size() < MAX_GRAPHS and not _graph_states.has(graph_key):
				_graph_states[graph_key] = NotLightVisualObjects.graph_from_token(content, in_table)
			_add(&"graph", Rect2(cursor + Vector2((width - graph_width) * 0.5, 3.0), Vector2(graph_width, graph_height)), graph_key)
			cursor.y += graph_height + 9.0
			line_start = ops.size()
			line_height = 27.0
			previous_space = false
			continue
		if segment["kind"] == &"image":
			if cursor.x > origin.x:
				_align_line(line_start, cursor.x - origin.x, width, alignment)
				cursor.y += line_height
			cursor.x = origin.x
			var image_width: float = minf(width, 240.0)
			var image_height: float = clampf(image_width * 0.72, 36.0, 170.0)
			_add(&"image", Rect2(cursor + Vector2((width - image_width) * 0.5, 3.0), Vector2(image_width, image_height)), content, 0, BODY_SIZE, str(segment.get("alt", "image")))
			if _image_ids.size() < MAX_IMAGES and not _image_ids.has(content):
				_image_ids.append(content)
			cursor.y += image_height + 9.0
			line_start = ops.size()
			line_height = 27.0
			previous_space = false
			continue
		if segment["kind"] == &"formula":
			var inline_math: bool = bool(segment.get("inline", false))
			var em: float = 27.0 if int(segment.get("heading", 0)) == 1 else (23.0 if int(segment.get("heading", 0)) > 0 else float(BODY_SIZE))
			var math_height: float = NotLightRichMathTexture.ink_height(content, em, inline_math)
			var math_width: float = clampf(float(content.length()) * em * 0.56, 12.0, width)
			if not inline_math:
				if cursor.x > origin.x:
					_align_line(line_start, cursor.x - origin.x, width, alignment)
					cursor.y += line_height
				cursor.x = origin.x
				_add(&"math", Rect2(cursor + Vector2(0.0, 4.0), Vector2(width, math_height)), content, int(segment.get("flags", 0)), int(em))
				cursor.y += math_height + 12.0
				line_start = ops.size()
				line_height = 27.0
			else:
				if cursor.x + math_width > origin.x + width and cursor.x > origin.x:
					_align_line(line_start, cursor.x - origin.x, width, alignment)
					cursor = Vector2(origin.x, cursor.y + line_height)
					line_start = ops.size()
					line_height = 27.0
				_add(&"math", Rect2(cursor, Vector2(math_width, math_height)), content, int(segment.get("flags", 0)), int(em))
				cursor.x += math_width + 3.0
				line_height = maxf(line_height, math_height + 4.0)
			if _records.size() < MAX_MATH and not _records.has(content):
				_records[content] = {"source_latex": content, "display_mode": FormulaStore.DISPLAY_BLOCK, "font_scale": 1.0}
			if _records.has(content):
				_math_sizes[content] = maxf(float(_math_sizes.get(content, 0.0)), maxf(math_width, math_height))
			previous_space = false
			continue
		var code: bool = segment["kind"] == &"code"
		var fenced: bool = code and (content.begins_with("```") or content.begins_with("~~~"))
		if fenced:
			if cursor.x > origin.x:
				_align_line(line_start, cursor.x - origin.x, width, alignment)
				cursor.y += line_height
			cursor.x = origin.x
			cursor.y += _code_block(content, cursor, width) + 8.0
			line_start = ops.size()
			line_height = 27.0
			previous_space = false
			continue
		var plain: String = NotLightRichMarkup.code_content(content) if code else content
		var index: int = 0
		while index < plain.length():
			var ch: String = plain.substr(index, 1)
			if ch == "\n":
				_align_line(line_start, cursor.x - origin.x, width, alignment)
				cursor = Vector2(origin.x, cursor.y + (line_height if cursor.x > origin.x else 10.0))
				line_start = ops.size()
				line_height = 27.0
				previous_space = false
				index += 1
				continue
			var flags: int = base_flags | int(segment.get("flags", 0))
			var limit: int = plain.length()
			var heading: int = int(segment.get("heading", 0))
			var font_size: int = (27 if heading == 1 else 23) if heading > 0 else (17 if code else BODY_SIZE)
			var font: Font = _fonts.get_font(TextFontRegistry.FALLBACK_MONO, 0) if code else _font(flags)
			line_height = maxf(line_height, float(font_size) * 1.4)
			if ch in [" ", "\t"]:
				if code or (cursor.x > origin.x and not previous_space):
					cursor.x += font.get_string_size("    " if ch == "\t" else " ", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
				previous_space = true
				index += 1
				continue
			var finish: int = index + 1
			while finish < limit and plain.substr(finish, 1) not in [" ", "\n", "\t"]:
				finish += 1
			var word: String = plain.substr(index, finish - index)
			var word_width: float = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			# Break unusually long unspaced content without silently clipping it.
			while word_width > width and word.length() > 1:
				var length: int = clampi(int(float(word.length()) * width / word_width), 1, word.length() - 1)
				word = word.left(length)
				word_width = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
				finish = index + length
			if cursor.x + word_width > origin.x + width and cursor.x > origin.x:
				_align_line(line_start, cursor.x - origin.x, width, alignment)
				cursor = Vector2(origin.x, cursor.y + line_height)
				line_start = ops.size()
				line_height = 27.0
			line_height = maxf(line_height, float(font_size) * 1.4)
			_add(&"text", Rect2(cursor, Vector2(word_width, float(font_size) * 1.3)), word, flags, font_size, "code" if code else "text")
			cursor.x += word_width
			previous_space = false
			index = finish
	if cursor.x > origin.x:
		_align_line(line_start, cursor.x - origin.x, width, alignment)
		cursor.y += line_height
	return maxf(27.0, cursor.y - origin.y)

func _code_block(raw: String, origin: Vector2, width: float) -> float:
	var content: String = NotLightRichMarkup.code_content(raw).replace("\t", "    ")
	var font: Font = _fonts.get_font(TextFontRegistry.FALLBACK_MONO, 0)
	var font_size: int = 17
	var inner: float = maxf(1.0, width - 20.0)
	var panel_index: int = ops.size()
	_add(&"code_panel", Rect2(origin, Vector2(width, 0.0)))
	var y: float = origin.y + 10.0
	for line: String in content.split("\n", true):
		if line.is_empty():
			y += 24.0
			continue
		var index: int = 0
		while index < line.length():
			var count: int = mini(line.length() - index, maxi(1, int(inner / maxf(1.0, font.get_string_size("M", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x))))
			var fragment: String = line.substr(index, count)
			var measured: float = font.get_string_size(fragment, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			while measured > inner and count > 1:
				count = maxi(1, int(float(count) * inner / measured))
				fragment = line.substr(index, count)
				measured = font.get_string_size(fragment, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			_add(&"text", Rect2(Vector2(origin.x + 10.0, y), Vector2(measured, 24.0)), fragment, 0, font_size, "code_line")
			y += 24.0
			index += count
	ops[panel_index].rect.size.y = y - origin.y + 10.0
	return ops[panel_index].rect.size.y

func _align_line(start: int, occupied: float, width: float, alignment: int) -> void:
	var dx: float = 0.0 if alignment <= 0 else maxf(0.0, width - occupied) * (0.5 if alignment == 1 else 1.0)
	var height: float = 0.0
	for index: int in range(start, ops.size()):
		height = maxf(height, ops[index].rect.size.y)
	for index: int in range(start, ops.size()):
		ops[index].rect.position += Vector2(dx, maxf(0.0, (height - ops[index].rect.size.y) * 0.5))

func _table(block: NotLightRichContent.Block, origin: Vector2, width: float) -> float:
	var columns: int = block.rows[0].size()
	var widths: PackedFloat32Array = PackedFloat32Array()
	widths.resize(columns)
	var fixed: float = 0.0
	var automatic: int = 0
	for col: int in range(columns):
		var requested: float = _column_widths[col] if col < _column_widths.size() else 0.0
		if requested > 0.0:
			widths[col] = requested
			fixed += requested
		else:
			automatic += 1
	for col: int in range(columns):
		if widths[col] <= 0.0:
			widths[col] = maxf(108.0, (width - fixed) / float(maxi(1, automatic)))
	var total: float = 0.0
	for value: float in widths:
		total += value
	var left: float = origin.x + maxf(0.0, (width - total) * 0.5)
	var y: float = origin.y
	for row_index: int in range(block.rows.size()):
		var row: PackedStringArray = block.rows[row_index]
		var row_height: float = maxf(42.0, _row_heights[row_index] if row_index < _row_heights.size() else 0.0)
		var backgrounds: Array[Op] = []
		var x: float = left
		var ranges: Array[Vector2i] = []
		var cell_content_bounds: Array[Rect2] = []
		for col: int in range(columns):
			var cell_width: float = widths[col]
			var pos: Vector2 = Vector2(x, y)
			x += cell_width
			_add(&"cell", Rect2(pos, Vector2(cell_width, 0.0)), "", 0, BODY_SIZE, "accent_soft" if row_index == 0 and block.header else ("surface_alt" if row_index % 2 == 0 else "surface"))
			ops[-1].cell_row = row_index
			ops[-1].cell_column = col
			backgrounds.append(ops[-1])
			var flags: int = TextBlockStore.FONT_STYLE_BOLD if row_index == 0 and block.header else 0
			var align: int = block.alignment[col] if col < block.alignment.size() else -1
			var pieces: Array[Dictionary] = NotLightRichMarkup.styled_segments(NotLightRichMarkup.cell_segments(row[col]))
			var only_math: bool = pieces.size() == 1 and pieces[0]["kind"] == &"formula"
			if only_math:
				align = 1
			elif align < 0:
				align = 0
			var start: int = ops.size()
			var height: float = _flow(pieces, pos + Vector2(10.0, 8.0), cell_width - 20.0, flags, align, true)
			ranges.append(Vector2i(start, ops.size()))
			# A flow reserves line leading and block spacing; center its actual
			# painted boxes, not the invisible trailing line space.
			var content_bounds: Rect2 = Rect2(pos + Vector2(10.0, 8.0), Vector2.ZERO)
			for index: int in range(start, ops.size()):
				if index == start:
					content_bounds = ops[index].rect
				else:
					content_bounds = content_bounds.merge(ops[index].rect)
			if only_math and ops.size() == start + 1:
				# Use the entire inner cell width, independent of source length,
				# column alignment, and the asynchronous texture's ink size.
				ops[start].rect.position.x = pos.x + 10.0
				ops[start].rect.size.x = cell_width - 20.0
			cell_content_bounds.append(content_bounds)
			row_height = maxf(row_height, height + 16.0)
		for col: int in range(backgrounds.size()):
			backgrounds[col].rect.size.y = row_height
			var dy: float = backgrounds[col].rect.get_center().y - cell_content_bounds[col].get_center().y
			for index: int in range(ranges[col].x, ranges[col].y):
				ops[index].rect.position.y += dy
		y += row_height
	return y - origin.y

func set_math_scale(screen_scale: float) -> void:
	var safe: float = clampf(screen_scale, 0.125, 16.0)
	if safe >= _math_scale * 0.60 and safe <= _math_scale * 1.65:
		return
	_math_scale = clampf(pow(2.0, roundf(log(safe) / log(2.0))), 0.125, 16.0)
	_requested.clear()
	_waiting.clear()

func _math_extent(latex: String) -> float:
	return clampf(float(_math_sizes.get(latex, EXTENT / 2.0)) * _math_scale * 2.0, 160.0, 2048.0)

func has_pending_math() -> bool:
	return not _waiting.is_empty()

# Called on a slow retry cadence, not every frame. Reconcile only orphaned
# requests, and keep deterministic backend errors sticky for the exact key.
func poll_math() -> bool:
	if _service == null or not _service.backend_available():
		return false
	var changed: bool = false
	for raw_key: Variant in _waiting.keys():
		var key: String = str(raw_key)
		var latex: String = str(_waiting[key])
		if not _records.has(latex):
			_waiting.erase(key)
			continue
		var record: Dictionary = _records[latex]
		if _service.get_cached_texture(record, _math_extent(latex)) != null:
			changed = accept_texture(key) or changed
		elif not _service.get_failure_message(key).is_empty():
			_waiting.erase(key)
		elif not _service.is_texture_request_pending(record, _math_extent(latex)):
			_waiting.erase(key)
			_requested.erase(latex)
			changed = true
	return changed

func prepare_math(service: FormulaRenderService, budget: int = 8) -> int:
	if budget <= 0: return 0
	var graph_issued: int = 0
	for encoded: String in _graph_states:
		if _graphs.has(encoded): continue
		var graph: NotLightFunctionGraph = NotLightFunctionGraph.new()
		graph.build(_graph_states[encoded])
		_graphs[encoded] = graph
		if bool(_graph_states[encoded].get("show_formula", true)) and not graph.latex.is_empty() and _records.size() < MAX_MATH and not _records.has(graph.latex):
			_records[graph.latex] = {"source_latex": graph.latex, "display_mode": FormulaStore.DISPLAY_BLOCK, "font_scale": 1.0}
			_math_sizes[graph.latex] = 220.0
		graph_issued += 1
		revision += 1
		if graph_issued >= mini(2, budget): break
	if service == null or not service.backend_available(): return graph_issued
	if graph_issued >= budget: return graph_issued
	if _service != service:
		_service = service
		_requested.clear()
		_waiting.clear()
		_textures.clear()
	var issued: int = 0
	for raw: Variant in _records:
		var latex: String = str(raw)
		if _requested.has(latex):
			continue
		var record: Dictionary = _records[latex]
		var key: String = service.cache_key_for_record(record, _math_extent(latex))
		if key.is_empty():
			_requested[latex] = true
			continue
		if not service.get_failure_message(key).is_empty():
			_requested[latex] = true
			continue
		_requested[latex] = true
		var texture: Texture2D = service.request_texture(record, _math_extent(latex))
		if texture != null:
			_textures[latex] = NotLightRichMathTexture.compact(texture)
			revision += 1
		else:
			_waiting[key] = latex
		issued += 1
		if issued >= budget - graph_issued:
			break
	return issued + graph_issued

func has_unrequested_math(service: FormulaRenderService) -> bool:
	return _graphs.size() < _graph_states.size() or (service != null and service.backend_available() and _requested.size() < _records.size())

func accept_texture(key: String) -> bool:
	if _service == null or not _waiting.has(key):
		return false
	var latex: String = str(_waiting[key])
	_waiting.erase(key)
	var texture: Texture2D = _service.get_cached_texture(_records[latex], _math_extent(latex))
	if texture != null:
		_textures[latex] = NotLightRichMathTexture.compact(texture)
		revision += 1
		return true
	return false

func reset_pending() -> void:
	_requested.clear()
	_waiting.clear()

func draw_on(canvas: CanvasItem, bounds: Rect2, visible_area: Rect2 = Rect2(), preview: bool = false) -> void:
	if bounds.size.x < 3.0 or bounds.size.y < 3.0:
		return
	var fill: Color = NotLightTheme.semantic_color("surface")
	var border: Color = NotLightTheme.semantic_color("border_strong")
	if preview:
		fill = fill.lerp(NotLightTheme.semantic_color("accent_soft"), 0.25)
	NotLightVisualRenderer.rounded_card(canvas, bounds, fill, border, minf(bounds.size.x, bounds.size.y) * 0.028)
	var scale_value: float = minf(bounds.size.x / extent.x, bounds.size.y / extent.y)
	if scale_value < 0.14:
		return
	var content_origin: Vector2 = bounds.position + (bounds.size - extent * scale_value) * 0.5
	for op: Op in ops:
		var rect: Rect2 = Rect2(content_origin + op.rect.position * scale_value, op.rect.size * scale_value)
		if visible_area.has_area() and not rect.intersects(visible_area, true):
			continue
		if op.kind == &"code_panel":
			canvas.draw_rect(rect, NotLightTheme.semantic_color("surface_alt"))
		elif op.kind == &"cell":
			canvas.draw_rect(rect, NotLightTheme.semantic_color(op.role))
			canvas.draw_rect(rect, border, false, maxf(0.5, minf(scale_value, 2.0)))
		elif op.kind == &"timeline":
			NotLightTimelineRenderer.draw(canvas,rect,_timelines.get(op.text,{}),0.0,_timeline_plans.get(op.text,{}))
		elif op.kind == &"chart":
			NotLightChartRenderer.draw(canvas,rect,_charts.get(op.text,{}))
		elif op.kind == &"geometry":
			var geometry: Dictionary = _geometries.get(op.text,{})
			if not geometry.is_empty():
				NotLightGeometryRenderer.draw(canvas,rect,geometry["state"],geometry["points"],geometry["area"])
			else:
				canvas.draw_rect(rect,NotLightTheme.semantic_color("surface_alt"))
				canvas.draw_string(_font(0),rect.position+Vector2(4,minf(rect.size.y,18.0*scale_value)),NotLightL10n.text("geometry.title"),HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,clampi(roundi(14*scale_value),5,100),NotLightTheme.semantic_color("text_muted"))
		elif op.kind == &"graph":
			var graph: NotLightFunctionGraph = _graphs.get(op.text) as NotLightFunctionGraph
			var graph_state: Dictionary = _graph_states.get(op.text, {})
			if graph != null:
				graph.set_embedded_formula_texture(_textures.get(graph.latex) as Texture2D)
				NotLightVisualRenderer.draw_graph(canvas, rect, graph_state, graph)
			else:
				canvas.draw_rect(rect, NotLightTheme.semantic_color("surface_alt"))
				canvas.draw_string(_font(0), rect.position + Vector2(4, minf(rect.size.y, 18.0 * scale_value)), NotLightL10n.text("visual.graph"), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, clampi(roundi(14 * scale_value), 5, 100), NotLightTheme.semantic_color("text_muted"))
		elif op.kind == &"image":
			var image_texture: Texture2D = _image_textures.get(op.text) as Texture2D
			if image_texture != null:
				var image_scale: float = minf(rect.size.x / maxf(1.0, image_texture.get_width()), rect.size.y / maxf(1.0, image_texture.get_height()))
				var image_size: Vector2 = image_texture.get_size() * image_scale
				canvas.draw_texture_rect(image_texture, Rect2(rect.get_center() - image_size * 0.5, image_size), false)
			else:
				canvas.draw_rect(rect, NotLightTheme.semantic_color("surface_alt"))
				canvas.draw_rect(rect, border, false, 1.0)
				canvas.draw_string(_font(0), rect.position + Vector2(5.0, minf(rect.size.y, 20.0 * scale_value)), op.role if not op.role.is_empty() else NotLightL10n.text("rich.image"), HORIZONTAL_ALIGNMENT_LEFT, maxf(1.0, rect.size.x - 10.0), clampi(roundi(14.0 * scale_value), 5, 100), NotLightTheme.semantic_color("text_muted"))
		elif op.kind == &"math":
			if (op.flags & NotLightRichMarkup.STYLE_HIGHLIGHT) != 0:
				canvas.draw_rect(rect, NotLightTheme.semantic_color("accent_soft"))
			var texture: Texture2D = _textures.get(op.text) as Texture2D
			if texture != null:
				var fitted: Vector2 = NotLightRichMathTexture.fitted_size(texture, rect.size, float(op.font_size) * scale_value)
				canvas.draw_texture_rect(texture, Rect2(rect.get_center() - fitted * 0.5, fitted), false, NotLightTheme.semantic_color("text"))
			else:
				canvas.draw_string(_font(0), rect.position + Vector2(0, minf(rect.size.y, 19.0 * scale_value)), op.text, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x, clampi(int(16.0 * scale_value), 5, 180), NotLightTheme.semantic_color("text_muted"))
		else:
			# Never force a five-pixel font into a sub-pixel logical word box.
			# At overview zoom this would overlap glyphs into solid dark bands.
			if float(op.font_size) * scale_value < 5.0:
				continue
			var font_size: int = clampi(int(round(float(op.font_size) * scale_value)), 5, 240)
			if op.role == "code" or (op.flags & NotLightRichMarkup.STYLE_HIGHLIGHT) != 0:
				canvas.draw_rect(rect, NotLightTheme.semantic_color("surface_alt" if op.role == "code" else "accent_soft"))
			var draw_font: Font = _fonts.get_font(TextFontRegistry.FALLBACK_MONO, 0) if op.role in ["code", "code_line"] else _font(op.flags)
			canvas.draw_string(draw_font, rect.position + Vector2(0, float(op.font_size) * scale_value), op.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, NotLightTheme.semantic_color("text"))
			if (op.flags & TextBlockStore.FONT_STYLE_STRIKETHROUGH) != 0:
				canvas.draw_line(rect.position + Vector2(0, 12.0 * scale_value), rect.position + Vector2(rect.size.x, 12.0 * scale_value), NotLightTheme.semantic_color("text"), maxf(1.0, scale_value))


func prepare_images(cache: ImageAssetCache, budget: int = 4) -> void:
	if cache == null:
		return
	var count: int = 0
	for id: String in _image_ids:
		if _image_requested.has(id):
			continue
		if not cache.has_request_capacity():
			break
		_image_requested[id] = true
		var texture: Texture2D = cache.request_texture(id, 256.0)
		if texture != null:
			_image_textures[id] = texture
			revision += 1
		count += 1
		if count >= budget:
			break

func has_unrequested_images() -> bool:
	return _image_requested.size() < _image_ids.size()

func accept_image(cache: ImageAssetCache, id: String) -> bool:
	if cache == null or not _image_ids.has(id):
		return false
	var texture: Texture2D = cache.request_texture(id, 256.0)
	if texture == null or _image_textures.get(id) == texture:
		return false
	_image_textures[id] = texture
	revision += 1
	return true
