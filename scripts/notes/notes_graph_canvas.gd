# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotesGraphCanvas
extends Control

signal note_open_requested(note_id: String)
signal selection_changed(note_id: String)
signal relation_create_requested(source_note_id: String, target_note_id: String)
signal relation_remove_requested(source_note_id: String, target_note_id: String)
signal node_open_requested(node_id: String)
signal node_selection_changed(node_id: String)
signal node_hover_changed(node_id: String)
signal node_position_changed(node_id: String, position: Vector2)
signal layout_positions_changed(positions: Dictionary)
signal edge_create_requested(source_id: String, target_id: String)
signal edge_remove_requested(source_id: String, target_id: String)
signal cursor_navigation_changed(enabled: bool)
signal link_mode_changed(enabled: bool)

const SCOPE_GLOBAL: int = 0
const SCOPE_LOCAL: int = 1
const MIN_ZOOM: float = 0.055
const MAX_ZOOM: float = 3.4
const ZOOM_STEP: float = 1.10
const TRACKPAD_WHEEL_PAN_PIXELS: float = 46.0
const GESTURE_PAN_MULTIPLIER: float = 1.0
const CAMERA_RESPONSE: float = 10.5
const CAMERA_POSITION_EPSILON_SQUARED: float = 0.0004
const CAMERA_ZOOM_EPSILON: float = 0.0002
const CONNECTION_PICK_DISTANCE: float = 9.0
const MAX_VISIBLE_NODES: int = 6500
const MAX_VISIBLE_EDGES: int = 14000
const MAX_PICK_EDGES: int = 3200
const DOT_GRID_STEP: float = 84.0
const NODE_DRAG_THRESHOLD_PIXELS: float = 5.0
const RESET_LAYOUT_DURATION_SECONDS: float = 0.62
const MAX_RESET_ANIMATED_NODES: int = 1800
const RESET_ERUPTION_RADIUS: float = 24.0
const THUMBNAIL_MIN_ZOOM: float = 0.42
const THUMBNAIL_ASPECT: float = 1.28
const SPATIAL_RING_COUNT: int = 4
const SPATIAL_RING_SEGMENTS: int = 112

var repository: NoteRepository
var app_settings: AppSettingsStore
var model: NotesGraphModel = NotesGraphModel.new()
var camera_position: Vector2 = Vector2.ZERO
var zoom: float = 1.0
var _target_camera_position: Vector2 = Vector2.ZERO
var _target_zoom: float = 1.0
var selected_index: int = -1
var hovered_index: int = -1
var _panning: bool = false
var _pan_start_screen: Vector2 = Vector2.ZERO
var _pan_start_camera: Vector2 = Vector2.ZERO
var _connecting_from: int = -1
var _drag_candidate_index: int = -1
var _dragging_index: int = -1
var _drag_press_screen: Vector2 = Vector2.ZERO
var _drag_offset_world: Vector2 = Vector2.ZERO
var _layout_animation_active: bool = false
var _layout_animation_elapsed: float = 0.0
var _layout_animation_starts: PackedVector2Array = PackedVector2Array()
var _layout_animation_targets: PackedVector2Array = PackedVector2Array()
var _connection_pointer: Vector2 = Vector2.ZERO
var _positions: Dictionary = {}
var _font: Font
var _scope: int = SCOPE_GLOBAL
var _local_center_id: String = ""
var _local_hops: int = 2
var _snapshot_truncated: bool = false
var _external_snapshot_mode: bool = false
var _external_snapshot: Dictionary = {}
var _cursor_navigation: CursorSpatialNavigation = CursorSpatialNavigation.new()
var _text_namespace: String = "notes.graph"
var _hint_key: String = "notes.graph.hint"
var _lod_key: String = "notes.graph.lod"
var _empty_title_key: String = "notes.graph.empty_title"
var _empty_body_key: String = "notes.graph.empty_body"
var _interaction_suspended: bool = false
var _link_mode_enabled: bool = false
var _link_source_index: int = -1
var _pending_link_target_index: int = -1
var _link_decision_pie: GestureDecisionPie
var _gesture_open_armed: bool = false
var _node_thumbnails: Dictionary = {}
var _thumbnail_mode_enabled: bool = false
var _visual_time: float = 0.0
var _zoom_value_overlay: GestureValueOverlay
var _zoom_gesture_original: float = 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	_font = ThemeDB.fallback_font
	NotLightL10n.connect_locale_changed(_on_locale_changed)
	_cursor_navigation.configure(Vector2.ONE, 90.0, 1080.0, 0.22, 1.65)
	_cursor_navigation.set_enabled(false)
	_link_decision_pie = GestureDecisionPie.new()
	_link_decision_pie.confirmed.connect(_confirm_link_gesture)
	_link_decision_pie.cancelled.connect(_cancel_link_gesture)
	add_child(_link_decision_pie)
	_zoom_value_overlay = GestureValueOverlay.new()
	_zoom_value_overlay.name = "GraphZoomGestureValueOverlay"
	_zoom_value_overlay.value_previewed.connect(_on_zoom_gesture_previewed)
	_zoom_value_overlay.value_committed.connect(_on_zoom_gesture_committed)
	_zoom_value_overlay.value_cancelled.connect(_on_zoom_gesture_cancelled)
	add_child(_zoom_value_overlay)
	set_process(false)


func set_text_namespace(text_namespace: String) -> void:
	var clean_namespace: String = text_namespace.strip_edges()
	_text_namespace = clean_namespace if not clean_namespace.is_empty() else "notes.graph"
	if _text_namespace == "resource_graph":
		_hint_key = "resource_graph.hint"
		_lod_key = "resource_graph.lod"
		_empty_title_key = "resource_graph.empty_title"
		_empty_body_key = "resource_graph.empty_body"
	else:
		_hint_key = "notes.graph.hint"
		_lod_key = "notes.graph.lod"
		_empty_title_key = "notes.graph.empty_title"
		_empty_body_key = "notes.graph.empty_body"
	queue_redraw()


func set_external_snapshot(snapshot: Dictionary, preserve_positions: bool = true) -> void:
	_external_snapshot_mode = true
	_external_snapshot = snapshot.duplicate(true)
	_scope = SCOPE_GLOBAL
	_local_center_id = ""
	_rebuild(preserve_positions)


func clear_external_snapshot_mode() -> void:
	_external_snapshot_mode = false
	_external_snapshot.clear()


func set_interaction_suspended(suspended: bool) -> void:
	_interaction_suspended = suspended
	_cursor_navigation.set_input_suspended(suspended)
	mouse_filter = Control.MOUSE_FILTER_IGNORE if suspended else Control.MOUSE_FILTER_STOP
	if suspended:
		_panning = false
		_cancel_node_drag(false)
		_connecting_from = -1
		_link_source_index = -1
		_pending_link_target_index = -1
		if _link_decision_pie != null:
			_link_decision_pie.close()
		if _zoom_value_overlay != null and _zoom_value_overlay.is_open():
			_zoom_value_overlay.close_without_signal()
		_gesture_open_armed = false
		set_process(false)
	elif _cursor_navigation.enabled or _layout_animation_active or not camera_position.is_equal_approx(_target_camera_position) or not is_equal_approx(zoom, _target_zoom):
		set_process(true)



func get_hovered_node_id() -> String:
	return model.get_node_id(hovered_index) if hovered_index >= 0 else ""


func get_selected_node_id() -> String:
	return model.get_node_id(selected_index) if selected_index >= 0 else ""


func get_interaction_node_id() -> String:
	var hovered: String = get_hovered_node_id()
	return hovered if not hovered.is_empty() else get_selected_node_id()


func set_link_mode_enabled(enabled: bool) -> void:
	if _link_mode_enabled == enabled:
		return
	_link_mode_enabled = enabled
	_link_source_index = -1
	_pending_link_target_index = -1
	if _link_decision_pie != null:
		_link_decision_pie.close()
	_connecting_from = -1
	_cancel_node_drag(false)
	link_mode_changed.emit(enabled)
	queue_redraw()


func toggle_link_mode() -> bool:
	set_link_mode_enabled(not _link_mode_enabled)
	return _link_mode_enabled


func start_link_from_node(node_id: String) -> bool:
	var clean_id: String = node_id.strip_edges()
	var index: int = model.get_index(clean_id)
	if clean_id.is_empty() or index < 0:
		return false
	if not _link_mode_enabled:
		set_link_mode_enabled(true)
	_link_source_index = index
	_connecting_from = -1
	_set_selected_index(index, true)
	queue_redraw()
	return true


func is_link_mode_enabled() -> bool:
	return _link_mode_enabled


func has_link_source() -> bool:
	return _link_mode_enabled and _link_source_index >= 0 and _link_source_index < model.size()


func is_link_confirmation_ready() -> bool:
	return has_link_source() and _pending_link_target_index >= 0 and _pending_link_target_index != _link_source_index


func set_thumbnail_mode_enabled(enabled: bool) -> void:
	if _thumbnail_mode_enabled == enabled:
		return
	_thumbnail_mode_enabled = enabled
	queue_redraw()


func is_thumbnail_mode_enabled() -> bool:
	return _thumbnail_mode_enabled


func set_node_thumbnail(node_id: String, texture: Texture2D) -> void:
	var clean_id: String = node_id.strip_edges()
	if clean_id.is_empty():
		return
	if texture == null:
		_node_thumbnails.erase(clean_id)
	else:
		_node_thumbnails[clean_id] = texture
	queue_redraw()


func clear_node_thumbnails() -> void:
	_node_thumbnails.clear()
	queue_redraw()


func visible_node_ids(maximum_count: int = 96) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	if model.size() <= 0 or size.x <= 1.0 or size.y <= 1.0:
		return result
	var candidates: PackedInt32Array = model.query_rect(_visible_graph_rect().grow(NotesGraphModel.NODE_CULL_MARGIN))
	var bounded: PackedInt32Array = _bounded_indices(candidates, maxi(1, maximum_count))
	for index: int in bounded:
		result.append(model.get_node_id(index))
	return result

func action_adjust_zoom() -> bool:
	if _zoom_value_overlay == null or _interaction_suspended:
		return false
	_zoom_gesture_original = _target_zoom
	_zoom_value_overlay.open_value(
		"spatial_navigation.zoom_title",
		MIN_ZOOM * 100.0,
		MAX_ZOOM * 100.0,
		1.0,
		_target_zoom * 100.0,
		"ui.format.percent_zero"
	)
	return true


func is_value_gesture_active() -> bool:
	return _zoom_value_overlay != null and _zoom_value_overlay.is_open()


func target_zoom() -> float:
	return _target_zoom


func _on_zoom_gesture_previewed(value: float) -> void:
	_zoom_target_at(size * 0.5, value / 100.0)


func _on_zoom_gesture_committed(value: float) -> void:
	_zoom_target_at(size * 0.5, value / 100.0)
	_zoom_gesture_original = _target_zoom


func _on_zoom_gesture_cancelled(_original_value: float) -> void:
	_zoom_target_at(size * 0.5, _zoom_gesture_original)


func set_cursor_navigation_enabled(enabled: bool) -> void:
	if _cursor_navigation.enabled == enabled:
		return
	_cursor_navigation.set_enabled(enabled)
	_gesture_open_armed = false
	_cancel_node_drag(false)
	cursor_navigation_changed.emit(enabled)
	set_process(enabled or _layout_animation_active or not camera_position.is_equal_approx(_target_camera_position) or not is_equal_approx(zoom, _target_zoom))
	queue_redraw()


func toggle_cursor_navigation() -> bool:
	set_cursor_navigation_enabled(not _cursor_navigation.enabled)
	return _cursor_navigation.enabled


func is_cursor_navigation_enabled() -> bool:
	return _cursor_navigation.enabled


func set_cursor_navigation_speed_scale(value: float) -> void:
	_cursor_navigation.set_speed_scale(value)


func configure_cursor_navigation_settings(settings: AppSettingsStore) -> void:
	if app_settings != null and app_settings.settings_changed.is_connected(_on_cursor_navigation_settings_changed):
		app_settings.settings_changed.disconnect(_on_cursor_navigation_settings_changed)
	app_settings = settings
	if app_settings != null:
		if not app_settings.settings_changed.is_connected(_on_cursor_navigation_settings_changed):
			app_settings.settings_changed.connect(_on_cursor_navigation_settings_changed)
		_apply_cursor_navigation_settings(app_settings.get_snapshot())
	else:
		_cursor_navigation.set_speed_scale(AppSettingsStore.DEFAULT_SPATIAL_LIBRARY_SCROLL_SPEED)


func configure(note_repository: NoteRepository, settings: AppSettingsStore = null) -> void:
	_external_snapshot_mode = false
	_external_snapshot.clear()
	if repository != null:
		if repository.relation_index_changed.is_connected(_on_repository_changed):
			repository.relation_index_changed.disconnect(_on_repository_changed)
		if repository.notes_changed.is_connected(_on_repository_changed):
			repository.notes_changed.disconnect(_on_repository_changed)
	repository = note_repository
	configure_cursor_navigation_settings(settings)
	if repository != null:
		if not repository.relation_index_changed.is_connected(_on_repository_changed):
			repository.relation_index_changed.connect(_on_repository_changed)
		if not repository.notes_changed.is_connected(_on_repository_changed):
			repository.notes_changed.connect(_on_repository_changed)
	_target_camera_position = camera_position
	_target_zoom = zoom
	_rebuild(false)


func set_global_scope() -> void:
	if _scope == SCOPE_GLOBAL:
		return
	_scope = SCOPE_GLOBAL
	_local_center_id = ""
	_snapshot_truncated = false
	_rebuild(false)
	call_deferred("fit_all")


func set_local_scope(note_id: String, hops: int = 2) -> void:
	var clean_id: String = note_id.strip_edges()
	if repository == null or clean_id.is_empty() or not repository.contains(clean_id):
		return
	var safe_hops: int = clampi(hops, 1, 3)
	var changed: bool = _scope != SCOPE_LOCAL or _local_center_id != clean_id or _local_hops != safe_hops
	_scope = SCOPE_LOCAL
	_local_center_id = clean_id
	_local_hops = safe_hops
	if changed:
		_rebuild(false)
		selected_index = model.get_index(clean_id)
		call_deferred("fit_all")
	else:
		focus_note(clean_id, false)


func set_local_hops(hops: int) -> void:
	var safe_hops: int = clampi(hops, 1, 3)
	if _local_hops == safe_hops:
		return
	_local_hops = safe_hops
	if _scope == SCOPE_LOCAL and not _local_center_id.is_empty():
		_rebuild(false)
		selected_index = model.get_index(_local_center_id)
		call_deferred("fit_all")


func is_local_scope() -> bool:
	return _scope == SCOPE_LOCAL


func get_local_hops() -> int:
	return _local_hops


func get_local_center_id() -> String:
	return _local_center_id


func get_graph_summary() -> Dictionary:
	var relation_counts: Dictionary = model.relation_counts()
	return {
		"nodes": model.size(),
		"edges": model.edge_count(),
		"textual_edges": int(relation_counts.get("textual", 0)),
		"explicit_edges": int(relation_counts.get("explicit", 0)),
		"mixed_edges": int(relation_counts.get("mixed", 0)),
		"local": _scope == SCOPE_LOCAL,
		"hops": _local_hops,
		"truncated": _snapshot_truncated,
	}


func focus_note(note_id: String, emit_selection: bool = true) -> void:
	var index: int = model.get_index(note_id)
	if index < 0:
		if _scope == SCOPE_LOCAL and repository != null and repository.contains(note_id):
			set_local_scope(note_id, _local_hops)
			index = model.get_index(note_id)
		if index < 0:
			return
	selected_index = index
	_target_camera_position = model.positions[index]
	set_process(true)
	if emit_selection:
		selection_changed.emit(note_id)
		node_selection_changed.emit(note_id)
	queue_redraw()


func fit_all() -> void:
	if model.size() <= 0 or size.x <= 1.0 or size.y <= 1.0:
		camera_position = Vector2.ZERO
		_target_camera_position = Vector2.ZERO
		zoom = 1.0
		_target_zoom = 1.0
		queue_redraw()
		return
	var bounds: Rect2 = model.get_node_rect(0)
	for index: int in range(1, model.size()):
		bounds = bounds.merge(model.get_node_rect(index))
	_target_camera_position = bounds.get_center()
	var available: Vector2 = Vector2(maxf(1.0, size.x - 96.0), maxf(1.0, size.y - 96.0))
	var fit_x: float = available.x / maxf(bounds.size.x, 1.0)
	var fit_y: float = available.y / maxf(bounds.size.y, 1.0)
	_target_zoom = clampf(minf(fit_x, fit_y), MIN_ZOOM, 1.45 if _scope == SCOPE_LOCAL else 1.20)
	set_process(true)



func reset_layout(animate: bool = true) -> void:
	if model.size() <= 0:
		return
	_cancel_node_drag(false)
	var target_by_id: Dictionary = model.build_reset_layout()
	if target_by_id.is_empty():
		return
	if not animate or model.size() > MAX_RESET_ANIMATED_NODES:
		model.apply_positions(target_by_id)
		_positions = model.export_positions()
		layout_positions_changed.emit(_positions.duplicate(true))
		_layout_animation_active = false
		queue_redraw()
		call_deferred("fit_all")
		return
	_layout_animation_starts = PackedVector2Array()
	_layout_animation_targets = PackedVector2Array()
	for index: int in range(model.size()):
		var note_id: String = model.get_note_id(index)
		var target_value: Variant = target_by_id.get(note_id, model.positions[index])
		var target: Vector2 = model.positions[index]
		if target_value is Vector2:
			target = target_value as Vector2
		var direction: Vector2 = target.normalized() if not target.is_zero_approx() else Vector2.RIGHT.rotated(float(index) * 2.399963229728653)
		var start: Vector2 = direction * minf(RESET_ERUPTION_RADIUS, target.length() * 0.12)
		_layout_animation_starts.append(start)
		_layout_animation_targets.append(target)
		model.positions[index] = start
	model.rebuild_spatial_index()
	_layout_animation_elapsed = 0.0
	_layout_animation_active = true
	camera_position = Vector2.ZERO
	_target_camera_position = Vector2.ZERO
	set_process(true)
	queue_redraw()


func _cancel_node_drag(resolve_overlap: bool = true) -> void:
	if _dragging_index >= 0 and resolve_overlap and _dragging_index < model.size():
		var resolved: Vector2 = model.resolve_non_overlapping_position(_dragging_index, model.positions[_dragging_index])
		model.set_position(_dragging_index, resolved)
	_drag_candidate_index = -1
	_dragging_index = -1
	mouse_default_cursor_shape = Control.CURSOR_ARROW


func _gui_input(event: InputEvent) -> void:
	if _interaction_suspended:
		return
	if _link_decision_pie != null and _link_decision_pie.is_active():
		if _link_decision_pie.handle_input(event):
			accept_event()
			return
	if event is InputEventMagnifyGesture:
		var magnify: InputEventMagnifyGesture = event as InputEventMagnifyGesture
		var factor: float = pow(maxf(magnify.factor, 0.01), _zoom_sensitivity())
		_zoom_target_at(magnify.position, _target_zoom * factor)
		accept_event()
		return
	if event is InputEventPanGesture:
		var pan: InputEventPanGesture = event as InputEventPanGesture
		_pan_target_by_screen_delta(pan.delta * GESTURE_PAN_MULTIPLIER * _camera_sensitivity())
		accept_event()
		return
	if event is InputEventMouseButton:
		_handle_mouse_button(event as InputEventMouseButton)
	elif event is InputEventMouseMotion:
		_handle_mouse_motion(event as InputEventMouseMotion)
	elif event is InputEventKey:
		_handle_key(event as InputEventKey)


func _handle_mouse_button(event: InputEventMouseButton) -> void:
	if event.pressed and _handle_wheel(event):
		accept_event()
		return
	if (
		event.button_index == MOUSE_BUTTON_RIGHT
		and event.pressed
		and (event.ctrl_pressed or event.meta_pressed)
	):
		var edge_index: int = _hit_edge(event.position)
		if edge_index >= 0 and edge_index < model.edge_count():
			var flags: int = int(model.edge_flags[edge_index]) if edge_index < model.edge_flags.size() else 0
			if (flags & NotesGraphModel.EDGE_EXPLICIT) != 0:
				var source: int = int(model.source_indices[edge_index])
				var target: int = int(model.target_indices[edge_index])
				relation_remove_requested.emit(model.get_note_id(source), model.get_note_id(target))
				edge_remove_requested.emit(model.get_node_id(source), model.get_node_id(target))
				accept_event()
				return
	var pointer_pan: bool = event.button_index == MOUSE_BUTTON_MIDDLE or event.button_index == MOUSE_BUTTON_RIGHT
	if pointer_pan:
		if event.pressed:
			_panning = true
			_pan_start_screen = event.position
			_pan_start_camera = _target_camera_position
		else:
			_panning = false
		accept_event()
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	var world: Vector2 = screen_to_graph(event.position)
	var hit: int = model.hit_test(world)
	if event.pressed:
		grab_focus()
		if event.shift_pressed and hit >= 0:
			_cancel_node_drag(false)
			_connecting_from = hit
			_connection_pointer = world
			_set_selected_index(hit, true)
			queue_redraw()
			accept_event()
			return
		if _link_mode_enabled:
			_handle_link_mode_click(hit)
			accept_event()
			return
		if _cursor_navigation.enabled:
			# In motor-navigation mode LMB becomes an open gesture instead of a node
			# drag. Hold anywhere, acquire a node by hover, release to open it. Freeze
			# cursor navigation to regain conventional click/drag manipulation.
			_gesture_open_armed = true
			if hit >= 0:
				_set_hovered_index(hit)
				_set_selected_index(hit, true)
			queue_redraw()
			accept_event()
			return
		if hit >= 0:
			_set_selected_index(hit, true)
			_drag_candidate_index = hit
			_dragging_index = -1
			_drag_press_screen = event.position
			_drag_offset_world = model.positions[hit] - world
			if event.double_click:
				_cancel_node_drag(false)
				_emit_open(hit)
		else:
			_cancel_node_drag(false)
			_set_selected_index(-1, true)
		queue_redraw()
		accept_event()
		return
	if _gesture_open_armed:
		_gesture_open_armed = false
		var open_index: int = hovered_index if hovered_index >= 0 else hit
		if open_index >= 0:
			_set_selected_index(open_index, true)
			_emit_open(open_index)
		queue_redraw()
		accept_event()
		return
	if _connecting_from >= 0:
		var target: int = model.hit_test(world)
		if target >= 0 and target != _connecting_from:
			_emit_relation_create(_connecting_from, target)
		_connecting_from = -1
	elif _dragging_index >= 0:
		var moved_index: int = _dragging_index
		var resolved: Vector2 = model.resolve_non_overlapping_position(moved_index, model.positions[moved_index])
		model.set_position(moved_index, resolved)
		_positions = model.export_positions()
		node_position_changed.emit(model.get_node_id(moved_index), resolved)
	_cancel_node_drag(false)
	queue_redraw()
	accept_event()


func _handle_link_mode_click(hit: int) -> void:
	_pending_link_target_index = -1
	if _link_decision_pie != null:
		_link_decision_pie.close()
	if hit < 0:
		_link_source_index = -1
		queue_redraw()
		return
	_set_selected_index(hit, true)
	if _link_source_index < 0:
		_link_source_index = hit
		queue_redraw()
		return
	if hit == _link_source_index:
		_link_source_index = -1
		queue_redraw()
		return
	_emit_relation_create(_link_source_index, hit)
	_link_source_index = -1
	queue_redraw()


func _confirm_link_gesture() -> void:
	if not is_link_confirmation_ready():
		return
	var source_index: int = _link_source_index
	var target_index: int = _pending_link_target_index
	_emit_relation_create(source_index, target_index)
	# Gesture-only link chaining: the confirmed target becomes the next source.
	# Conventional click linking remains one-shot, so the expert path gains speed
	# without surprising users of the visible UI.
	_link_source_index = target_index
	_pending_link_target_index = -1
	_set_selected_index(target_index, true)
	queue_redraw()


func _cancel_link_gesture() -> void:
	# Cancel is an exit gesture for the whole linking modal state. This remains
	# available even when there is no source/hover target, so the decision trigger never becomes
	# a dead key merely because the pointer is over empty graph space.
	set_link_mode_enabled(false)


func _emit_relation_create(source_index: int, target_index: int) -> void:
	if source_index < 0 or target_index < 0 or source_index == target_index:
		return
	relation_create_requested.emit(model.get_note_id(source_index), model.get_note_id(target_index))
	edge_create_requested.emit(model.get_node_id(source_index), model.get_node_id(target_index))


func _emit_open(index: int) -> void:
	if index < 0 or index >= model.size():
		return
	note_open_requested.emit(model.get_note_id(index))
	node_open_requested.emit(model.get_node_id(index))


func _set_selected_index(index: int, emit_signal: bool) -> void:
	var normalized: int = index if index >= 0 and index < model.size() else -1
	selected_index = normalized
	if emit_signal:
		var node_id: String = model.get_node_id(normalized) if normalized >= 0 else ""
		selection_changed.emit(node_id)
		node_selection_changed.emit(node_id)


func _set_hovered_index(index: int) -> void:
	var normalized: int = index if index >= 0 and index < model.size() else -1
	if hovered_index == normalized:
		return
	hovered_index = normalized
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hovered_index >= 0 else Control.CURSOR_ARROW
	node_hover_changed.emit(model.get_node_id(hovered_index) if hovered_index >= 0 else "")
	if hovered_index >= 0:
		set_process(true)
	queue_redraw()


func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
	var world: Vector2 = screen_to_graph(event.position)
	if _link_mode_enabled and _link_source_index >= 0:
		var candidate: int = model.hit_test(world)
		_pending_link_target_index = candidate if candidate >= 0 and candidate != _link_source_index else -1
		_set_hovered_index(candidate)
		queue_redraw()
	if _panning:
		var pointer_delta: Vector2 = (event.position - _pan_start_screen) * _camera_sensitivity()
		_target_camera_position = _pan_start_camera - pointer_delta / maxf(_target_zoom, 0.001)
		set_process(true)
		accept_event()
		return
	if _connecting_from >= 0:
		_connection_pointer = world
		_set_hovered_index(model.hit_test(world))
		queue_redraw()
		accept_event()
		return
	if _drag_candidate_index >= 0 and not _cursor_navigation.enabled and not _link_mode_enabled:
		if _dragging_index < 0 and event.position.distance_to(_drag_press_screen) >= NODE_DRAG_THRESHOLD_PIXELS:
			_dragging_index = _drag_candidate_index
			mouse_default_cursor_shape = Control.CURSOR_MOVE
		if _dragging_index >= 0:
			model.set_position(_dragging_index, world + _drag_offset_world)
			_set_hovered_index(_dragging_index)
			queue_redraw()
			accept_event()
			return
	var next_hover: int = model.hit_test(world)
	_set_hovered_index(next_hover)
	# Spatial navigation turns hover into the current motor target. Conventional
	# graph interaction remains click-to-select when cursor navigation is frozen.
	if _cursor_navigation.enabled and next_hover >= 0 and next_hover != selected_index:
		_set_selected_index(next_hover, true)
	if _gesture_open_armed and next_hover >= 0:
		_set_selected_index(next_hover, true)


func _handle_key(event: InputEventKey) -> void:
	if _link_mode_enabled and _link_decision_pie != null:
		var gesture_bindings: InteractionGestureBindings = InteractionConfigCatalog.gesture_bindings()
		if gesture_bindings.matches_decision_trigger(event):
			# Link Mode owns the configured decision trigger even over empty graph space. With a valid target,
			# ↑ confirms and ↓ cancels. Without a target, confirmation is disabled
			# and a short trigger tap/release itself becomes a quick exit affordance.
			var confirmation_ready: bool = is_link_confirmation_ready()
			_link_decision_pie.set_choice_availability(confirmation_ready, true)
			if _link_decision_pie.handle_input(event):
				if not event.pressed and not confirmation_ready and _link_mode_enabled:
					set_link_mode_enabled(false)
				accept_event()
				return
	if not event.pressed or event.echo:
		return
	if event.keycode == KEY_F:
		fit_all()
		accept_event()
	elif event.keycode == KEY_C and not event.ctrl_pressed and not event.meta_pressed and not event.alt_pressed:
		toggle_cursor_navigation()
		accept_event()
	elif event.keycode == KEY_L and not event.ctrl_pressed and not event.meta_pressed and not event.alt_pressed:
		toggle_link_mode()
		accept_event()
	elif event.keycode == KEY_ENTER and selected_index >= 0:
		_emit_open(selected_index)
		accept_event()
	elif event.keycode == KEY_ESCAPE:
		if _link_mode_enabled:
			set_link_mode_enabled(false)
		else:
			_connecting_from = -1
			_link_source_index = -1
			_pending_link_target_index = -1
			if _link_decision_pie != null:
				_link_decision_pie.close()
		_gesture_open_armed = false
		_cancel_node_drag(true)
		queue_redraw()
		accept_event()


func _draw() -> void:
	_draw_background()
	if model.size() <= 0:
		_draw_empty_state()
		return
	var visible_graph: Rect2 = _visible_graph_rect().grow(NotesGraphModel.NODE_CULL_MARGIN)
	var all_visible_nodes: PackedInt32Array = model.query_rect(visible_graph)
	var visible_nodes: PackedInt32Array = _bounded_indices(all_visible_nodes, MAX_VISIBLE_NODES)
	var visible_set: Dictionary = {}
	for index: int in visible_nodes:
		visible_set[index] = true
	var visible_edges: PackedInt32Array = _bounded_indices(model.query_edges_for_nodes(visible_nodes), MAX_VISIBLE_EDGES)
	_draw_edges(visible_set, visible_edges)
	for index: int in visible_nodes:
		_draw_node(index)
	if _connecting_from >= 0 and _connecting_from < model.size():
		var start: Vector2 = graph_to_screen(model.positions[_connecting_from])
		var finish: Vector2 = graph_to_screen(_connection_pointer)
		draw_dashed_line(start, finish, NotLightTheme.semantic_color("accent"), 2.0, 7.0, true, true)
	if _link_source_index >= 0 and _link_source_index < model.size():
		var link_start: Vector2 = graph_to_screen(model.positions[_link_source_index])
		var link_finish: Vector2 = get_local_mouse_position()
		if _pending_link_target_index >= 0 and _pending_link_target_index < model.size():
			link_finish = graph_to_screen(model.positions[_pending_link_target_index])
		draw_dashed_line(link_start, link_finish, Color(NotLightTheme.semantic_color("accent"), 0.88), 2.4, 8.0, true, true)
	_draw_interaction_hint(all_visible_nodes.size(), visible_nodes.size())


func _draw_background() -> void:
	var background: Color = NotLightTheme.semantic_color("board_background")
	draw_rect(Rect2(Vector2.ZERO, size), background, true)
	_draw_spatial_horizon()
	if zoom < 0.34:
		return
	var step: float = DOT_GRID_STEP * zoom
	if step < 18.0:
		return
	var center: Vector2 = size * 0.5 - camera_position * zoom
	var start_x: float = fmod(center.x, step)
	var start_y: float = fmod(center.y, step)
	var dot_color: Color = Color(NotLightTheme.semantic_color("border"), 0.42)
	var y: float = start_y
	while y < size.y:
		var x: float = start_x
		while x < size.x:
			draw_circle(Vector2(x, y), 1.15, dot_color, true)
			x += step
		y += step


func _draw_edges(visible_set: Dictionary, edge_indices: PackedInt32Array) -> void:
	var textual_lines: PackedVector2Array = PackedVector2Array()
	var explicit_lines: PackedVector2Array = PackedVector2Array()
	var combined_lines: PackedVector2Array = PackedVector2Array()
	for edge_index: int in edge_indices:
		var source: int = int(model.source_indices[edge_index])
		var target: int = int(model.target_indices[edge_index])
		if not visible_set.has(source) and not visible_set.has(target):
			continue
		var start: Vector2 = graph_to_screen(model.positions[source])
		var finish: Vector2 = graph_to_screen(model.positions[target])
		if finish.distance_squared_to(start) < 1.0:
			continue
		var flags: int = int(model.edge_flags[edge_index]) if edge_index < model.edge_flags.size() else 0
		if (flags & NotesGraphModel.EDGE_TEXTUAL) != 0 and (flags & NotesGraphModel.EDGE_EXPLICIT) != 0:
			combined_lines.append(start)
			combined_lines.append(finish)
		elif (flags & NotesGraphModel.EDGE_EXPLICIT) != 0:
			explicit_lines.append(start)
			explicit_lines.append(finish)
		else:
			textual_lines.append(start)
			textual_lines.append(finish)
	if not textual_lines.is_empty():
		draw_multiline(textual_lines, Color(NotLightTheme.semantic_color("text_muted"), 0.31), 1.15, true)
	if not explicit_lines.is_empty():
		draw_multiline(explicit_lines, Color(NotLightTheme.semantic_color("accent"), 0.48), 1.55, true)
	if not combined_lines.is_empty():
		draw_multiline(combined_lines, Color(NotLightTheme.semantic_color("accent"), 0.72), 2.0, true)


func _draw_node(index: int) -> void:
	var center: Vector2 = graph_to_screen(model.positions[index])
	var radius: float = model.get_node_radius(index) * zoom
	if radius < 1.5:
		return
	var selected: bool = index == selected_index
	var hovered: bool = index == hovered_index
	var link_source: bool = index == _link_source_index
	var link_target: bool = index == _pending_link_target_index and _link_source_index >= 0
	var hop: int = model.get_hop(index)
	var accent: Color = NotLightTheme.semantic_color("accent")
	var fill: Color = NotLightTheme.semantic_color("surface")
	var border: Color = NotLightTheme.semantic_color("border_strong")
	if hop == 0:
		fill = accent
		border = accent
	elif hop == 1:
		fill = NotLightTheme.semantic_color("accent_soft")
		border = Color(accent, 0.74)
	elif hop == 2:
		fill = NotLightTheme.semantic_color("surface")
		border = Color(accent, 0.45)
	elif hop == 3:
		fill = NotLightTheme.semantic_color("surface_alt")
		border = NotLightTheme.semantic_color("border_strong")
	if hovered and hop != 0:
		fill = NotLightTheme.semantic_color("accent_soft")
	var pulse: float = 0.5 + sin(_visual_time * 4.0 + float(index) * 0.17) * 0.5
	if selected or hovered or link_source or link_target:
		var aura_radius: float = radius + (9.0 if hovered else 6.0) + pulse * (2.5 if hovered else 1.0)
		draw_arc(center, aura_radius, 0.0, TAU, 48, Color(accent, 0.46 if link_target else (0.30 if hovered else 0.18)), 1.4, true)
		if selected or link_source or link_target:
			draw_arc(center, radius + 3.0, -PI * 0.25, PI * 1.25, 48, accent, 2.2, true)
		_draw_node_crosshair(center, radius + 11.0, Color(accent, 0.82 if link_target else (0.34 if not link_source else 0.68)))
	var node_id: String = model.get_node_id(index)
	var texture_value: Variant = _node_thumbnails.get(node_id)
	var can_draw_thumbnail: bool = _thumbnail_mode_enabled and zoom >= THUMBNAIL_MIN_ZOOM and texture_value is Texture2D and model.get_kind(index) != AssetKinds.NOTE
	if can_draw_thumbnail:
		_draw_thumbnail_node(center, radius, texture_value as Texture2D, selected or hovered, accent, border)
	else:
		draw_circle(center, radius, fill, true)
		draw_circle(center, radius, border, false, 1.4 if not selected else 2.0, true)
		var center_dot: Color = NotLightTheme.semantic_color("text_on_accent") if hop == 0 else accent
		draw_circle(center, maxf(2.0, radius * 0.14), Color(center_dot, 0.88), true)
		var node_kind: int = model.get_kind(index)
		if node_kind != AssetKinds.NOTE and radius >= 11.0:
			var symbol: String = AssetKinds.symbol(node_kind)
			draw_string(_font, center + Vector2(-10.0, 5.0), symbol, HORIZONTAL_ALIGNMENT_CENTER, 20.0, 11, NotLightTheme.semantic_color("text"))
	if not _should_draw_label(index):
		return
	var title: String = model.get_title(index)
	var font_size: int = clampi(int(round(13.0 * clampf(zoom, 0.85, 1.35))), 11, 16)
	var label_width: float = 220.0 if hovered or selected else 190.0
	var baseline: Vector2 = center + Vector2(radius + 10.0, float(font_size) * 0.35)
	var outline: Color = Color(NotLightTheme.semantic_color("board_background"), 0.96)
	if hovered or selected:
		var label_height: float = float(font_size) + 12.0
		draw_rect(Rect2(baseline + Vector2(-5.0, -float(font_size) - 3.0), Vector2(label_width + 10.0, label_height)), Color(NotLightTheme.semantic_color("surface"), 0.84), true)
	draw_string_outline(_font, baseline, title, HORIZONTAL_ALIGNMENT_LEFT, label_width, font_size, 4, outline)
	draw_string(_font, baseline, title, HORIZONTAL_ALIGNMENT_LEFT, label_width, font_size, NotLightTheme.semantic_color("text"))


func _draw_thumbnail_node(center: Vector2, radius: float, texture: Texture2D, emphasized: bool, accent: Color, border: Color) -> void:
	var width: float = maxf(radius * 2.45, 42.0)
	var height: float = width / THUMBNAIL_ASPECT
	var rect: Rect2 = Rect2(center - Vector2(width, height) * 0.5, Vector2(width, height))
	draw_rect(rect.grow(3.0), Color(NotLightTheme.semantic_color("surface"), 0.96), true)
	var texture_size: Vector2 = texture.get_size()
	var scale: float = minf(rect.size.x / maxf(texture_size.x, 1.0), rect.size.y / maxf(texture_size.y, 1.0))
	var draw_size: Vector2 = texture_size * scale
	var texture_rect: Rect2 = Rect2(rect.get_center() - draw_size * 0.5, draw_size)
	draw_texture_rect(texture, texture_rect, false, Color.WHITE)
	draw_rect(rect.grow(3.0), accent if emphasized else border, false, 2.2 if emphasized else 1.2, true)


func _draw_node_crosshair(center: Vector2, radius: float, color: Color) -> void:
	var inner: float = maxf(3.0, radius - 3.0)
	var outer: float = radius + 4.0
	for direction: Vector2 in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
		draw_line(center + direction * inner, center + direction * outer, color, 1.0, true)


func _draw_spatial_horizon() -> void:
	if size.x < 320.0 or size.y < 240.0:
		return
	var accent: Color = NotLightTheme.semantic_color("accent")
	var center: Vector2 = size * 0.5
	var base_radius: float = minf(size.x, size.y) * 0.18
	for ring_index: int in range(SPATIAL_RING_COUNT):
		var radius: float = base_radius + float(ring_index) * minf(size.x, size.y) * 0.085
		var alpha: float = 0.065 - float(ring_index) * 0.010
		draw_arc(center, radius, -PI * 0.08, PI * 1.08, SPATIAL_RING_SEGMENTS, Color(accent, alpha), 1.0, true)
	for tick_index: int in range(32):
		var angle: float = TAU * float(tick_index) / 32.0
		var direction: Vector2 = Vector2.from_angle(angle)
		var inner: float = base_radius - (8.0 if tick_index % 4 == 0 else 4.0)
		var outer: float = base_radius + (8.0 if tick_index % 4 == 0 else 4.0)
		draw_line(center + direction * inner, center + direction * outer, Color(accent, 0.09), 1.0, true)
	if _cursor_navigation.enabled:
		var pointer: Vector2 = get_local_mouse_position()
		var direction: Vector2 = pointer - center
		if direction.length() > 8.0:
			var ray_end: Vector2 = center + direction.normalized() * minf(direction.length(), base_radius - 12.0)
			draw_line(center, ray_end, Color(accent, 0.14), 1.2, true)
		draw_arc(center, base_radius * 0.34, 0.0, TAU, 64, Color(accent, 0.10), 1.0, true)


func _should_draw_label(index: int) -> bool:
	if index == selected_index or index == hovered_index or model.get_hop(index) == 0:
		return true
	if _scope == SCOPE_LOCAL:
		return zoom >= 0.48 or model.get_hop(index) <= 1
	return zoom >= 0.78


func _draw_interaction_hint(total_visible: int, drawn_visible: int) -> void:
	if size.x < 520.0 or size.y < 180.0:
		return
	var hint_key: String = _hint_key
	if _link_mode_enabled:
		if _link_source_index >= 0:
			hint_key = "resource_graph.link_mode.source_armed_hint" if _text_namespace == "resource_graph" else "notes.graph.link_mode.source_armed_hint"
		else:
			hint_key = "resource_graph.link_mode.canvas_hint" if _text_namespace == "resource_graph" else "notes.graph.link_mode.canvas_hint"
	elif _cursor_navigation.enabled:
		hint_key = "resource_graph.cursor_open_hint" if _text_namespace == "resource_graph" else "notes.graph.cursor_open_hint"
	var hint: String = NotLightL10n.text(hint_key)
	if total_visible > drawn_visible:
		hint = NotLightL10n.text("ui.format.two_parts_spaced") % [hint, NotLightL10n.text(_lod_key, {"visible": drawn_visible, "total": total_visible})]
	draw_string(_font, Vector2(18.0, size.y - 18.0), hint, HORIZONTAL_ALIGNMENT_LEFT, maxf(1.0, size.x - 36.0), 12, Color(NotLightTheme.semantic_color("text_muted"), 0.86))


func _draw_empty_state() -> void:
	var title: String = NotLightL10n.text(_empty_title_key)
	var body: String = NotLightL10n.text(_empty_body_key)
	var center: Vector2 = size * 0.5
	draw_circle(center + Vector2(0.0, -54.0), 18.0, NotLightTheme.semantic_color("accent_soft"), true)
	draw_circle(center + Vector2(0.0, -54.0), 18.0, NotLightTheme.semantic_color("accent"), false, 1.5, true)
	draw_string(_font, center + Vector2(-150.0, -8.0), title, HORIZONTAL_ALIGNMENT_CENTER, 300.0, 18, NotLightTheme.semantic_color("text"))
	draw_string(_font, center + Vector2(-210.0, 22.0), body, HORIZONTAL_ALIGNMENT_CENTER, 420.0, 13, NotLightTheme.semantic_color("text_muted"))


func graph_to_screen(point: Vector2) -> Vector2:
	return (point - camera_position) * zoom + size * 0.5


func screen_to_graph(point: Vector2) -> Vector2:
	return camera_position + (point - size * 0.5) / maxf(zoom, 0.001)


func _visible_graph_rect() -> Rect2:
	return Rect2(screen_to_graph(Vector2.ZERO), size / maxf(zoom, 0.001))


func _process(delta: float) -> void:
	_visual_time += minf(maxf(delta, 0.0), 0.05)
	var layout_changed: bool = false
	if not _interaction_suspended and _cursor_navigation.is_input_active() and not _link_mode_enabled and not _panning and _dragging_index < 0 and _connecting_from < 0 and is_visible_in_tree():
		var travel: Vector2 = _cursor_navigation.displacement(get_local_mouse_position(), Rect2(Vector2.ZERO, size), delta)
		if not travel.is_zero_approx():
			_target_camera_position += travel / maxf(_target_zoom, 0.001)
	if _layout_animation_active:
		_layout_animation_elapsed += maxf(0.0, delta)
		var t: float = clampf(_layout_animation_elapsed / RESET_LAYOUT_DURATION_SECONDS, 0.0, 1.0)
		var eased: float = 1.0 - pow(1.0 - t, 3.0)
		var count: int = mini(model.size(), mini(_layout_animation_starts.size(), _layout_animation_targets.size()))
		for index: int in range(count):
			model.positions[index] = _layout_animation_starts[index].lerp(_layout_animation_targets[index], eased)
		model.rebuild_spatial_index()
		layout_changed = true
		if t >= 1.0:
			_layout_animation_active = false
			_positions = model.export_positions()
			layout_positions_changed.emit(_positions.duplicate(true))
			call_deferred("fit_all")
	var response: float = 1.0 - exp(-_camera_response() * delta)
	var previous_camera: Vector2 = camera_position
	var previous_zoom: float = zoom
	camera_position = camera_position.lerp(_target_camera_position, response)
	var safe_zoom: float = maxf(zoom, MIN_ZOOM)
	var safe_target_zoom: float = maxf(_target_zoom, MIN_ZOOM)
	zoom = exp(lerpf(log(safe_zoom), log(safe_target_zoom), response))
	var settled_camera: bool = camera_position.distance_squared_to(_target_camera_position) <= CAMERA_POSITION_EPSILON_SQUARED
	var settled_zoom: bool = absf(zoom - _target_zoom) <= CAMERA_ZOOM_EPSILON
	if settled_camera:
		camera_position = _target_camera_position
	if settled_zoom:
		zoom = _target_zoom
	if layout_changed or hovered_index >= 0 or _link_source_index >= 0 or not camera_position.is_equal_approx(previous_camera) or not is_equal_approx(zoom, previous_zoom):
		queue_redraw()
	if settled_camera and settled_zoom and not _layout_animation_active and not _cursor_navigation.enabled and hovered_index < 0 and _link_source_index < 0:
		set_process(false)


func _handle_wheel(event: InputEventMouseButton) -> bool:
	var is_vertical: bool = event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN
	var is_horizontal: bool = event.button_index == MOUSE_BUTTON_WHEEL_LEFT or event.button_index == MOUSE_BUTTON_WHEEL_RIGHT
	if not is_vertical and not is_horizontal:
		return false
	var factor: float = absf(event.factor)
	if factor <= 0.0001:
		factor = 1.0
	var mode: int = int(app_settings.input_mode) if app_settings != null else int(AppSettingsStore.InputMode.TRACKPAD)
	var modifier_zoom: bool = event.ctrl_pressed or event.meta_pressed
	if mode == int(AppSettingsStore.InputMode.MOUSE) or modifier_zoom:
		if not is_vertical:
			return false
		var direction: float = 1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
		_zoom_target_at(event.position, _target_zoom * pow(ZOOM_STEP, direction * factor * _zoom_sensitivity()))
		return true
	var delta: Vector2 = Vector2.ZERO
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			delta.y = TRACKPAD_WHEEL_PAN_PIXELS * factor
		MOUSE_BUTTON_WHEEL_DOWN:
			delta.y = -TRACKPAD_WHEEL_PAN_PIXELS * factor
		MOUSE_BUTTON_WHEEL_LEFT:
			delta.x = TRACKPAD_WHEEL_PAN_PIXELS * factor
		MOUSE_BUTTON_WHEEL_RIGHT:
			delta.x = -TRACKPAD_WHEEL_PAN_PIXELS * factor
	_pan_target_by_screen_delta(delta * _camera_sensitivity())
	return true


func _camera_response() -> float:
	if app_settings == null:
		return CAMERA_RESPONSE
	return clampf(float(app_settings.camera_speed), 3.0, 30.0)


func _camera_sensitivity() -> float:
	if app_settings == null:
		return 1.0
	return clampf(float(app_settings.camera_sensitivity), 0.25, 3.0)


func _zoom_sensitivity() -> float:
	if app_settings == null:
		return 1.0
	return clampf(float(app_settings.zoom_sensitivity), 0.25, 3.0)


func _pan_target_by_screen_delta(screen_delta: Vector2) -> void:
	if screen_delta.is_zero_approx():
		return
	_target_camera_position -= screen_delta / maxf(_target_zoom, 0.001)
	set_process(true)


func _zoom_target_at(screen_point: Vector2, requested_zoom: float) -> void:
	var safe_current: float = maxf(_target_zoom, MIN_ZOOM)
	var before: Vector2 = _target_camera_position + (screen_point - size * 0.5) / safe_current
	_target_zoom = clampf(requested_zoom, MIN_ZOOM, MAX_ZOOM)
	var after: Vector2 = _target_camera_position + (screen_point - size * 0.5) / maxf(_target_zoom, MIN_ZOOM)
	_target_camera_position += before - after
	set_process(true)


func _hit_edge(screen_point: Vector2) -> int:
	var visible_nodes: PackedInt32Array = model.query_rect(_visible_graph_rect().grow(NotesGraphModel.NODE_CULL_MARGIN))
	var candidates: PackedInt32Array = _bounded_indices(model.query_edges_for_nodes(visible_nodes), MAX_PICK_EDGES)
	for candidate_offset: int in range(candidates.size() - 1, -1, -1):
		var edge_index: int = int(candidates[candidate_offset])
		var source: int = int(model.source_indices[edge_index])
		var target: int = int(model.target_indices[edge_index])
		var start: Vector2 = graph_to_screen(model.positions[source])
		var finish: Vector2 = graph_to_screen(model.positions[target])
		if _distance_to_segment(screen_point, start, finish) <= CONNECTION_PICK_DISTANCE:
			return edge_index
	return -1


func _distance_to_segment(point: Vector2, a: Vector2, b: Vector2) -> float:
	var delta: Vector2 = b - a
	var length_squared: float = delta.length_squared()
	if length_squared <= 0.0001:
		return point.distance_to(a)
	var t: float = clampf((point - a).dot(delta) / length_squared, 0.0, 1.0)
	return point.distance_to(a + delta * t)


func _bounded_indices(source: PackedInt32Array, maximum_count: int) -> PackedInt32Array:
	if source.size() <= maximum_count:
		return source
	var result: PackedInt32Array = PackedInt32Array()
	var stride: float = float(source.size()) / float(maximum_count)
	for index: int in range(maximum_count):
		var source_index: int = mini(source.size() - 1, int(floor(float(index) * stride)))
		result.append(int(source[source_index]))
	return result


func _on_cursor_navigation_settings_changed(snapshot: Dictionary) -> void:
	_apply_cursor_navigation_settings(snapshot)


func _apply_cursor_navigation_settings(snapshot: Dictionary) -> void:
	var speed_scale: float = clampf(
		float(snapshot.get("spatial_library_scroll_speed", AppSettingsStore.DEFAULT_SPATIAL_LIBRARY_SCROLL_SPEED)),
		AppSettingsStore.MIN_SPATIAL_LIBRARY_SCROLL_SPEED,
		AppSettingsStore.MAX_SPATIAL_LIBRARY_SCROLL_SPEED
	)
	_cursor_navigation.set_speed_scale(speed_scale)


func _on_locale_changed(_locale: String) -> void:
	queue_redraw()


func _on_repository_changed() -> void:
	if _external_snapshot_mode:
		return
	if _scope == SCOPE_LOCAL and (repository == null or not repository.contains(_local_center_id)):
		_scope = SCOPE_GLOBAL
		_local_center_id = ""
	_rebuild(true)


func _rebuild(preserve_positions: bool = true) -> void:
	_cancel_node_drag(false)
	_layout_animation_active = false
	_positions = model.export_positions() if preserve_positions else {}
	var selected_id: String = model.get_note_id(selected_index)
	var snapshot: Dictionary = {}
	if _external_snapshot_mode:
		snapshot = _external_snapshot
		var persisted_positions: Variant = snapshot.get("positions", {})
		if persisted_positions is Dictionary:
			for raw_id: Variant in (persisted_positions as Dictionary).keys():
				var node_id: String = str(raw_id)
				if not _positions.has(node_id) and (persisted_positions as Dictionary)[raw_id] is Vector2:
					_positions[node_id] = (persisted_positions as Dictionary)[raw_id]
	elif repository != null:
		if _scope == SCOPE_LOCAL and not _local_center_id.is_empty():
			snapshot = repository.local_relation_snapshot(_local_center_id, _local_hops)
		else:
			snapshot = repository.relation_snapshot()
	_snapshot_truncated = bool(snapshot.get("truncated", false))
	model.rebuild(snapshot, _positions)
	_prune_node_thumbnails()
	if _scope == SCOPE_LOCAL and not _local_center_id.is_empty():
		selected_index = model.get_index(_local_center_id)
	elif not selected_id.is_empty():
		selected_index = model.get_index(selected_id)
	else:
		selected_index = -1
	hovered_index = -1
	node_hover_changed.emit("")
	queue_redraw()


func _prune_node_thumbnails() -> void:
	if _node_thumbnails.is_empty():
		return
	for raw_id: Variant in _node_thumbnails.keys():
		if model.get_index(str(raw_id)) < 0:
			_node_thumbnails.erase(raw_id)
