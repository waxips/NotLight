# SPDX-License-Identifier: GPL-3.0-or-later
class_name SpatialResourceCell
extends Control

signal focus_requested(asset_id: String)
signal activate_requested(asset_id: String)

const BASE_SIZE: Vector2 = Vector2(264.0, 196.0)
const PREVIEW_HEIGHT: float = 112.0
const VISUAL_RESPONSE_HZ: float = 14.0

var asset_id: String = ""
var _kind: int = AssetKinds.OTHER
var _display_name: String = ""
var _liked: bool = false
var _focused: bool = false
var _hovered: bool = false
var _visual_focus: float = 0.0
var _input_enabled: bool = true

var _image_cache: ImageAssetCache
var _video_media: VideoMediaService
var _audio_media: AudioMediaService
var _pdf_media: PdfMediaService

var _preview: TextureRect
var _fallback: Label
var _liked_icon: TextureRect
var _title: Label
var _meta: Label


func _ready() -> void:
	custom_minimum_size = BASE_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	clip_contents = false
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	gui_input.connect(_on_gui_input)
	resized.connect(_update_geometry)
	_build_content()
	_update_geometry()
	set_process(false)


func configure(
	record: Dictionary,
	image_cache: ImageAssetCache,
	video_media: VideoMediaService,
	audio_media: AudioMediaService,
	pdf_media: PdfMediaService
) -> void:
	asset_id = str(record.get("id", "")).strip_edges()
	_kind = int(record.get("kind", AssetKinds.OTHER))
	_display_name = str(record.get("display_name", asset_id)).strip_edges()
	_liked = bool(record.get("liked", false))
	if _display_name.is_empty():
		_display_name = NotLightL10n.text("library.resource")
	_image_cache = image_cache
	_video_media = video_media
	_audio_media = audio_media
	_pdf_media = pdf_media
	if _title != null:
		_title.text = _display_name
	if _meta != null:
		_meta.text = AssetKinds.label(_kind)
	if _fallback != null:
		_fallback.text = AssetKinds.symbol(_kind)
	set_liked(_liked)
	refresh_preview()
	queue_redraw()


func get_kind() -> int:
	return _kind


func set_liked(liked: bool) -> void:
	_liked = liked
	if _liked_icon != null:
		_liked_icon.visible = liked


func set_input_enabled(enabled: bool) -> void:
	_input_enabled = enabled
	mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE
	if not enabled and _hovered:
		_hovered = false
		set_process(true)
		queue_redraw()


func refresh_locale() -> void:
	if _meta != null:
		_meta.text = AssetKinds.label(_kind)
	if _fallback != null:
		_fallback.text = AssetKinds.symbol(_kind)


func set_focused(focused: bool) -> void:
	if _focused == focused:
		return
	_focused = focused
	set_process(true)
	queue_redraw()


func refresh_preview() -> void:
	if _preview == null or asset_id.is_empty():
		return
	var texture: Texture2D = null
	match _kind:
		AssetKinds.IMAGE:
			if _image_cache != null:
				texture = _image_cache.request_texture(asset_id, 360.0)
		AssetKinds.VIDEO:
			if _video_media != null:
				texture = _video_media.get_thumbnail(asset_id)
		AssetKinds.AUDIO:
			if _audio_media != null:
				texture = _audio_media.get_waveform(asset_id)
		AssetKinds.PDF:
			if _pdf_media != null:
				texture = _pdf_media.request_thumbnail(asset_id)
	_preview.texture = texture
	_fallback.visible = texture == null


func _process(delta: float) -> void:
	var target: float = 1.0 if (_focused or _hovered) else 0.0
	var weight: float = 1.0 - exp(-VISUAL_RESPONSE_HZ * maxf(0.0, delta))
	_visual_focus = lerpf(_visual_focus, target, weight)
	if absf(_visual_focus - target) < 0.002:
		_visual_focus = target
		set_process(false)
	var scale_value: float = 1.0 + _visual_focus * 0.045
	scale = Vector2.ONE * scale_value
	z_index = 2 if (_focused or _hovered or _visual_focus > 0.02) else 0
	queue_redraw()


func _draw() -> void:
	var surface: Color = NotLightTheme.semantic_color("surface")
	var surface_alt: Color = NotLightTheme.semantic_color("surface_alt")
	var accent: Color = NotLightTheme.semantic_color("accent")
	var border: Color = NotLightTheme.semantic_color("border_strong")
	var fill: Color = surface_alt.lerp(surface, 0.55 + _visual_focus * 0.30)
	fill.a = 0.78 + _visual_focus * 0.16
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = fill
	style.corner_radius_top_left = 20
	style.corner_radius_top_right = 20
	style.corner_radius_bottom_left = 20
	style.corner_radius_bottom_right = 20
	style.border_width_left = 1 if _visual_focus < 0.15 else 2
	style.border_width_top = style.border_width_left
	style.border_width_right = style.border_width_left
	style.border_width_bottom = style.border_width_left
	style.border_color = Color(accent if _visual_focus > 0.15 else border, 0.24 + _visual_focus * 0.60)
	style.shadow_color = Color(accent, 0.06 + _visual_focus * 0.10)
	style.shadow_size = int(round(7.0 + _visual_focus * 8.0))
	draw_style_box(style, Rect2(Vector2.ZERO, size))

	if _visual_focus > 0.04:
		var indicator_alpha: float = 0.18 + _visual_focus * 0.66
		draw_line(Vector2(20.0, size.y - 16.0), Vector2(size.x - 20.0, size.y - 16.0), Color(accent, indicator_alpha), 2.0 + _visual_focus * 1.5, true)


func _build_content() -> void:
	_preview = TextureRect.new()
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_preview)

	_fallback = Label.new()
	_fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fallback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fallback.add_theme_font_size_override("font_size", 40)
	_fallback.add_theme_color_override("font_color", NotLightTheme.semantic_color("accent"))
	_fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fallback)

	_liked_icon = TextureRect.new()
	_liked_icon.texture = load("res://assets/icons/heart_filled.svg") as Texture2D
	_liked_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_liked_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_liked_icon.modulate = NotLightTheme.semantic_color("accent")
	_liked_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_liked_icon.visible = _liked
	add_child(_liked_icon)

	_title = Label.new()
	_title.theme_type_variation = "SectionLabel"
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title)

	_meta = Label.new()
	_meta.theme_type_variation = "CaptionLabel"
	_meta.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_meta)


func _update_geometry() -> void:
	pivot_offset = size * 0.5
	if _preview != null:
		_preview.position = Vector2(14.0, 14.0)
		_preview.size = Vector2(maxf(0.0, size.x - 28.0), PREVIEW_HEIGHT)
	if _fallback != null:
		_fallback.position = Vector2(14.0, 14.0)
		_fallback.size = Vector2(maxf(0.0, size.x - 28.0), PREVIEW_HEIGHT)
	if _liked_icon != null:
		_liked_icon.position = Vector2(maxf(14.0, size.x - 46.0), 22.0)
		_liked_icon.size = Vector2(26.0, 26.0)
	if _title != null:
		_title.position = Vector2(16.0, 136.0)
		_title.size = Vector2(maxf(0.0, size.x - 32.0), 28.0)
	if _meta != null:
		_meta.position = Vector2(16.0, 166.0)
		_meta.size = Vector2(maxf(0.0, size.x - 32.0), 20.0)


func _on_mouse_entered() -> void:
	if not _input_enabled:
		return
	_hovered = true
	set_process(true)
	if not asset_id.is_empty():
		focus_requested.emit(asset_id)
	queue_redraw()


func _on_mouse_exited() -> void:
	_hovered = false
	set_process(true)
	queue_redraw()


func _on_gui_input(event: InputEvent) -> void:
	if not _input_enabled or event is not InputEventMouseButton:
		return
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	if mouse.button_index != MOUSE_BUTTON_LEFT or mouse.pressed or asset_id.is_empty():
		return
	# Conventional UI activation is deliberately local to the exact card. Hover only
	# establishes motor focus; clicks elsewhere in the spatial surface must never
	# activate whichever resource happened to be focused before the click.
	activate_requested.emit(asset_id)
	accept_event()
