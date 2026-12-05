# SPDX-License-Identifier: GPL-3.0-or-later
class_name ClipboardHistoryOverlay
extends Control

signal entry_committed(entry: ClipboardHistoryEntry, world_position: Vector2)
signal cancelled

const MAX_VISIBLE_ENTRIES: int = 8
const CARD_WIDTH: float = 176.0
const CARD_MIN_WIDTH: float = 118.0
const CARD_HEIGHT: float = 118.0
const CARD_GAP: float = 18.0
const VIEWPORT_SIDE_MARGIN: float = 48.0
const SELECTED_SCALE: float = 1.12
const PREVIEW_MAX_EXTENT: int = 256

var _entries: Array[ClipboardHistoryEntry] = []
var _selected_index: int = 0
var _world_position: Vector2 = Vector2.ZERO
var _card_rects: Array[Rect2] = []
var _image_textures: Dictionary = {}
var _decision_pie: GestureDecisionPie
var _time_alive: float = 0.0
var _previous_focus: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	z_as_relative = false
	z_index = RenderingServer.CANVAS_ITEM_Z_MAX - 2
	visible = false
	set_process(false)
	_decision_pie = GestureDecisionPie.new()
	_decision_pie.confirmed.connect(_commit_selected)
	_decision_pie.cancelled.connect(close_without_commit)
	add_child(_decision_pie)


func is_open() -> bool:
	return visible


func open_history(entries: Array[ClipboardHistoryEntry], world_position: Vector2) -> bool:
	_entries.clear()
	for entry: ClipboardHistoryEntry in entries:
		if entry != null and entry.is_valid():
			_entries.append(entry)
			if _entries.size() >= MAX_VISIBLE_ENTRIES:
				break
	if _entries.is_empty():
		return false
	_world_position = world_position
	_selected_index = 0
	_time_alive = 0.0
	_image_textures.clear()
	_previous_focus = get_viewport().gui_get_focus_owner()
	visible = true
	move_to_front()
	grab_focus()
	set_process(true)
	queue_redraw()
	return true


func close_without_commit() -> void:
	if not visible:
		return
	visible = false
	set_process(false)
	if _decision_pie != null:
		_decision_pie.close()
	_restore_focus()
	cancelled.emit()


func _process(delta: float) -> void:
	if not visible:
		return
	_time_alive += minf(maxf(delta, 0.0), 0.05)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if _decision_pie != null and _decision_pie.handle_input(event):
		accept_event()
		return
	if event is InputEventMouseMotion:
		_update_hover((event as InputEventMouseMotion).position)
		accept_event()
		return
	if event is InputEventMouseButton:
		var mouse: InputEventMouseButton = event as InputEventMouseButton
		if not mouse.pressed:
			return
		match mouse.button_index:
			MOUSE_BUTTON_LEFT:
				_update_hover(mouse.position)
				if _entry_index_at(mouse.position) >= 0:
					_commit_selected()
			MOUSE_BUTTON_RIGHT:
				close_without_commit()
			MOUSE_BUTTON_WHEEL_UP:
				_select_relative(-1)
			MOUSE_BUTTON_WHEEL_DOWN:
				_select_relative(1)
		accept_event()
		return
	if event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		if not key.pressed or key.echo:
			return
		match key.keycode:
			KEY_ESCAPE:
				close_without_commit()
			KEY_ENTER, KEY_KP_ENTER:
				_commit_selected()
			KEY_LEFT, KEY_UP:
				_select_relative(-1)
			KEY_RIGHT, KEY_DOWN:
				_select_relative(1)
			_:
				return
		accept_event()


func _select_relative(delta: int) -> void:
	if _entries.is_empty():
		return
	_selected_index = posmod(_selected_index + delta, _entries.size())
	queue_redraw()


func _update_hover(position: Vector2) -> void:
	var index: int = _entry_index_at(position)
	if index >= 0 and index != _selected_index:
		_selected_index = index
		queue_redraw()


func _entry_index_at(position: Vector2) -> int:
	for index: int in range(_card_rects.size()):
		if _card_rects[index].has_point(position):
			return index
	return -1


func _commit_selected() -> void:
	if not visible or _selected_index < 0 or _selected_index >= _entries.size():
		return
	var entry: ClipboardHistoryEntry = _entries[_selected_index]
	visible = false
	set_process(false)
	if _decision_pie != null:
		_decision_pie.close()
	_restore_focus()
	entry_committed.emit(entry, _world_position)


func _restore_focus() -> void:
	if _previous_focus != null and is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree():
		_previous_focus.grab_focus()
	_previous_focus = null


func _draw() -> void:
	if not visible:
		return
	var background: Color = NotLightTheme.semantic_color("background")
	var surface: Color = NotLightTheme.semantic_color("surface")
	var surface_alt: Color = NotLightTheme.semantic_color("surface_alt")
	var text: Color = NotLightTheme.semantic_color("text")
	var muted: Color = NotLightTheme.semantic_color("text_muted")
	var accent: Color = NotLightTheme.semantic_color("accent")
	var border: Color = NotLightTheme.semantic_color("border_strong")
	var font: Font = get_theme_default_font()
	var center: Vector2 = size * 0.5

	draw_rect(Rect2(Vector2.ZERO, size), Color(background, 0.82), true)
	var pulse: float = 0.5 + sin(_time_alive * 2.4) * 0.5
	for ring_index: int in range(4):
		var radius: float = minf(size.x, size.y) * (0.18 + float(ring_index) * 0.09) + pulse * 4.0
		draw_arc(center, radius, -PI * 0.10, PI * 1.10, 96, Color(accent, 0.065 - float(ring_index) * 0.010), 1.0, true)

	var title_width: float = minf(720.0, size.x - 64.0)
	draw_string(font, Vector2(center.x - title_width * 0.5, center.y - 190.0), NotLightL10n.text("clipboard_history.title"), HORIZONTAL_ALIGNMENT_CENTER, title_width, 22, text)
	draw_string(font, Vector2(center.x - title_width * 0.5, center.y - 158.0), NotLightL10n.text("clipboard_history.subtitle"), HORIZONTAL_ALIGNMENT_CENTER, title_width, 13, muted)

	_card_rects.clear()
	var count: int = _entries.size()
	var available_width: float = maxf(CARD_MIN_WIDTH, size.x - VIEWPORT_SIDE_MARGIN * 2.0)
	var resolved_gap: float = minf(CARD_GAP, maxf(8.0, available_width * 0.012))
	var resolved_card_width: float = clampf(
		(available_width - float(maxi(0, count - 1)) * resolved_gap) / float(maxi(1, count)),
		CARD_MIN_WIDTH,
		CARD_WIDTH
	)
	var total_width: float = float(count) * resolved_card_width + float(maxi(0, count - 1)) * resolved_gap
	var start_x: float = center.x - total_width * 0.5
	for index: int in range(count):
		var selected: bool = index == _selected_index
		var base_center: Vector2 = Vector2(start_x + resolved_card_width * 0.5 + float(index) * (resolved_card_width + resolved_gap), center.y + 6.0)
		var y_wave: float = sin((float(index) - float(_selected_index)) * 0.72) * 12.0
		var scale: float = SELECTED_SCALE if selected else 1.0
		var card_height: float = lerpf(92.0, CARD_HEIGHT, inverse_lerp(CARD_MIN_WIDTH, CARD_WIDTH, resolved_card_width))
		var card_size: Vector2 = Vector2(resolved_card_width, card_height) * scale
		var rect: Rect2 = Rect2(base_center + Vector2(0.0, y_wave) - card_size * 0.5, card_size)
		_card_rects.append(rect)
		_draw_entry_card(font, rect, _entries[index], selected, surface, surface_alt, text, muted, accent, border)

	var selected_entry: ClipboardHistoryEntry = _entries[_selected_index]
	var kind_key: String = "clipboard_history.kind.image" if selected_entry.kind == ClipboardHistoryEntry.Kind.IMAGE else "clipboard_history.kind.text"
	var footer: String = NotLightL10n.text("clipboard_history.selection", {"index": _selected_index + 1, "count": count, "kind": NotLightL10n.text(kind_key)})
	draw_string(font, Vector2(center.x - 320.0, center.y + 116.0), footer, HORIZONTAL_ALIGNMENT_CENTER, 640.0, 14, Color(accent, 0.95))
	draw_string(font, Vector2(center.x - 380.0, size.y - 42.0), NotLightL10n.text("clipboard_history.hint"), HORIZONTAL_ALIGNMENT_CENTER, 760.0, 12, Color(muted, 0.82))


func _draw_entry_card(
	font: Font,
	rect: Rect2,
	entry: ClipboardHistoryEntry,
	selected: bool,
	surface: Color,
	surface_alt: Color,
	text: Color,
	muted: Color,
	accent: Color,
	border: Color
) -> void:
	var fill: Color = Color(surface, 0.98) if selected else Color(surface_alt, 0.96)
	draw_rect(rect, fill, true)
	draw_rect(rect, accent if selected else Color(border, 0.72), false, 2.4 if selected else 1.2, true)
	if selected:
		draw_rect(rect.grow(5.0), Color(accent, 0.20), false, 1.2, true)
	var content_rect: Rect2 = rect.grow(-10.0)
	if entry.kind == ClipboardHistoryEntry.Kind.IMAGE:
		var texture: Texture2D = _texture_for_entry(entry)
		if texture != null:
			var texture_size: Vector2 = texture.get_size()
			var scale: float = minf(content_rect.size.x / maxf(texture_size.x, 1.0), content_rect.size.y / maxf(texture_size.y, 1.0))
			var draw_size: Vector2 = texture_size * scale
			var draw_rect: Rect2 = Rect2(content_rect.get_center() - draw_size * 0.5, draw_size)
			draw_texture_rect(texture, draw_rect, false, Color.WHITE)
			return
	var preview: String = entry.text.strip_edges().replace("\r", "")
	if preview.length() > 150:
		preview = preview.left(147) + "…"
	draw_multiline_string(font, content_rect.position + Vector2(0.0, 8.0), preview, HORIZONTAL_ALIGNMENT_LEFT, content_rect.size.x, 13 if selected else 12, 5, text if selected else muted)


func _texture_for_entry(entry: ClipboardHistoryEntry) -> Texture2D:
	if entry == null or entry.kind != ClipboardHistoryEntry.Kind.IMAGE or entry.image == null:
		return null
	var cached: Variant = _image_textures.get(entry.fingerprint)
	if cached is Texture2D:
		return cached as Texture2D
	var preview: Image = entry.image.duplicate() as Image
	if preview == null or preview.is_empty():
		return null
	var max_side: int = maxi(preview.get_width(), preview.get_height())
	if max_side > PREVIEW_MAX_EXTENT:
		var scale: float = float(PREVIEW_MAX_EXTENT) / float(max_side)
		preview.resize(maxi(1, int(round(float(preview.get_width()) * scale))), maxi(1, int(round(float(preview.get_height()) * scale))), Image.INTERPOLATE_LANCZOS)
	var texture: ImageTexture = ImageTexture.create_from_image(preview)
	_image_textures[entry.fingerprint] = texture
	return texture
