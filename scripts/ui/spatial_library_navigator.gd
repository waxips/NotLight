# SPDX-License-Identifier: GPL-3.0-or-later
class_name SpatialLibraryNavigator
extends Control

signal filter_requested(kind: int)

const INNER_RADIUS: float = 48.0
const OUTER_RADIUS: float = 126.0
const CENTER_RADIUS: float = 36.0
const SECTOR_COUNT: int = 5
const SECTOR_STEPS: int = 28

const FILTERS: PackedInt32Array = [
	AssetKinds.IMAGE,
	AssetKinds.VIDEO,
	AssetKinds.AUDIO,
	AssetKinds.PDF,
	AssetKinds.NOTE,
]

var _active_filter: int = AssetKinds.ANY
var _hovered_index: int = -2 # -2 none, -1 center/all, >=0 sector
var _pressed: bool = false


func _ready() -> void:
	custom_minimum_size = Vector2(292.0, 292.0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	mouse_exited.connect(_on_mouse_exited)
	queue_redraw()


func set_active_filter(kind: int) -> void:
	if _active_filter == kind:
		return
	_active_filter = kind
	queue_redraw()


func set_input_enabled(enabled: bool) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE
	if not enabled:
		_hovered_index = -2
		_pressed = false
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_update_hover((event as InputEventMouseMotion).position)
		return
	if event is not InputEventMouseButton:
		return
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	if mouse.button_index != MOUSE_BUTTON_LEFT:
		return
	_update_hover(mouse.position)
	if mouse.pressed:
		_pressed = true
		accept_event()
		return
	if not _pressed:
		return
	_pressed = false
	if _hovered_index == -1:
		filter_requested.emit(AssetKinds.ANY)
	elif _hovered_index >= 0 and _hovered_index < FILTERS.size():
		filter_requested.emit(FILTERS[_hovered_index])
	accept_event()


func _on_mouse_exited() -> void:
	_hovered_index = -2
	_pressed = false
	queue_redraw()


func _draw() -> void:
	var center: Vector2 = size * 0.5
	var surface: Color = NotLightTheme.semantic_color("surface")
	var surface_alt: Color = NotLightTheme.semantic_color("surface_alt")
	var accent: Color = NotLightTheme.semantic_color("accent")
	var border: Color = NotLightTheme.semantic_color("border_strong")
	var text_color: Color = NotLightTheme.semantic_color("text")
	var muted: Color = NotLightTheme.semantic_color("text_muted")
	var font: Font = get_theme_default_font()

	for index: int in range(SECTOR_COUNT):
		var kind: int = FILTERS[index]
		var active: bool = _active_filter == kind
		var hovered: bool = _hovered_index == index
		var fill: Color = Color(accent, 0.22 if active else (0.15 if hovered else 0.07))
		if not active and not hovered:
			fill = Color(surface_alt, 0.56)
		var polygon: PackedVector2Array = _sector_polygon(center, index)
		draw_colored_polygon(polygon, fill)
		var outline: PackedVector2Array = _sector_outline(center, index)
		draw_polyline(outline, Color(accent if (active or hovered) else border, 0.72 if (active or hovered) else 0.34), 1.7 if (active or hovered) else 1.0, true)
		var label_center: Vector2 = center + _sector_direction(index) * ((INNER_RADIUS + OUTER_RADIUS) * 0.5)
		var symbol: String = AssetKinds.symbol(kind)
		draw_string(font, label_center + Vector2(-18.0, 7.0), symbol, HORIZONTAL_ALIGNMENT_CENTER, 36.0, 18, text_color if (active or hovered) else muted)

	var center_active: bool = _active_filter == AssetKinds.ANY
	var center_hovered: bool = _hovered_index == -1
	draw_circle(center, CENTER_RADIUS, Color(surface, 0.92), true, -1.0, true)
	draw_arc(center, CENTER_RADIUS, 0.0, TAU, 72, Color(accent if (center_active or center_hovered) else border, 0.86 if (center_active or center_hovered) else 0.38), 2.0 if (center_active or center_hovered) else 1.0, true)
	draw_string(font, center + Vector2(-32.0, 5.0), NotLightL10n.text("spatial_library.filter.all"), HORIZONTAL_ALIGNMENT_CENTER, 64.0, 13, text_color)

	var hint_kind: int = _hovered_kind()
	var hint: String = NotLightL10n.text("spatial_library.filter.all") if hint_kind == AssetKinds.ANY else AssetKinds.label(hint_kind)
	draw_string(font, Vector2(center.x - 112.0, size.y - 12.0), hint, HORIZONTAL_ALIGNMENT_CENTER, 224.0, 13, Color(text_color, 0.92))


func _update_hover(position: Vector2) -> void:
	var center: Vector2 = size * 0.5
	var delta: Vector2 = position - center
	var distance: float = delta.length()
	var next_hover: int = -2
	if distance <= CENTER_RADIUS:
		next_hover = -1
	elif distance >= INNER_RADIUS and distance <= OUTER_RADIUS:
		var angle: float = fposmod(atan2(delta.y, delta.x) + PI * 0.5, TAU)
		var sector_angle: float = TAU / float(SECTOR_COUNT)
		next_hover = clampi(int(floor((angle + sector_angle * 0.5) / sector_angle)) % SECTOR_COUNT, 0, SECTOR_COUNT - 1)
	if _hovered_index == next_hover:
		return
	_hovered_index = next_hover
	queue_redraw()


func _hovered_kind() -> int:
	if _hovered_index >= 0 and _hovered_index < FILTERS.size():
		return FILTERS[_hovered_index]
	return AssetKinds.ANY


func _sector_direction(index: int) -> Vector2:
	var angle: float = -PI * 0.5 + float(index) * TAU / float(SECTOR_COUNT)
	return Vector2(cos(angle), sin(angle))


func _sector_polygon(center: Vector2, index: int) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	var span: float = TAU / float(SECTOR_COUNT)
	var middle: float = -PI * 0.5 + float(index) * span
	var start: float = middle - span * 0.5 + 0.025
	var finish: float = middle + span * 0.5 - 0.025
	for step: int in range(SECTOR_STEPS + 1):
		var t: float = float(step) / float(SECTOR_STEPS)
		var angle: float = lerpf(start, finish, t)
		points.append(center + Vector2(cos(angle), sin(angle)) * OUTER_RADIUS)
	for step: int in range(SECTOR_STEPS, -1, -1):
		var t: float = float(step) / float(SECTOR_STEPS)
		var angle: float = lerpf(start, finish, t)
		points.append(center + Vector2(cos(angle), sin(angle)) * INNER_RADIUS)
	return points


func _sector_outline(center: Vector2, index: int) -> PackedVector2Array:
	var polygon: PackedVector2Array = _sector_polygon(center, index)
	if not polygon.is_empty():
		polygon.append(polygon[0])
	return polygon
