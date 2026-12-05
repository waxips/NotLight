# SPDX-License-Identifier: GPL-3.0-or-later
class_name CommandHistoryOverlay
extends Control

signal steps_committed(direction: Direction, steps: int)
signal cancelled

enum Direction {
	UNDO,
	REDO,
}

const MAX_VISIBLE_ENTRIES: int = 5
const TIMELINE_Y_RATIO: float = 0.57
const TRACK_LEFT_RATIO: float = 0.14
const TRACK_RIGHT_RATIO: float = 0.86
const NOW_UNDO_RATIO: float = 0.78
const NOW_REDO_RATIO: float = 0.22
const HIT_RADIUS: float = 34.0
const NODE_RADIUS: float = 7.0
const SELECTED_NODE_RADIUS: float = 13.0
const SELECTED_SPRING_FREQUENCY: float = 13.0
const SELECTED_SPRING_DAMPING: float = 11.5
const TIME_RING_SEGMENTS: int = 128
const NODE_RING_SEGMENTS: int = 72

var _active: bool = false
var _latched: bool = false
var _direction: Direction = Direction.UNDO
var _labels: PackedStringArray = PackedStringArray()
var _selected_index: int = 0
var _row_rects: Array[Rect2] = []
var _now_rect: Rect2 = Rect2()
var _open_progress: float = 0.0
var _time_alive: float = 0.0
var _selection_visual_index: float = 0.0
var _selection_velocity: float = 0.0
var _decision_pie: GestureDecisionPie


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	z_as_relative = false
	z_index = RenderingServer.CANVAS_ITEM_Z_MAX - 1
	visible = false
	set_process(false)
	_decision_pie = GestureDecisionPie.new()
	_decision_pie.confirmed.connect(_commit_selected)
	_decision_pie.cancelled.connect(close_without_commit)
	add_child(_decision_pie)


func _process(delta: float) -> void:
	if not _active:
		return
	var safe_delta: float = minf(maxf(delta, 0.0), 0.05)
	_time_alive += safe_delta
	_open_progress = minf(1.0, _open_progress + safe_delta * 7.5)
	var target_index: float = float(_selected_index)
	var acceleration: float = (target_index - _selection_visual_index) * SELECTED_SPRING_FREQUENCY * SELECTED_SPRING_FREQUENCY
	_selection_velocity += acceleration * safe_delta
	_selection_velocity *= exp(-SELECTED_SPRING_DAMPING * safe_delta)
	_selection_visual_index += _selection_velocity * safe_delta
	queue_redraw()


func is_open() -> bool:
	return _active


func is_latched() -> bool:
	return _latched


func open_history(direction: Direction, labels: PackedStringArray) -> bool:
	if labels.is_empty():
		return false
	_direction = direction
	_labels = PackedStringArray()
	var count: int = mini(labels.size(), MAX_VISIBLE_ENTRIES)
	for index: int in range(count):
		_labels.append(labels[index])
	_selected_index = 0
	_selection_visual_index = 0.0
	_selection_velocity = 0.0
	_latched = false
	_open_progress = 0.0
	_time_alive = 0.0
	_active = true
	visible = true
	set_process(true)
	queue_redraw()
	return true


func close_without_commit() -> void:
	if not _active:
		return
	_clear_state()
	cancelled.emit()


func handle_input(event: InputEvent) -> bool:
	if not _active:
		return false
	if _decision_pie != null and _decision_pie.handle_input(event):
		return true
	if event is InputEventMouseMotion:
		_update_hover((event as InputEventMouseMotion).position)
		return true
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		_update_hover(mouse_event.position)
		if mouse_event.pressed:
			match mouse_event.button_index:
				MOUSE_BUTTON_LEFT:
					if _now_rect.has_point(mouse_event.position):
						close_without_commit()
					else:
						var hit_index: int = _step_index_at(mouse_event.position)
						if hit_index >= 0:
							_set_selected_index(hit_index)
							_commit_selected()
				MOUSE_BUTTON_RIGHT:
					close_without_commit()
				MOUSE_BUTTON_WHEEL_UP:
					_select_relative(-1)
				MOUSE_BUTTON_WHEEL_DOWN:
					_select_relative(1)
		return true
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if key_event.keycode == KEY_ESCAPE and key_event.pressed and not key_event.echo:
			close_without_commit()
			return true
		if key_event.pressed and not key_event.echo:
			if key_event.keycode == KEY_ENTER or key_event.keycode == KEY_KP_ENTER:
				_commit_selected()
				return true
			if key_event.keycode == KEY_LEFT or key_event.keycode == KEY_UP:
				_select_relative(-1)
				return true
			if key_event.keycode == KEY_RIGHT or key_event.keycode == KEY_DOWN:
				_select_relative(1)
				return true
			var number_index: int = _number_key_index(key_event.keycode)
			if number_index >= 0 and number_index < _labels.size():
				_set_selected_index(number_index)
				return true
		if not key_event.pressed and _is_direction_key(_physical_keycode(key_event)):
			# Releasing the hold key freezes the time layer for inspection. No undo or
			# redo is performed until an explicit confirmation, so exploring history is
			# always safe and the interaction can stay open like a game time-control.
			_latched = true
			queue_redraw()
			return true
		return true
	return true


func _physical_keycode(event: InputEventKey) -> Key:
	return event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode


func _is_direction_key(keycode: Key) -> bool:
	return (_direction == Direction.UNDO and keycode == KEY_Z) or (_direction == Direction.REDO and keycode == KEY_Y)


func _number_key_index(keycode: Key) -> int:
	match keycode:
		KEY_1:
			return 0
		KEY_2:
			return 1
		KEY_3:
			return 2
		KEY_4:
			return 3
		KEY_5:
			return 4
	return -1


func _select_relative(delta: int) -> void:
	if _labels.is_empty():
		return
	_set_selected_index(clampi(_selected_index + delta, 0, _labels.size() - 1))


func _set_selected_index(index: int) -> void:
	var normalized: int = clampi(index, 0, maxi(0, _labels.size() - 1))
	if _selected_index == normalized:
		return
	_selected_index = normalized
	queue_redraw()


func _update_hover(position: Vector2) -> void:
	var hit_index: int = _step_index_at(position)
	if hit_index >= 0:
		_set_selected_index(hit_index)


func _step_index_at(position: Vector2) -> int:
	for index: int in range(_row_rects.size()):
		if _row_rects[index].has_point(position):
			return index
	return -1


func _commit_selected() -> void:
	if not _active or _labels.is_empty():
		return
	var direction: Direction = _direction
	var steps: int = clampi(_selected_index + 1, 1, _labels.size())
	_clear_state()
	steps_committed.emit(direction, steps)


func _clear_state() -> void:
	_active = false
	_latched = false
	visible = false
	if _decision_pie != null:
		_decision_pie.close()
	set_process(false)
	_labels = PackedStringArray()
	_row_rects.clear()
	_now_rect = Rect2()
	_open_progress = 0.0
	_time_alive = 0.0
	_selection_visual_index = 0.0
	_selection_velocity = 0.0
	queue_redraw()


func _draw() -> void:
	if not _active:
		return
	var surface: Color = NotLightTheme.semantic_color("surface")
	var text_color: Color = NotLightTheme.semantic_color("text")
	var muted: Color = NotLightTheme.semantic_color("text_muted")
	var accent: Color = NotLightTheme.semantic_color("accent")
	var border: Color = NotLightTheme.semantic_color("border_strong")
	var open_ease: float = _ease_out_cubic(_open_progress)
	_draw_time_backdrop(accent, open_ease)

	var font: Font = get_theme_default_font()
	var center: Vector2 = size * 0.5
	var timeline_y: float = size.y * TIMELINE_Y_RATIO
	var left_x: float = size.x * TRACK_LEFT_RATIO
	var right_x: float = size.x * TRACK_RIGHT_RATIO
	var now_x: float = size.x * (NOW_UNDO_RATIO if _direction == Direction.UNDO else NOW_REDO_RATIO)
	var end_x: float = left_x if _direction == Direction.UNDO else right_x
	var now_center: Vector2 = Vector2(now_x, timeline_y)
	var active_end: Vector2 = _step_position(_selection_visual_index, now_x, end_x, timeline_y)

	# A borderless time horizon. The faint full track gives spatial context while
	# the luminous segment shows exactly how far the pending time jump reaches.
	draw_line(Vector2(left_x, timeline_y), Vector2(right_x, timeline_y), Color(border, 0.28 * open_ease), 1.3, true)
	draw_line(now_center, Vector2(end_x, timeline_y), Color(accent, 0.22 * open_ease), 2.0, true)
	draw_line(now_center, active_end, Color(accent, 0.92 * open_ease), 4.0, true)
	_draw_time_flow_particles(now_center, active_end, accent, open_ease)

	_now_rect = Rect2(now_center - Vector2(HIT_RADIUS, HIT_RADIUS), Vector2(HIT_RADIUS * 2.0, HIT_RADIUS * 2.0))
	_draw_now_anchor(now_center, surface, text_color, accent, open_ease)

	_row_rects.clear()
	var count: int = _labels.size()
	for index: int in range(count):
		var point: Vector2 = _step_position(float(index), now_x, end_x, timeline_y)
		var selected: bool = index == _selected_index
		_draw_time_node(font, point, index, selected, surface, text_color, muted, accent, open_ease)
		_row_rects.append(Rect2(point - Vector2(HIT_RADIUS, HIT_RADIUS + 34.0), Vector2(HIT_RADIUS * 2.0, HIT_RADIUS * 2.0 + 88.0)))

	var title_key: String = "history.overlay.undo_title" if _direction == Direction.UNDO else "history.overlay.redo_title"
	var title: String = NotLightL10n.text(title_key)
	var title_width: float = minf(760.0, maxf(320.0, size.x - 96.0))
	draw_string(font, Vector2(center.x - title_width * 0.5, timeline_y - 176.0), title, HORIZONTAL_ALIGNMENT_CENTER, title_width, 20, Color(muted, 0.92 * open_ease))

	var selected_label: String = _labels[_selected_index] if _selected_index < _labels.size() else ""
	if selected_label.is_empty():
		selected_label = NotLightL10n.text("history.overlay.unnamed_action")
	draw_multiline_string(
		font,
		Vector2(center.x - title_width * 0.5, timeline_y - 132.0),
		selected_label,
		HORIZONTAL_ALIGNMENT_CENTER,
		title_width,
		27,
		2,
		Color(text_color, open_ease)
	)

	var selected_count: int = clampi(_selected_index + 1, 1, count)
	var summary_key: String = "history.overlay.undo_count" if _direction == Direction.UNDO else "history.overlay.redo_count"
	var summary: String = NotLightL10n.text(summary_key, {"count": selected_count})
	draw_string(font, Vector2(center.x - 220.0, timeline_y - 66.0), summary, HORIZONTAL_ALIGNMENT_CENTER, 440.0, 14, Color(accent, 0.95 * open_ease))

	var mode_hint_key: String = "history.overlay.inspect" if _latched else "history.overlay.hold"
	draw_string(font, Vector2(center.x - 300.0, timeline_y + 146.0), NotLightL10n.text(mode_hint_key), HORIZONTAL_ALIGNMENT_CENTER, 600.0, 13, Color(muted, 0.88 * open_ease))
	var hint_key: String = "history.overlay.hint_latched" if _latched else "history.overlay.hint_hold"
	draw_string(font, Vector2(center.x - 360.0, size.y - 42.0), NotLightL10n.text(hint_key), HORIZONTAL_ALIGNMENT_CENTER, 720.0, 12, Color(muted, 0.70 * open_ease))


func _draw_time_backdrop(accent: Color, open_ease: float) -> void:
	var backdrop_alpha: float = lerpf(0.0, 0.76, open_ease)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.008, 0.013, 0.011, backdrop_alpha), true)
	var center: Vector2 = size * 0.5
	var pulse: float = 0.5 + sin(_time_alive * 2.4) * 0.5
	for ring_index: int in range(4):
		var radius: float = minf(size.x, size.y) * (0.22 + float(ring_index) * 0.095) + pulse * 5.0
		var alpha: float = (0.075 - float(ring_index) * 0.012) * open_ease
		draw_arc(center, radius, -PI * 0.12, PI * 1.12, TIME_RING_SEGMENTS, Color(accent, alpha), 1.0, true)
	# Sparse horizon ticks make the layer feel temporal rather than dialog-like.
	var horizon_y: float = size.y * TIMELINE_Y_RATIO
	for index: int in range(25):
		var x: float = lerpf(size.x * 0.08, size.x * 0.92, float(index) / 24.0)
		var height: float = 4.0 if index % 4 != 0 else 9.0
		draw_line(Vector2(x, horizon_y - height), Vector2(x, horizon_y + height), Color(accent, 0.10 * open_ease), 1.0, true)


func _draw_now_anchor(center: Vector2, surface: Color, text_color: Color, accent: Color, open_ease: float) -> void:
	var breathing: float = 1.0 + sin(_time_alive * 3.0) * 0.025
	# Crisp concentric rings instead of a large translucent disc. The time layer is
	# intentionally graphic/indie rather than faux-blurred HUD glass.
	draw_arc(center, 24.0 * breathing, 0.0, TAU, NODE_RING_SEGMENTS, Color(accent, 0.22 * open_ease), 1.0, true)
	draw_arc(center, 18.0 * breathing, 0.0, TAU, NODE_RING_SEGMENTS, Color(accent, 0.82 * open_ease), 2.0, true)
	draw_circle(center, 8.0, Color(surface, open_ease), true, -1.0, true)
	draw_circle(center, 3.2, Color(text_color, open_ease), true, -1.0, true)
	_draw_node_crosshair(center, 28.0, Color(accent, 0.34 * open_ease))
	var font: Font = get_theme_default_font()
	draw_string(font, center + Vector2(-42.0, 43.0), NotLightL10n.text("history.overlay.now"), HORIZONTAL_ALIGNMENT_CENTER, 84.0, 12, Color(text_color, 0.86 * open_ease))


func _draw_time_node(
	font: Font,
	center: Vector2,
	index: int,
	selected: bool,
	surface: Color,
	text_color: Color,
	muted: Color,
	accent: Color,
	open_ease: float
) -> void:
	var pulse: float = 0.5 + sin(_time_alive * 5.0 + float(index) * 0.7) * 0.5
	var radius: float = SELECTED_NODE_RADIUS + pulse * 1.5 if selected else NODE_RADIUS
	if selected:
		var outer_ring: float = 27.0 + pulse * 2.5
		draw_arc(center, outer_ring, 0.0, TAU, NODE_RING_SEGMENTS, Color(accent, 0.22 * open_ease), 1.0, true)
		draw_arc(center, 21.0 + pulse * 1.5, -PI * 0.35, PI * 1.35, NODE_RING_SEGMENTS, Color(accent, 0.76 * open_ease), 2.0, true)
		_draw_node_crosshair(center, outer_ring + 5.0, Color(accent, 0.42 * open_ease))
		draw_circle(center, radius + 3.0, Color(surface, 0.98 * open_ease), true, -1.0, true)
		draw_circle(center, radius, Color(accent, 0.98 * open_ease), true, -1.0, true)
	else:
		draw_arc(center, radius + 3.0, 0.0, TAU, NODE_RING_SEGMENTS, Color(accent, 0.32 * open_ease), 1.0, true)
		draw_circle(center, radius, Color(surface, 0.98 * open_ease), true, -1.0, true)

	var step_label: String = ("−%d" if _direction == Direction.UNDO else "+%d") % (index + 1)
	draw_string(font, center + Vector2(-24.0, -26.0), step_label, HORIZONTAL_ALIGNMENT_CENTER, 48.0, 11, Color(accent if selected else muted, 0.95 * open_ease))
	var label: String = _labels[index]
	if label.is_empty():
		label = NotLightL10n.text("history.overlay.unnamed_action")
	var label_width: float = clampf(absf(_timeline_step_distance()) * 0.82, 90.0, 180.0)
	var label_y: float = center.y + 44.0 + (9.0 if index % 2 == 1 else 0.0)
	draw_multiline_string(font, Vector2(center.x - label_width * 0.5, label_y), label, HORIZONTAL_ALIGNMENT_CENTER, label_width, 12 if not selected else 13, 2, Color(text_color if selected else muted, (0.94 if selected else 0.72) * open_ease))


func _draw_node_crosshair(center: Vector2, radius: float, color: Color) -> void:
	var inner: float = maxf(4.0, radius - 4.0)
	var outer: float = radius + 4.0
	for direction: Vector2 in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
		draw_line(center + direction * inner, center + direction * outer, color, 1.0, true)


func _draw_time_flow_particles(start: Vector2, finish: Vector2, accent: Color, open_ease: float) -> void:
	var distance: float = start.distance_to(finish)
	if distance < 4.0:
		return
	for index: int in range(7):
		var phase: float = fposmod(_time_alive * 0.42 + float(index) / 7.0, 1.0)
		var position: Vector2 = start.lerp(finish, phase)
		var radius: float = 1.4 + float(index % 3) * 0.45
		draw_circle(position, radius, Color(accent, (0.18 + phase * 0.38) * open_ease), true, -1.0, true)


func _step_position(index: float, now_x: float, end_x: float, timeline_y: float) -> Vector2:
	var count: int = maxi(1, _labels.size())
	var t: float = clampf((index + 1.0) / float(count), 0.0, 1.12)
	return Vector2(lerpf(now_x, end_x, t), timeline_y)


func _timeline_step_distance() -> float:
	if _labels.is_empty():
		return 120.0
	var now_x: float = size.x * (NOW_UNDO_RATIO if _direction == Direction.UNDO else NOW_REDO_RATIO)
	var end_x: float = size.x * (TRACK_LEFT_RATIO if _direction == Direction.UNDO else TRACK_RIGHT_RATIO)
	return (end_x - now_x) / float(_labels.size())


func _ease_out_cubic(value: float) -> float:
	var t: float = clampf(value, 0.0, 1.0)
	return 1.0 - pow(1.0 - t, 3.0)
