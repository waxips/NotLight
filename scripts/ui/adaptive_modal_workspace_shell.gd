# SPDX-License-Identifier: GPL-3.0-or-later
class_name AdaptiveModalWorkspaceShell
extends Control

signal dismiss_requested

const VIEWPORT_MARGIN: float = 30.0
const MAX_VIEWPORT_WIDTH_RATIO: float = 0.92
const MAX_VIEWPORT_HEIGHT_RATIO: float = 0.91
const BACKDROP_COLOR: Color = Color(0.008, 0.013, 0.011, 0.70)
const ACCENT_GHOST: Color = Color(0.18, 0.62, 0.43, 0.12)

var content_host: MarginContainer
var panel: PanelContainer
var _preferred_size: Vector2 = Vector2(1120.0, 700.0)
var _minimum_size: Vector2 = Vector2(760.0, 540.0)
var _open_progress: float = 0.0
var _ambient_phase: float = 0.0
var _panel_rect_override: Rect2 = Rect2()
var _panel_rect_override_enabled: bool = false
var _dismiss_on_scrim_enabled: bool = true
var _panel_visibility_requested: bool = true
var _present_pending: bool = false
var _layout_warmup: ControlLayoutWarmup = ControlLayoutWarmup.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_shell()
	# Seed the requested rectangle before the caller materializes generated content.
	# This gives wrapped labels a real width on their very first minimum-size pass.
	_update_geometry()
	resized.connect(_on_shell_resized)
	set_process(false)


func configure(preferred_size: Vector2, minimum_size: Vector2) -> void:
	_preferred_size = preferred_size
	_minimum_size = minimum_size
	if panel != null:
		_update_geometry()


func set_panel_rect_override(rect: Rect2) -> void:
	_panel_rect_override = rect
	_panel_rect_override_enabled = rect.size.x > 0.0 and rect.size.y > 0.0
	if panel != null:
		_update_geometry()


func clear_panel_rect_override() -> void:
	_panel_rect_override = Rect2()
	_panel_rect_override_enabled = false
	if panel != null:
		_update_geometry()


func set_panel_visible(panel_visible: bool) -> void:
	_panel_visibility_requested = panel_visible
	if panel != null and not _present_pending:
		panel.visible = panel_visible


func set_dismiss_on_scrim_enabled(enabled: bool) -> void:
	_dismiss_on_scrim_enabled = enabled


func present() -> void:
	_layout_warmup.cancel()
	visible = true
	_present_pending = true
	_open_progress = 0.0
	set_process(false)
	# Keep the panel in the layout tree while making it visually invisible. Hiding
	# it here would suppress Container sorting and reproduce the cold-open bug.
	panel.visible = true
	panel.modulate.a = 0.0
	panel.scale = Vector2.ONE
	_stabilize_pending_present_layout()
	_layout_warmup.schedule(
		self,
		Callable(self, "_finish_pending_present"),
		ControlLayoutWarmup.DEFAULT_FRAME_COUNT,
		Callable(self, "_stabilize_pending_present_layout")
	)


func dismiss() -> void:
	_layout_warmup.cancel()
	_present_pending = false
	visible = false
	set_process(false)


func _stabilize_pending_present_layout() -> void:
	if not _present_pending or panel == null:
		return
	# First impose the viewport-bounded width, then invalidate wrapped-text minimum
	# caches, then impose the same rectangle again after the invalidation. The next
	# process frame lets Containers sort at that real width.
	_update_geometry()
	ControlLayoutWarmup.refresh_layout_tree(panel)
	_update_geometry()


func _finish_pending_present() -> void:
	if not visible or not _present_pending:
		return
	_stabilize_pending_present_layout()
	_present_pending = false
	_start_present_animation()


func _start_present_animation() -> void:
	_open_progress = 0.0
	set_process(true)
	queue_redraw()
	panel.visible = _panel_visibility_requested
	panel.modulate.a = 0.0
	panel.scale = Vector2(0.985, 0.985)
	panel.pivot_offset = panel.size * 0.5
	var tween: Tween = create_tween()
	tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(self, "_open_progress", 1.0, 0.18)
	tween.parallel().tween_property(panel, "modulate:a", 1.0, 0.16)
	tween.parallel().tween_property(panel, "scale", Vector2.ONE, 0.18)


func _on_shell_resized() -> void:
	_update_geometry()
	if _present_pending and panel != null:
		ControlLayoutWarmup.refresh_layout_tree(panel)


func _build_shell() -> void:
	gui_input.connect(_on_scrim_input)
	panel = PanelContainer.new()
	panel.theme_type_variation = "FloatingPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)
	content_host = MarginContainer.new()
	content_host.add_theme_constant_override("margin_left", 4)
	content_host.add_theme_constant_override("margin_top", 4)
	content_host.add_theme_constant_override("margin_right", 4)
	content_host.add_theme_constant_override("margin_bottom", 4)
	panel.add_child(content_host)


func _update_geometry() -> void:
	if panel == null:
		return
	var target_rect: Rect2 = _clamped_override_rect(_panel_rect_override) if _panel_rect_override_enabled else _default_panel_rect()
	panel.position = target_rect.position
	panel.custom_minimum_size = target_rect.size
	panel.size = target_rect.size
	panel.pivot_offset = target_rect.size * 0.5


func _default_panel_rect() -> Rect2:
	var ratio_extent: Vector2 = Vector2(size.x * MAX_VIEWPORT_WIDTH_RATIO, size.y * MAX_VIEWPORT_HEIGHT_RATIO)
	var available: Vector2 = Vector2(
		maxf(320.0, minf(size.x - VIEWPORT_MARGIN * 2.0, ratio_extent.x)),
		maxf(320.0, minf(size.y - VIEWPORT_MARGIN * 2.0, ratio_extent.y))
	)
	var desired: Vector2 = Vector2(minf(_preferred_size.x, available.x), minf(_preferred_size.y, available.y))
	desired.x = maxf(minf(_minimum_size.x, available.x), desired.x)
	desired.y = maxf(minf(_minimum_size.y, available.y), desired.y)
	return Rect2((size - desired) * 0.5, desired)


func _clamped_override_rect(requested: Rect2) -> Rect2:
	var width: float = clampf(requested.size.x, 1.0, maxf(1.0, size.x))
	var height: float = clampf(requested.size.y, 1.0, maxf(1.0, size.y))
	var x: float = clampf(requested.position.x, 0.0, maxf(0.0, size.x - width))
	var y: float = clampf(requested.position.y, 0.0, maxf(0.0, size.y - height))
	return Rect2(Vector2(x, y), Vector2(width, height))


func _process(delta: float) -> void:
	_ambient_phase = fmod(_ambient_phase + delta * 0.16, TAU)
	queue_redraw()


func _draw() -> void:
	var alpha: float = clampf(_open_progress, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(BACKDROP_COLOR, BACKDROP_COLOR.a * alpha), true)
	if alpha <= 0.001:
		return
	var center: Vector2 = size * 0.5
	var base_radius: float = minf(size.x, size.y) * 0.34
	for index: int in range(3):
		var radius: float = base_radius + float(index) * 74.0
		var start_angle: float = -2.72 + _ambient_phase * (0.22 + float(index) * 0.05)
		var arc_color: Color = Color(ACCENT_GHOST, ACCENT_GHOST.a * alpha * (1.0 - float(index) * 0.19))
		draw_arc(center, radius, start_angle, start_angle + 1.58, 64, arc_color, 1.4, true)
		draw_arc(center, radius, start_angle + PI, start_angle + PI + 0.72, 36, arc_color, 1.0, true)
	var horizon_y: float = center.y + base_radius * 0.72
	for tick: int in range(-7, 8):
		var x: float = center.x + float(tick) * 44.0
		var height: float = 7.0 if tick % 2 == 0 else 4.0
		draw_line(Vector2(x, horizon_y - height), Vector2(x, horizon_y + height), Color(ACCENT_GHOST, ACCENT_GHOST.a * alpha), 1.0, true)


func _on_scrim_input(event: InputEvent) -> void:
	if not _dismiss_on_scrim_enabled:
		return
	if event is InputEventMouseButton:
		var button: InputEventMouseButton = event as InputEventMouseButton
		if button.pressed and button.button_index == MOUSE_BUTTON_LEFT and panel != null and not panel.get_global_rect().has_point(button.global_position):
			dismiss_requested.emit()
