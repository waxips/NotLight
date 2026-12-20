# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightAiRichText
extends VBoxContainer

# A bounded presentation consumer of the existing asynchronous formula service.
# No model calls, no direct filesystem access, and no new renderer threads.
const MAX_MATH: int = 24
const EXTENT: float = 768.0
var _service: FormulaRenderService
var _segments: Array[Dictionary] = []
var _records: Dictionary = {}
var _textures: Dictionary = {}
var _waiting: Dictionary = {}
var _rich: bool = false
var _queued: bool = false
var _last_width: int = 0
var _live_label: RichTextLabel
var _reading_scale: float = 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip_contents = true
	add_theme_constant_override("separation", 6)
	resized.connect(_on_resize)


func _new_text(parent: Control = null) -> RichTextLabel:
	var label: RichTextLabel = RichTextLabel.new()
	label.theme_type_variation = &"AiRichText"
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.selection_enabled = true
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_contents = true
	label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	label.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var ancestor: Node = self
	var background: Color = NotLightTheme.semantic_color("surface")
	while ancestor != null:
		if ancestor is Control and (ancestor as Control).theme_type_variation == &"AiUserCard":
			background = NotLightTheme.semantic_color("accent_soft")
			break
		ancestor = ancestor.get_parent()
	NotLightTheme.apply_selection_colors(label, background, NotLightTheme.semantic_color("text"))
	label.add_theme_constant_override("line_separation", 3)
	for key: String in ["normal_font_size", "bold_font_size", "italics_font_size", "bold_italics_font_size", "mono_font_size"]:
		label.add_theme_font_size_override(key, int(round(15.0 * _reading_scale)))
	if parent != null:
		parent.add_child(label)
	else:
		add_child(label)
	return label


func _clear_children() -> void:
	_live_label = null
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()


func configure(source: String, service: FormulaRenderService, formatted: bool) -> void:
	_disconnect_service()
	_live_label = null
	_service = service
	_rich = formatted
	_segments.clear()
	if formatted:
		var document: NotLightRichContent = NotLightRichContent.from_source(source)
		_segments = document.presentation_segments() if document != null else NotLightAiMarkup.segments(source)
	else:
		_segments.append({"kind": &"text", "content": source})
	_records.clear()
	_textures.clear()
	_waiting.clear()
	if _service != null and formatted:
		for segment: Dictionary in _segments:
			if segment["kind"] != &"formula" or _records.size() >= MAX_MATH:
				continue
			var latex: String = str(segment["content"])
			if not _records.has(latex):
				_records[latex] = {"source_latex": latex, "display_mode": FormulaStore.DISPLAY_BLOCK, "font_scale": 1.0}
		if not _records.is_empty():
			_service.texture_ready.connect(_on_texture_ready)
			_service.render_failed.connect(_on_render_failed)
			_service.backend_status_changed.connect(_request_textures)
			_request_textures()
	_render()


func set_live_text(source: String) -> void:
	# Streaming uses literal text; do not launch Typst or reparse Markdown for
	# each SSE update. Finished messages are replaced with a formatted card.
	if not is_instance_valid(_live_label):
		_clear_children()
		_live_label = _new_text()
	_live_label.clear()
	_live_label.add_text(source)


func _request_textures() -> void:
	if _service == null:
		return
	for raw_key: Variant in _records:
		var latex: String = str(raw_key)
		if _textures.has(latex):
			continue
		var record: Dictionary = _records[latex]
		var key: String = _service.cache_key_for_record(record, EXTENT)
		if not key.is_empty() and not _service.get_failure_message(key).is_empty():
			continue
		var texture: Texture2D = _service.request_texture(record, EXTENT)
		if texture != null:
			_textures[latex] = NotLightRichMathTexture.compact(texture)
		else:
			key = _service.cache_key_for_record(record, EXTENT)
			if not key.is_empty():
				_waiting[key] = latex
	_schedule_render()


func _on_texture_ready(key: String) -> void:
	if not _waiting.has(key) or _service == null:
		return
	var latex: String = str(_waiting[key])
	var texture: Texture2D = _service.get_cached_texture(_records[latex], EXTENT)
	_waiting.erase(key)
	if texture != null:
		_textures[latex] = NotLightRichMathTexture.compact(texture)
		_schedule_render()


func _on_render_failed(key: String, _message: String, _detail: String) -> void:
	_waiting.erase(key)
	# Raw LaTeX remains readable and copyable if rendering fails.


func _on_resize() -> void:
	var width: int = maxi(80, int(size.x))
	if absi(width - _last_width) >= 8 and not _textures.is_empty():
		_schedule_render()


func _schedule_render() -> void:
	if _queued or not is_inside_tree():
		return
	_queued = true
	_render.call_deferred()


func _render() -> void:
	_queued = false
	if is_instance_valid(_live_label):
		return
	_last_width = maxi(80, int(size.x))
	_clear_children()
	var label: RichTextLabel = null
	for index: int in range(_segments.size()):
		var segment: Dictionary = _segments[index]
		var content: String = str(segment["content"])
		var kind: StringName = StringName(segment["kind"])
		if kind in [&"image", &"graph"]:
			content = str(segment.get("raw", content))
		if kind == &"code" and (content.begins_with("```") or content.begins_with("~~~")):
			label = null
			_add_code_block(content)
			continue
		if kind == &"table":
			label = null
			_add_table(content)
			continue
		if kind == &"formula" and not bool(segment.get("inline", false)):
			label = null
			_add_display_formula(content, str(segment.get("raw", content)))
			continue
		# Whitespace between display formulas is represented by container spacing,
		# not multiple empty RichTextLabel lines.
		if label == null and kind == &"text" and content.strip_edges().is_empty():
			continue
		if label == null:
			label = _new_text()
		match kind:
			&"formula":
				var texture: Texture2D = _textures.get(content) as Texture2D
				if texture == null:
					label.append_text(NotLightRichMarkup.styled_bbcode(str(segment.get("raw", content)), int(segment.get("flags", 0)), int(segment.get("heading", 0)), _reading_scale))
					continue
				var aspect: float = float(texture.get_width()) / maxf(1.0, float(texture.get_height()))
				var width: float = minf(float(_last_width - 12), maxf(8.0, NotLightRichMathTexture.ink_height(content, 15.0 * _reading_scale, true) * aspect))
				var height: float = width / maxf(0.01, aspect)
				var highlighted: bool = (int(segment.get("flags", 0)) & NotLightRichMarkup.STYLE_HIGHLIGHT) != 0
				if highlighted:
					label.push_bgcolor(NotLightTheme.semantic_color("accent_soft"))
				label.add_image(texture, maxi(1, int(width)), maxi(1, int(height)), NotLightTheme.semantic_color("text"), INLINE_ALIGNMENT_CENTER, Rect2(), null, false, content)
				if highlighted:
					label.pop()
			&"code":
				label.append_text("[code][bgcolor=%s]%s[/bgcolor][/code]" % [NotLightTheme.semantic_color("surface_alt").to_html(), NoteInlineMarkup.escape_bbcode(NotLightAiMarkup.code_content(content))])
			_:
				# Remove only display-block separator line breaks, not paragraph
				# structure within a prose fragment.
				if label.get_parsed_text().is_empty() and _rich:
					content = content.lstrip("\n\r")
				if index + 1 < _segments.size():
					var following: Dictionary = _segments[index + 1]
					if following["kind"] == &"formula" and not bool(following.get("inline", false)):
						content = content.rstrip("\n\r")
				if _rich:
					if bool(segment.get("styled", false)):
						label.append_text(NotLightRichMarkup.styled_bbcode(content, int(segment.get("flags", 0)), int(segment.get("heading", 0)), _reading_scale))
					else:
						label.append_text(NotLightAiMarkup.markdown_text(content, true))
				else:
					label.add_text(content)


func _add_code_block(raw: String) -> void:
	var frame: PanelContainer = PanelContainer.new()
	frame.theme_type_variation = &"AiMathCard"
	add_child(frame)
	var stack: VBoxContainer = VBoxContainer.new()
	frame.add_child(stack)
	var header: HBoxContainer = HBoxContainer.new()
	stack.add_child(header)
	var language: Label = Label.new()
	language.theme_type_variation = &"CaptionLabel"
	language.text = raw.get_slice("\n", 0).substr(3).left(32)
	if language.text.is_empty():
		language.text = "</>"
	language.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(language)
	var copy: Button = Button.new()
	copy.theme_type_variation = &"IconButton"
	copy.icon = preload("res://assets/icons/copy.svg")
	NotLightL10n.bind_tooltip(copy, "rich.copy_source")
	var code: String = NotLightRichMarkup.code_content(raw)
	copy.pressed.connect(func() -> void: ClipboardService.copy_text(code))
	header.add_child(copy)
	var body: RichTextLabel = _new_text(stack)
	body.push_mono()
	body.add_text(code)
	body.pop()

func _add_table(source: String) -> void:
	var document: NotLightRichContent = NotLightRichContent.from_source(source)
	if document == null:
		_new_text().add_text(source)
		return
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 130.0
	add_child(scroll)
	var view: NotLightRichContentView = NotLightRichContentView.new()
	scroll.add_child(view)
	view.display_scale = _reading_scale
	view.configure(document, _service, true, maxf(330.0, float(document.blocks[0].rows[0].size()) * 145.0 + 36.0))
	scroll.custom_minimum_size.y = minf(480.0, view.custom_minimum_size.y + 16.0)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO


func _add_display_formula(content: String, raw: String) -> void:
	var texture: Texture2D = _textures.get(content) as Texture2D
	if texture == null:
		var fallback: RichTextLabel = _new_text()
		fallback.add_text(raw)
		return
	# Dedicated texture block: avoid the RichTextLabel line/baseline expansion
	# caused by large inline images and keep a predictable apparent font size.
	var aspect: float = float(texture.get_width()) / maxf(1.0, float(texture.get_height()))
	var wanted: float = NotLightRichMathTexture.ink_height(content, 19.0, false)
	var height: float = clampf(wanted * _reading_scale, 12.0, 180.0)
	var desired_width: float = minf(2400.0, height * aspect)
	var frame: PanelContainer = PanelContainer.new()
	frame.theme_type_variation = &"AiMathCard"
	frame.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(frame)
	var image: TextureRect = TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture = texture
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	image.modulate = NotLightTheme.semantic_color("text")
	image.custom_minimum_size = Vector2(desired_width, height)
	image.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = height + (12.0 if desired_width > _last_width - 20 else 0.0)
	frame.add_child(scroll)
	scroll.add_child(image)


func set_reading_scale(value: float) -> void:
	var next_scale: float = clampf(value, 0.85, 1.8)
	if is_equal_approx(_reading_scale, next_scale):
		return
	_reading_scale = next_scale
	if is_instance_valid(_live_label):
		for key: String in ["normal_font_size", "bold_font_size", "italics_font_size", "bold_italics_font_size", "mono_font_size"]:
			_live_label.add_theme_font_size_override(key, int(round(15.0 * _reading_scale)))
	else:
		_schedule_render()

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
