# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightContentPreview
extends Control

# One temporary CanvasItem. It never writes to the model, spatial index or
# history. Cached line layouts and formula masks are prepared on plan changes,
# not on camera movement. Only visible rectangles are drawn.
const FORMULA_EXTENT: float = 768.0
var _board: NativeBoardView
var _plan: NotLightContentPlan
var _spatial: NotLightSpatialContentPlan
var _spatial_viewport: SubViewport
var _image_cache: ImageAssetCache
var _pdf_media: PdfMediaService
var _video_media: VideoMediaService
var _audio_media: AudioMediaService
var _service: FormulaRenderService
var _previous_center: Vector2 = Vector2.INF
var _previous_zoom: float = -1.0
var _lines: Array[PackedStringArray] = []
var _text_layouts: Array[Dictionary] = []
var _fonts: TextFontRegistry = TextFontRegistry.new()
var _rich_layouts: Dictionary = {}
var _records: Dictionary = {}
var _textures: Dictionary = {}
var _waiting: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 280
	set_process(false)


func set_formula_service(service: FormulaRenderService) -> void:
	_disconnect_service()
	_service = service
	if _service != null:
		_service.texture_ready.connect(_on_texture_ready)
		_service.render_failed.connect(_on_render_failed)
		_service.backend_status_changed.connect(_request_textures)


func show_plan(board: NativeBoardView, plan: NotLightContentPlan) -> void:
	_clear_spatial()
	_board = board
	_plan = plan
	_previous_center = Vector2.INF
	_previous_zoom = -1.0
	_lines.clear()
	_text_layouts.clear()
	_rich_layouts.clear()
	_records.clear()
	_textures.clear()
	_waiting.clear()
	visible = plan != null
	set_process(visible)
	if plan != null:
		for item: NotLightContentItem in plan.items:
			if item.kind == &"text":
				var padding: Vector2 = TextLayoutUtils.padding_for_background(item.background)
				var layout: Dictionary = TextLayoutUtils.wrap_text_rich(item.rendered_text, item.bounds.size.x - padding.x * 2.0, TextBlockStore.DEFAULT_FONT_SIZE, [], TextLayoutUtils.DEFAULT_MAXIMUM_LINES, item.style_runs)
				_lines.append(layout.get("lines", PackedStringArray()) as PackedStringArray)
				_text_layouts.append(layout)
			elif item.kind in [&"document", &"table"]:
				var rich_layout: NotLightRichLayout = NotLightRichLayout.new()
				var document: NotLightRichContent = NotLightRichContent.from_source(item.content)
				document.apply_dimensions(item.dimensions)
				rich_layout.build(document)
				rich_layout.prepare_images(_image_cache, NotLightRichLayout.MAX_IMAGES)
				_rich_layouts[item] = rich_layout
				_lines.append(PackedStringArray())
				_text_layouts.append({})
			else:
				_lines.append(PackedStringArray())
				_text_layouts.append({})
				_records[item.content] = {"source_latex": item.content, "display_mode": FormulaStore.DEFAULT_DISPLAY_MODE, "font_scale": FormulaStore.DEFAULT_FONT_SCALE}
		_request_textures()
	queue_redraw()


func _request_textures() -> void:
	if _service == null or _plan == null:
		return
	for rich_layout: NotLightRichLayout in _rich_layouts.values():
		rich_layout.prepare_math(_service, NotLightRichLayout.MAX_MATH)
	for raw_key: Variant in _records:
		var latex: String = str(raw_key)
		if _textures.has(latex):
			continue
		var record: Dictionary = _records[latex]
		var key: String = _service.cache_key_for_record(record, FORMULA_EXTENT)
		if not key.is_empty() and not _service.get_failure_message(key).is_empty():
			continue
		var texture: Texture2D = _service.request_texture(record, FORMULA_EXTENT)
		if texture != null:
			_textures[latex] = texture
		else:
			key = _service.cache_key_for_record(record, FORMULA_EXTENT)
			if not key.is_empty():
				_waiting[key] = latex
	queue_redraw()


func _on_texture_ready(key: String) -> void:
	for rich_layout: NotLightRichLayout in _rich_layouts.values():
		if rich_layout.accept_texture(key):
			queue_redraw()
	if _service == null or not _waiting.has(key):
		return
	var latex: String = str(_waiting[key])
	_waiting.erase(key)
	var texture: Texture2D = _service.get_cached_texture(_records[latex], FORMULA_EXTENT)
	if texture != null:
		_textures[latex] = texture
		queue_redraw()


func _on_render_failed(key: String, _message: String, _detail: String) -> void:
	_waiting.erase(key)


func _process(_delta: float) -> void:
	if _board == null or (_plan == null and _spatial == null) or not is_visible_in_tree():
		return
	if _previous_center != _board.get_view_center_world_position() or not is_equal_approx(_previous_zoom, _board.zoom):
		_previous_center = _board.get_view_center_world_position()
		_previous_zoom = _board.zoom
		queue_redraw()


func _draw() -> void:
	if _spatial != null and _board != null:
		_draw_spatial()
		return
	if _plan == null or _board == null:
		return
	var accent: Color = NotLightTheme.semantic_color("accent").lerp(Color("#8c68ca"), 0.65)
	var ink: Color = NotLightTheme.semantic_color("text")
	var font: Font = get_theme_default_font()
	var visible_area: Rect2 = Rect2(Vector2.ZERO, size).grow(6.0)
	for edge: Vector2i in _plan.links:
		var source: Rect2 = _visual_bounds(_plan.items[edge.x])
		var target: Rect2 = _visual_bounds(_plan.items[edge.y])
		var anchors: Vector2i = NotLightContentPlan.connection_anchors(source, target)
		var start: Vector2 = _board.world_to_screen(ConnectorGeometry.anchor_position(source, anchors.x))
		var finish: Vector2 = _board.world_to_screen(ConnectorGeometry.anchor_position(target, anchors.y))
		# Clip long offscreen edges before generating dashes; at 800% an edge
		# could otherwise generate thousands of unnecessary line fragments.
		# Avoid processing unbounded projected distances. The normal preview
		# still shows short connections; very long ones get a solid line.
		if not Rect2(start, finish - start).abs().grow(4.0).intersects(visible_area):
			continue
		if start.distance_to(finish) < 4000.0:
			draw_dashed_line(start, finish, accent, 1.8, 7.0)
		else:
			draw_line(start, finish, accent, 1.8, true)
		if visible_area.has_point(finish):
			var direction: Vector2 = (finish - start).normalized()
			draw_colored_polygon(PackedVector2Array([finish, finish - direction.rotated(0.45) * 11.0, finish - direction.rotated(-0.45) * 11.0]), accent)
	for index: int in range(_plan.items.size()):
		var item: NotLightContentItem = _plan.items[index]
		var world_bounds: Rect2 = _visual_bounds(item)
		var rect: Rect2 = Rect2(_board.world_to_screen(world_bounds.position), world_bounds.size * _board.zoom)
		if not rect.intersects(visible_area):
			continue
		draw_rect(rect, item.background if item.kind == &"text" and item.background.a > 0.0 else Color(accent, 0.075), true)
		_draw_frame(rect, visible_area, accent)
		if rect.size.x < 18.0 or rect.size.y < 12.0:
			continue
		if item.kind == &"formula":
			var texture: Texture2D = _textures.get(item.content) as Texture2D
			if texture != null:
				var inner: Rect2 = rect.grow(-FormulaStore.frame_inset(world_bounds) * _board.zoom)
				var fit: float = minf(inner.size.x / maxf(1.0, texture.get_width()), inner.size.y / maxf(1.0, texture.get_height()))
				var fitted_size: Vector2 = texture.get_size() * maxf(0.0, fit)
				draw_texture_rect(texture, Rect2(inner.get_center() - fitted_size * 0.5, fitted_size), false, ink)
			else:
				var label_text: String = item.content.replace("\n", " ")
				draw_string(font, rect.position + Vector2(6.0, minf(rect.size.y - 2.0, 20.0)), label_text, HORIZONTAL_ALIGNMENT_LEFT, maxf(1.0, rect.size.x - 12.0), 14, ink)
		elif _rich_layouts.has(item):
			var rich_layout: NotLightRichLayout = _rich_layouts[item]
			rich_layout.draw_on(self, rect, visible_area, true)
			_draw_frame(rect, visible_area, accent)
		else:
			_draw_text_item(index, item, rect, visible_area)
		if rect.size.x >= 90.0 and rect.size.y >= 28.0 and visible_area.has_point(rect.position):
			var caption: String = NotLightL10n.text("rich.preview")
			var caption_width: float = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12).x + 12.0
			var tag_rect: Rect2 = Rect2(rect.position + Vector2(0.0, -20.0), Vector2(caption_width, 18.0))
			draw_rect(tag_rect, NotLightTheme.semantic_color("surface"), true)
			draw_rect(tag_rect, accent, false, 1.0)
			draw_string(font, tag_rect.position + Vector2(6.0, 13.0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, ink)


func _visual_bounds(item: NotLightContentItem) -> Rect2:
	if item.kind == &"formula":
		var texture: Texture2D = _textures.get(item.content) as Texture2D
		if texture != null:
			return FormulaStore.compact_frame(item.bounds, texture.get_size())
	return item.bounds


func _draw_frame(rect: Rect2, visible_area: Rect2, accent: Color) -> void:
	var corners: PackedVector2Array = PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	for index: int in range(4):
		var start: Vector2 = corners[index]
		var finish: Vector2 = corners[(index + 1) % 4]
		if Rect2(start, finish - start).abs().grow(3.0).intersects(visible_area):
			if start.distance_to(finish) < 4000.0:
				draw_dashed_line(start, finish, accent, 1.4, 6.0)
			else:
				draw_line(start, finish, accent, 1.4, true)


func _draw_text_item(index: int, item: NotLightContentItem, rect: Rect2, visible_area: Rect2) -> void:
	var zoom_value: float = _board.zoom
	var font_size: int = clampi(int(round(TextBlockStore.DEFAULT_FONT_SIZE * zoom_value)), 8, 220)
	var line_height: float = TextLayoutUtils.line_height(TextBlockStore.DEFAULT_FONT_SIZE) * zoom_value
	var padding: Vector2 = TextLayoutUtils.padding_for_background(item.background) * zoom_value
	var line_y: float = rect.position.y + padding.y + TextBlockStore.DEFAULT_FONT_SIZE * zoom_value
	var starts: PackedInt32Array = _text_layouts[index].get("starts", PackedInt32Array()) as PackedInt32Array
	for line_index: int in range(_lines[index].size()):
		if line_y > rect.end.y or line_y > visible_area.end.y + line_height:
			break
		if line_y >= visible_area.position.y:
			var line: String = _lines[index][line_index]
			var line_start: int = starts[line_index] if line_index < starts.size() else 0
			_draw_text_spans(item, line, line_start, Vector2(rect.position.x + padding.x, line_y), font_size)
		line_y += line_height


func _draw_text_spans(item: NotLightContentItem, line: String, line_start: int, baseline: Vector2, font_size: int) -> void:
	var cursor: int = 0
	var line_end: int = line_start + line.length()
	var x: float = baseline.x
	for run: Dictionary in item.style_runs:
		var start: int = int(run.get("start", 0))
		var finish: int = start + int(run.get("length", 0))
		if finish <= line_start or start >= line_end:
			continue
		var local_start: int = maxi(cursor, start - line_start)
		var local_end: int = mini(line.length(), finish - line_start)
		if local_start > cursor:
			x += _draw_span(line.substr(cursor, local_start - cursor), Vector2(x, baseline.y), font_size, 0, item.foreground)
		if local_end > local_start:
			x += _draw_span(line.substr(local_start, local_end - local_start), Vector2(x, baseline.y), font_size, int(run.get("flags", 0)), item.foreground)
			cursor = local_end
	if cursor < line.length():
		_draw_span(line.substr(cursor), Vector2(x, baseline.y), font_size, 0, item.foreground)


func _draw_span(content: String, baseline: Vector2, font_size: int, flags: int, ink: Color) -> float:
	var font: Font = _fonts.get_font(TextBlockStore.DEFAULT_FONT_FAMILY, flags)
	var width: float = font.get_string_size(content, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	draw_string(font, baseline, content, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, ink)
	return width


func finalize_measured_bounds(plan: NotLightContentPlan) -> void:
	if plan != _plan:
		return
	for item: NotLightContentItem in plan.items:
		item.bounds = _visual_bounds(item)


func _disconnect_service() -> void:
	if is_instance_valid(_service):
		if _service.texture_ready.is_connected(_on_texture_ready):
			_service.texture_ready.disconnect(_on_texture_ready)
		if _service.render_failed.is_connected(_on_render_failed):
			_service.render_failed.disconnect(_on_render_failed)
		if _service.backend_status_changed.is_connected(_request_textures):
			_service.backend_status_changed.disconnect(_request_textures)


func _exit_tree() -> void:
	_disconnect_service()


func configure_resources(cache: ImageAssetCache, pdf: PdfMediaService, video: VideoMediaService, audio: AudioMediaService) -> void:
	if is_instance_valid(_image_cache) and _image_cache.texture_ready.is_connected(_on_image_ready):
		_image_cache.texture_ready.disconnect(_on_image_ready)
		if _image_cache.texture_failed.is_connected(_on_image_failed):
			_image_cache.texture_failed.disconnect(_on_image_failed)
	_image_cache = cache
	_pdf_media = pdf
	_video_media = video
	_audio_media = audio
	if _image_cache != null:
		_image_cache.texture_ready.connect(_on_image_ready)
		_image_cache.texture_failed.connect(_on_image_failed)

func _on_image_ready(id: String) -> void:
	for rich_layout: NotLightRichLayout in _rich_layouts.values():
		if rich_layout.accept_image(_image_cache, id):
			queue_redraw()
	call_deferred("_continue_images")

func _on_image_failed(_id: String, _message: String) -> void:
	call_deferred("_continue_images")

func _continue_images() -> void:
	if not is_instance_valid(_image_cache):
		return
	for rich_layout: NotLightRichLayout in _rich_layouts.values():
		rich_layout.prepare_images(_image_cache, NotLightRichLayout.MAX_IMAGES)
	queue_redraw()

func show_spatial_plan(board: NativeBoardView, plan: NotLightSpatialContentPlan) -> void:
	if _spatial != plan:
		show_plan(board, null)
		_spatial = plan
		if plan != null and not plan.state.is_empty():
			var local: BoardRuntime = NotLightBoardSpaceContent.load_runtime(plan.state)
			if local != null:
				if plan.child != null:
					local.render_policy = plan.child.render_policy
				_spatial_viewport = SubViewport.new()
				_spatial_viewport.size = Vector2i(640, 380)
				_spatial_viewport.disable_3d = true
				_spatial_viewport.gui_disable_input = true
				_spatial_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
				add_child(_spatial_viewport)
				var view: NativeBoardView = NativeBoardView.new()
				view.theme = theme
				_spatial_viewport.add_child(view)
				view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				view.configure_runtime(local)
				view.configure_formula_render(_service)
				view.configure_image_cache(_image_cache)
				view.configure_pdf_media(_pdf_media)
				view.configure_video_media(_video_media)
				view.configure_audio_media(_audio_media)
				view.set_view_state((plan.state.get("document", {}) as Dictionary).get("view", {}) as Dictionary)
				view.set_spatial_input_suspended(true)
				view.set_external_keyboard_input_owned(true)
	visible = plan != null
	set_process(visible)
	queue_redraw()

func spatial_thumbnail() -> Image:
	if not is_instance_valid(_spatial_viewport) or DisplayServer.get_name() == "headless":
		return null
	return _spatial_viewport.get_texture().get_image()

func _clear_spatial() -> void:
	_spatial = null
	if is_instance_valid(_spatial_viewport):
		_spatial_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_spatial_viewport.queue_free()
	_spatial_viewport = null

func _draw_spatial() -> void:
	var rect: Rect2 = Rect2(_board.world_to_screen(_spatial.bounds.position), _spatial.bounds.size * _board.zoom)
	if not rect.has_area() or not rect.intersects(Rect2(Vector2.ZERO, size)):
		return
	var accent: Color = NotLightTheme.semantic_color("accent").lerp(Color("#8c68ca"), 0.65)
	var font: Font = get_theme_default_font()
	draw_rect(rect, NotLightTheme.semantic_color("surface"))
	var inset: float = maxf(3.0, 8.0 * _board.zoom)
	var header: float = minf(rect.size.y * 0.22, maxf(20.0, 30.0 * _board.zoom))
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, header)), Color(accent, 0.12))
	if rect.size.x > 60.0:
		draw_string(font, rect.position + Vector2(inset, header * 0.7), NotLightL10n.text("spaces.embedded"), HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - inset * 2.0, clampi(roundi(15.0 * _board.zoom), 9, 24), NotLightTheme.semantic_color("text"))
	var body: Rect2 = Rect2(rect.position + Vector2(inset, header + inset), rect.size - Vector2(inset * 2.0, header + inset * 2.0))
	if body.has_area() and is_instance_valid(_spatial_viewport):
		var texture: Texture2D = _spatial_viewport.get_texture()
		var factor: float = minf(body.size.x / 640.0, body.size.y / 380.0)
		var fitted: Vector2 = Vector2(640, 380) * factor
		draw_texture_rect(texture, Rect2(body.get_center() - fitted * 0.5, fitted), false)
	_draw_frame(rect, Rect2(Vector2.ZERO, size), accent)
