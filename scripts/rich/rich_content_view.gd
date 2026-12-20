# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightRichContentView
extends Control

# A bounded canvas consumer, used in chat tables and the active editor preview.
signal cell_selected(row: int, column: int)
signal dimension_requested(row: int, column: int, value: float)
var interactive_cells: bool = false
var display_scale: float = 1.0
var selected_cell: Vector2i = Vector2i(-1, -1)
var layout: NotLightRichLayout
var _service: FormulaRenderService
var _image_cache: ImageAssetCache
var _fixed_width: bool = false
var _math_retry: Timer
var _drag_axis: int = -1
var _drag_cell: Vector2i = Vector2i.ZERO
var _drag_start: float = 0.0
var _drag_edge: float = 0.0
var _drag_size: float = 0.0
var _drag_value: float = 0.0

func configure(doc: NotLightRichContent, service: FormulaRenderService, fixed_width: bool = false, logical_width: float = NotLightRichLayout.WIDTH) -> void:
	_disconnect_service()
	_drag_axis = -1
	_service = service
	_fixed_width = fixed_width
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if _math_retry == null:
		_math_retry = Timer.new()
		_math_retry.wait_time = 0.65
		_math_retry.one_shot = true
		_math_retry.timeout.connect(_poll_math)
		add_child(_math_retry)
	layout = NotLightRichLayout.new()
	layout.build(doc, logical_width)
	layout.prepare_images(_image_cache, NotLightRichLayout.MAX_IMAGES)
	mouse_filter = Control.MOUSE_FILTER_STOP if interactive_cells else Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not resized.is_connected(_fit):
		resized.connect(_fit)
	if _service != null:
		_service.texture_ready.connect(_texture_ready)
		_service.backend_status_changed.connect(_backend_changed)
		layout.prepare_math(_service, NotLightRichLayout.MAX_MATH)
	for pass_index: int in range(4):
		if not layout.has_unrequested_math(_service): break
		layout.prepare_math(_service, NotLightRichLayout.MAX_MATH)
	_fit()
	_schedule_math_retry()

func _fit() -> void:
	if layout == null:
		return
	var width: float = layout.extent.x * display_scale if _fixed_width else minf(layout.extent.x, maxf(120.0, size.x))
	custom_minimum_size = Vector2(width if _fixed_width else 0.0, ceilf(layout.extent.y * width / layout.extent.x))
	layout.set_math_scale(width / layout.extent.x)
	if layout.has_unrequested_math(_service):
		_schedule_math_retry()
	queue_redraw()

func _draw() -> void:
	if layout != null:
		var width: float = layout.extent.x * display_scale if _fixed_width else minf(layout.extent.x, maxf(120.0, size.x))
		layout.draw_on(self, Rect2(Vector2.ZERO, Vector2(width, layout.extent.y * width / layout.extent.x)))
		if interactive_cells:
			var ratio: float = width / layout.extent.x
			for op: NotLightRichLayout.Op in layout.ops:
				if op.kind == &"cell" and Vector2i(op.cell_column, op.cell_row) == selected_cell:
					draw_rect(Rect2(op.rect.position * ratio, op.rect.size * ratio).grow(-1.0), NotLightTheme.semantic_color("accent"), false, 2.0)

			if _drag_axis >= 0:
				var edge: float = (_drag_edge + _drag_value - _drag_size) * ratio
				var accent: Color = NotLightTheme.semantic_color("accent")
				if _drag_axis == 0:
					draw_line(Vector2(edge, 0), Vector2(edge, size.y), accent, 2.0)
				else:
					draw_line(Vector2(0, edge), Vector2(size.x, edge), accent, 2.0)

func select_cell(row: int, column: int) -> void:
	selected_cell = Vector2i(column, row)
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if not interactive_cells or layout == null:
		return
	var width: float = layout.extent.x * display_scale if _fixed_width else minf(layout.extent.x, maxf(120.0, size.x))
	var ratio: float = width / layout.extent.x
	if event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		var logical: Vector2 = motion.position / ratio
		if _drag_axis >= 0:
			if (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
				_drag_axis = -1
				queue_redraw()
				return
			_drag_value = clampf(_drag_size + logical[_drag_axis] - _drag_start, 40.0, 1200.0)
			queue_redraw()
			accept_event()
			return
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		for op: NotLightRichLayout.Op in layout.ops:
			if op.kind != &"cell" or not op.rect.grow(5.0 / ratio).has_point(logical):
				continue
			var axis: int = _resize_axis(op.rect, logical, 5.0 / ratio)
			if axis >= 0:
				mouse_default_cursor_shape = Control.CURSOR_HSIZE if axis == 0 else Control.CURSOR_VSIZE
				break
		return
	if event is not InputEventMouseButton:
		return
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click.button_index != MOUSE_BUTTON_LEFT:
		return
	if not click.pressed:
		if _drag_axis >= 0:
			var axis: int = _drag_axis
			_drag_axis = -1
			queue_redraw()
			accept_event()
			dimension_requested.emit(-1 if axis == 0 else _drag_cell.y, _drag_cell.x if axis == 0 else -1, _drag_value)
		return
	var logical: Vector2 = click.position / ratio
	for op: NotLightRichLayout.Op in layout.ops:
		if op.kind != &"cell" or not op.rect.grow(5.0 / ratio).has_point(logical):
			continue
		var axis: int = _resize_axis(op.rect, logical, 5.0 / ratio)
		if axis >= 0:
			_drag_axis = axis
			_drag_cell = Vector2i(op.cell_column, op.cell_row)
			_drag_start = logical[axis]
			_drag_edge = op.rect.end[axis]
			_drag_size = op.rect.size[axis]
			_drag_value = _drag_size
			accept_event()
			return
	for op: NotLightRichLayout.Op in layout.ops:
		if op.kind == &"cell" and op.rect.has_point(logical):
			cell_selected.emit(op.cell_row, op.cell_column)
			accept_event()
			return

func _resize_axis(rect: Rect2, point: Vector2, margin: float) -> int:
	if absf(point.x - rect.end.x) <= margin:
		return 0
	if absf(point.y - rect.end.y) <= margin:
		return 1
	return -1

func _schedule_math_retry() -> void:
	if _math_retry != null and layout != null and (layout.has_pending_math() or layout.has_unrequested_math(_service)) and _math_retry.is_stopped():
		if is_inside_tree():
			_math_retry.start()
		else:
			_math_retry.start.call_deferred()

func _poll_math() -> void:
	if layout == null:
		return
	var changed: bool = layout.poll_math()
	if layout.has_unrequested_math(_service):
		changed = layout.prepare_math(_service, 8) > 0 or changed
	if changed:
		queue_redraw()
	_schedule_math_retry()

func _texture_ready(key: String) -> void:
	if layout != null and layout.accept_texture(key):
		queue_redraw()

func _backend_changed() -> void:
	if layout != null:
		layout.reset_pending()
		layout.prepare_math(_service, NotLightRichLayout.MAX_MATH)
		queue_redraw()
		_schedule_math_retry()

func _disconnect_service() -> void:
	if is_instance_valid(_service):
		if _service.texture_ready.is_connected(_texture_ready):
			_service.texture_ready.disconnect(_texture_ready)
		if _service.backend_status_changed.is_connected(_backend_changed):
			_service.backend_status_changed.disconnect(_backend_changed)

func _exit_tree() -> void:
	_disconnect_service()


func configure_image_cache(cache: ImageAssetCache) -> void:
	if is_instance_valid(_image_cache) and _image_cache.texture_ready.is_connected(_image_ready):
		_image_cache.texture_ready.disconnect(_image_ready)
		if _image_cache.texture_failed.is_connected(_image_failed):
			_image_cache.texture_failed.disconnect(_image_failed)
	_image_cache = cache
	if _image_cache != null:
		_image_cache.texture_ready.connect(_image_ready)
		_image_cache.texture_failed.connect(_image_failed)
		if layout != null:
			layout.prepare_images(_image_cache, NotLightRichLayout.MAX_IMAGES)
			queue_redraw()

func _image_ready(id: String) -> void:
	if layout != null:
		layout.accept_image(_image_cache, id)
		call_deferred("_continue_images")

func _image_failed(_id: String, _message: String) -> void:
	call_deferred("_continue_images")

func _continue_images() -> void:
	if layout != null and is_instance_valid(_image_cache):
		layout.prepare_images(_image_cache, NotLightRichLayout.MAX_IMAGES)
		queue_redraw()
