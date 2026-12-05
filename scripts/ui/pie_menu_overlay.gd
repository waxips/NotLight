# SPDX-License-Identifier: GPL-3.0-or-later
class_name PieMenuOverlay
extends Control

signal action_committed(invocation: AppActionInvocation)

const SLOT_COUNT: int = 8

var _active: bool = false
var _latched: bool = false
var _space_press_active: bool = false
var _opened_at_msec: int = 0
var _context: InteractionContext
var _slot_actions: Array[AppActionDefinition] = []
var _icon_cache: Dictionary = {}
var _gesture_origin: Vector2 = Vector2.ZERO
var _display_center: Vector2 = Vector2.ZERO
var _pointer_position: Vector2 = Vector2.ZERO
var _selected_slot: int = -1
var _root_hover_started_msec: int = 0
var _submenu_parent_slot: int = -1
var _submenu_actions: Array[AppActionDefinition] = []
var _submenu_style: AppActionDefinition.SubmenuStyle = AppActionDefinition.SubmenuStyle.AUTO
var _submenu_center: Vector2 = Vector2.ZERO
var _submenu_layout: PieSubmenuLayout
var _half_arc_center: float = -PI * 0.5
var _half_arc_span: float = PI
var _submenu_selected_index: int = -1
var _submenu_open_progress: float = 0.0
var _submenu_open_velocity: float = 0.0
var _submenu_hover_value: float = 0.0
var _submenu_hover_velocity: float = 0.0
var _time_alive: float = 0.0
var _open_progress: float = 0.0
var _pointer_trail: PackedVector2Array = PackedVector2Array()
var _feel: AppSettingsStore.InteractionFeel = AppSettingsStore.InteractionFeel.JUICE
var _reactivity: float = 1.0
var _submenu_dwell_ms: int = AppSettingsStore.DEFAULT_PIE_SUBMENU_DWELL_MS
var _submenu_preference: AppSettingsStore.PieSubmenuPreference = AppSettingsStore.PieSubmenuPreference.SMART
var _submenu_gap: float = AppSettingsStore.DEFAULT_PIE_SUBMENU_GAP
var _submenu_float: float = AppSettingsStore.DEFAULT_PIE_SUBMENU_FLOAT
var _submenu_spring: float = AppSettingsStore.DEFAULT_PIE_SUBMENU_SPRING
var _submenu_damping: float = AppSettingsStore.DEFAULT_PIE_SUBMENU_DAMPING
var _cell_light_outline: bool = AppSettingsStore.DEFAULT_PIE_CELL_LIGHT_OUTLINE
var _selection_mode: AppSettingsStore.PieSelectionMode = AppSettingsStore.DEFAULT_PIE_SELECTION_MODE
var _center_on_screen: bool = AppSettingsStore.DEFAULT_PIE_CENTER_ON_SCREEN
var _submenu_directional_armed: bool = false
var _root_reentry_slot: int = -1
var _root_reentry_started_msec: int = 0
var _motor: PieMotorConfig = PieMotorConfig.new()
var _gesture_bindings: InteractionGestureBindings = InteractionGestureBindings.new()
var _motion: PieMotionProfile = PieMotionProfile.new()
var _inner_radius: float = 64.0
var _outer_radius: float = 232.0
var _hover_energy: float = 0.0
var _hover_pulse: float = 0.0
var _shockwave_energy: float = 0.0
var _shockwave_progress: float = 1.0
var _center_punch: float = 0.0
var _angular_velocity: float = 0.0
var _visual_rotation: float = 0.0
var _previous_pointer_angle: float = -PI * 0.5
var _last_pointer_msec: int = 0


func _ready() -> void:
	_motor = InteractionConfigCatalog.pie_motor()
	_gesture_bindings = InteractionConfigCatalog.gesture_bindings()
	_inner_radius = _motor.inner_radius
	_outer_radius = _motor.outer_radius
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	visible = false
	z_as_relative = false
	z_index = RenderingServer.CANVAS_ITEM_Z_MAX
	_slot_actions.resize(SLOT_COUNT)
	configure_feel(
		int(_feel),
		_reactivity,
		_submenu_dwell_ms,
		int(_submenu_preference),
		_submenu_gap,
		_submenu_float,
		_submenu_spring,
		_submenu_damping,
		_cell_light_outline,
		int(_selection_mode),
		_center_on_screen
	)
	set_process(false)


func configure_feel(
	feel: int,
	reactivity: float,
	submenu_dwell_ms: int,
	submenu_preference: int = int(AppSettingsStore.PieSubmenuPreference.SMART),
	submenu_gap: float = AppSettingsStore.DEFAULT_PIE_SUBMENU_GAP,
	submenu_float: float = AppSettingsStore.DEFAULT_PIE_SUBMENU_FLOAT,
	submenu_spring: float = AppSettingsStore.DEFAULT_PIE_SUBMENU_SPRING,
	submenu_damping: float = AppSettingsStore.DEFAULT_PIE_SUBMENU_DAMPING,
	cell_light_outline: bool = AppSettingsStore.DEFAULT_PIE_CELL_LIGHT_OUTLINE,
	selection_mode: int = int(AppSettingsStore.DEFAULT_PIE_SELECTION_MODE),
	center_on_screen: bool = AppSettingsStore.DEFAULT_PIE_CENTER_ON_SCREEN
) -> void:
	_feel = _feel_from_int(feel)
	_reactivity = clampf(reactivity, AppSettingsStore.MIN_PIE_REACTIVITY, AppSettingsStore.MAX_PIE_REACTIVITY)
	_submenu_dwell_ms = clampi(submenu_dwell_ms, AppSettingsStore.MIN_PIE_SUBMENU_DWELL_MS, AppSettingsStore.MAX_PIE_SUBMENU_DWELL_MS)
	_submenu_preference = _submenu_preference_from_int(submenu_preference)
	_submenu_gap = clampf(submenu_gap, AppSettingsStore.MIN_PIE_SUBMENU_GAP, AppSettingsStore.MAX_PIE_SUBMENU_GAP)
	_submenu_float = clampf(submenu_float, AppSettingsStore.MIN_PIE_SUBMENU_FLOAT, AppSettingsStore.MAX_PIE_SUBMENU_FLOAT)
	_submenu_spring = clampf(submenu_spring, AppSettingsStore.MIN_PIE_SUBMENU_SPRING, AppSettingsStore.MAX_PIE_SUBMENU_SPRING)
	_submenu_damping = clampf(submenu_damping, AppSettingsStore.MIN_PIE_SUBMENU_DAMPING, AppSettingsStore.MAX_PIE_SUBMENU_DAMPING)
	_cell_light_outline = cell_light_outline
	_selection_mode = _selection_mode_from_int(selection_mode)
	_center_on_screen = center_on_screen
	_motion = PieMotionProfile.for_feel(int(_feel), _reactivity)
	queue_redraw()


func is_open() -> bool:
	return _active


func open_menu(context: InteractionContext, actions: Array[AppActionDefinition]) -> bool:
	if context == null or actions.is_empty():
		return false
	_context = context.duplicate_snapshot()
	_update_radii()
	if _center_on_screen:
		# Fixed-center mode is deliberately a complete motor frame: visual center,
		# gesture origin and OS cursor all agree. Keeping the cursor at its previous
		# location would make directional selection start with a phantom direction.
		_gesture_origin = size * 0.5
		_display_center = _gesture_origin
		_pointer_position = _gesture_origin
		var viewport: Viewport = get_viewport()
		if viewport != null:
			viewport.warp_mouse(_gesture_origin)
	else:
		_gesture_origin = context.screen_position
		_pointer_position = _gesture_origin
		_display_center = _clamped_display_center(_gesture_origin)
	_selected_slot = -1
	_root_hover_started_msec = Time.get_ticks_msec()
	_reset_root_reentry_candidate()
	_close_submenu(false)
	_icon_cache.clear()
	_pointer_trail = PackedVector2Array()
	for slot: int in range(SLOT_COUNT):
		_slot_actions[slot] = null
	for action: AppActionDefinition in actions:
		if action == null or not action.enabled:
			continue
		var slot: int = clampi(action.slot, 0, SLOT_COUNT - 1)
		if _slot_actions[slot] != null:
			push_warning(String(action.action_id))
			continue
		_slot_actions[slot] = action
		_cache_action_icons(action)
	_active = true
	_latched = false
	_space_press_active = true
	_opened_at_msec = Time.get_ticks_msec()
	_open_progress = 0.0
	_submenu_hover_value = 0.0
	_submenu_hover_velocity = 0.0
	_time_alive = 0.0
	_hover_energy = 0.0
	_hover_pulse = 0.0
	_shockwave_energy = 0.55 if _feel >= AppSettingsStore.InteractionFeel.JUICE else 0.0
	_shockwave_progress = 0.0
	_center_punch = _motion.center_punch_strength * 0.45
	_angular_velocity = 0.0
	_visual_rotation = 0.0
	_previous_pointer_angle = -PI * 0.5
	_last_pointer_msec = Time.get_ticks_msec()
	visible = true
	set_process(true)
	queue_redraw()
	return true


func cancel() -> void:
	_close_without_action()


func handle_input(event: InputEvent) -> bool:
	if not _active:
		return false
	if event is InputEventMouseMotion:
		var motion_event: InputEventMouseMotion = event as InputEventMouseMotion
		_update_pointer(motion_event.position)
		return true
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		_update_pointer(mouse_event.position)
		if mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_RIGHT:
			_close_without_action()
		elif mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_LEFT:
			_activate_pointer_target()
		return true
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if _gesture_bindings.matches_pie_cancel(key_event) and key_event.pressed and not key_event.echo:
			_close_without_action()
			return true
		if _gesture_bindings.matches_pie_trigger(key_event):
			if key_event.pressed and not key_event.echo:
				if _latched:
					_space_press_active = true
					_opened_at_msec = Time.get_ticks_msec()
				return true
			if not key_event.pressed and _space_press_active:
				_handle_space_release()
				return true
		return true
	if event is InputEventScreenDrag:
		var drag_event: InputEventScreenDrag = event as InputEventScreenDrag
		_update_pointer(drag_event.position)
		return true
	if event is InputEventScreenTouch:
		var touch_event: InputEventScreenTouch = event as InputEventScreenTouch
		_update_pointer(touch_event.position)
		if not touch_event.pressed:
			_activate_pointer_target()
		return true
	return true


func _process(delta: float) -> void:
	if not _active:
		return
	# A long frame during screen/materialization work must not skip half of the
	# opening animation. Clamp presentation time only; semantic actions are never
	# delayed by this visual clock.
	var safe_delta: float = minf(maxf(delta, 0.0), 1.0 / 30.0)
	_time_alive += safe_delta

	# The prototype deliberately keeps root opening monotonic. Springing the whole
	# menu made production feel rubbery; springs belong to hover/submenu response.
	var opening_speed: float = 12.0
	if _feel == AppSettingsStore.InteractionFeel.JUICE:
		opening_speed = 9.0
	elif _feel == AppSettingsStore.InteractionFeel.ABSURD:
		opening_speed = 6.8
	elif _feel == AppSettingsStore.InteractionFeel.WHY:
		opening_speed = 5.2
	_open_progress = minf(1.0, _open_progress + safe_delta * opening_speed)

	var submenu_target: float = 1.0 if _submenu_parent_slot >= 0 else 0.0
	var open_frequency: float = 18.0
	var open_damping: float = 0.92
	if _feel == AppSettingsStore.InteractionFeel.JUICE:
		open_frequency = 20.0
		open_damping = 0.86
	elif _feel == AppSettingsStore.InteractionFeel.ABSURD:
		open_frequency = 22.0
		open_damping = 0.72
	elif _feel == AppSettingsStore.InteractionFeel.WHY:
		open_frequency = 24.0 + 5.0 * _submenu_spring
		open_damping = 0.56
	if _feel == AppSettingsStore.InteractionFeel.WHY:
		open_damping = clampf(open_damping * _submenu_damping, 0.24, 1.45)
	var open_stiffness: float = open_frequency * open_frequency
	var open_acceleration: float = (submenu_target - _submenu_open_progress) * open_stiffness - _submenu_open_velocity * (2.0 * open_damping * open_frequency)
	_submenu_open_velocity += open_acceleration * safe_delta
	_submenu_open_progress = clampf(_submenu_open_progress + _submenu_open_velocity * safe_delta, -0.18, 1.35)

	var submenu_hover_target: float = 1.0 if _submenu_selected_index >= 0 else 0.0
	var submenu_frequency: float = 22.0
	var submenu_damping: float = 0.82
	if _feel == AppSettingsStore.InteractionFeel.ABSURD:
		submenu_frequency = 25.0
		submenu_damping = 0.66
	elif _feel == AppSettingsStore.InteractionFeel.WHY:
		submenu_frequency = 29.0 + 6.0 * _submenu_spring
		submenu_damping = 0.48
	if _feel == AppSettingsStore.InteractionFeel.WHY:
		submenu_damping = clampf(submenu_damping * _submenu_damping, 0.22, 1.40)
	var submenu_stiffness: float = submenu_frequency * submenu_frequency
	var submenu_acceleration: float = (submenu_hover_target - _submenu_hover_value) * submenu_stiffness - _submenu_hover_velocity * (2.0 * submenu_damping * submenu_frequency)
	_submenu_hover_velocity += submenu_acceleration * safe_delta
	_submenu_hover_value = clampf(_submenu_hover_value + _submenu_hover_velocity * safe_delta, -0.22, 1.28)
	# Match the reference prototype's response model: selection changes are
	# immediate; energy/pulse are what ease. A root cell must never trail behind
	# the cursor because the wheel is the motor reference frame.
	var hover_target: float = 1.0 if _selected_slot >= 0 or _submenu_selected_index >= 0 else 0.0
	var hover_speed: float = 18.0
	if _feel == AppSettingsStore.InteractionFeel.JUICE:
		hover_speed = 13.0
	elif _feel == AppSettingsStore.InteractionFeel.ABSURD:
		hover_speed = 10.0
	elif _feel == AppSettingsStore.InteractionFeel.WHY:
		hover_speed = 8.0
	_hover_energy = lerpf(_hover_energy, hover_target, clampf(safe_delta * hover_speed, 0.0, 1.0))
	_hover_pulse = maxf(0.0, _hover_pulse - safe_delta * _motion.hover_pulse_decay)
	_shockwave_energy = maxf(0.0, _shockwave_energy - safe_delta * _motion.shockwave_decay)
	var shock_speed: float = 2.5
	var center_decay: float = 9.0
	var rotation_return: float = 2.4
	if _feel == AppSettingsStore.InteractionFeel.ABSURD:
		shock_speed = 1.55
		center_decay = 5.0
	elif _feel == AppSettingsStore.InteractionFeel.WHY:
		shock_speed = 1.05
		center_decay = 3.4
		rotation_return = 1.55
	_shockwave_progress = minf(1.0, _shockwave_progress + safe_delta * shock_speed)
	_center_punch = lerpf(_center_punch, 0.0, clampf(safe_delta * center_decay, 0.0, 1.0))
	if _motion.rotation_scale > 0.0:
		var target_rotation: float = clampf(_angular_velocity * _motion.rotation_scale, -_motion.rotation_limit, _motion.rotation_limit)
		_visual_rotation = lerpf(_visual_rotation, target_rotation, clampf(safe_delta * 5.0, 0.0, 1.0))
		_visual_rotation = lerpf(_visual_rotation, 0.0, clampf(safe_delta * rotation_return, 0.0, 1.0))
	else:
		_visual_rotation = 0.0

	# The reference prototype evaluates hover against the *current visual geometry*
	# every frame. This matters while a submenu is opening/moving under a stationary
	# pointer: relying only on MouseMotion leaves the initial child hover stale.
	_refresh_hover_from_current_pointer()
	_maybe_open_submenu()
	queue_redraw()

func _handle_space_release() -> void:
	_space_press_active = false
	var elapsed_msec: int = Time.get_ticks_msec() - _opened_at_msec
	if not _latched and elapsed_msec < _motor.tap_threshold_ms:
		_latched = true
		queue_redraw()
		return
	if _latched and elapsed_msec < _motor.tap_threshold_ms and _selected_slot < 0 and _submenu_selected_index < 0:
		_close_without_action()
		return
	if not _commit_hovered_action():
		_close_without_action()


func _activate_pointer_target() -> void:
	if _submenu_parent_slot >= 0 and _submenu_selected_index >= 0:
		_commit_submenu_action(_submenu_selected_index)
		return
	if _selected_slot < 0:
		return
	var action: AppActionDefinition = _slot_actions[_selected_slot]
	if action == null:
		return
	if action.has_children():
		_open_submenu(_selected_slot)
		_latched = true
		return
	_commit_action(action)


func _commit_hovered_action() -> bool:
	if _submenu_parent_slot >= 0 and _submenu_selected_index >= 0:
		return _commit_submenu_action(_submenu_selected_index)
	if _submenu_parent_slot >= 0:
		# Releasing the motor trigger while travelling between the root and an already
		# open child menu must never collapse the submenu. The second gesture remains
		# latched until the user chooses a child or explicitly cancels.
		_latched = true
		return true
	if _selected_slot < 0 or _selected_slot >= SLOT_COUNT:
		return false
	var action: AppActionDefinition = _slot_actions[_selected_slot]
	if action == null:
		return false
	if action.has_children():
		# A submenu is itself a valid first-stage motor decision. Previously a release
		# just before the dwell timer expired could close the whole Pie, which was most
		# noticeable near screen edges where the pointer path is constrained. Promote
		# that release to an explicit submenu-open instead.
		_open_submenu(_selected_slot)
		_latched = true
		return true
	_commit_action(action)
	return true


func _commit_submenu_action(index: int) -> bool:
	if index < 0 or index >= _submenu_actions.size():
		return false
	var action: AppActionDefinition = _submenu_actions[index]
	if action == null or action.has_children():
		return false
	_commit_action(action)
	return true


func _commit_action(action: AppActionDefinition) -> void:
	if action == null or _context == null or action.action_id.is_empty():
		_close_without_action()
		return
	var invocation: AppActionInvocation = AppActionInvocation.make(action, _context)
	_close_without_action()
	action_committed.emit(invocation)


func _close_without_action() -> void:
	_active = false
	_latched = false
	_space_press_active = false
	visible = false
	_selected_slot = -1
	_context = null
	_icon_cache.clear()
	_pointer_trail = PackedVector2Array()
	_hover_energy = 0.0
	_hover_pulse = 0.0
	_shockwave_energy = 0.0
	_center_punch = 0.0
	_angular_velocity = 0.0
	_visual_rotation = 0.0
	_submenu_hover_value = 0.0
	_submenu_hover_velocity = 0.0
	_time_alive = 0.0
	_close_submenu(false)
	set_process(false)
	queue_redraw()


func _update_pointer(screen_position: Vector2) -> void:
	_pointer_position = screen_position
	_record_pointer_trail(screen_position)
	_update_pointer_angular_motion(screen_position)
	_evaluate_hover(screen_position)


func _refresh_hover_from_current_pointer() -> void:
	if not _active:
		return
	var mouse_position: Vector2 = get_viewport().get_mouse_position()
	_pointer_position = mouse_position
	_evaluate_hover(mouse_position)


func _evaluate_hover(screen_position: Vector2) -> void:
	var root_hit: int = _root_slot_at(screen_position)

	# Once a submenu exists it owns the second gesture. Exact child geometry and the
	# bridge get first refusal; this is critical for SIDE layouts whose root-facing
	# child can physically sit between the submenu center and the original Pie.
	# A *different visible root cell* is still an explicit request to switch family.
	if _submenu_parent_slot >= 0:
		var exact_child: int = _submenu_cell_index_at(screen_position)
		var in_bridge: bool = _pointer_is_inside_submenu_bridge(screen_position)
		if exact_child >= 0:
			_submenu_directional_armed = true
			_reset_root_reentry_candidate()
			_set_submenu_hover(exact_child)
			_preserve_submenu_parent_hover()
			return
		if in_bridge:
			# During the first trip to SIDE keep the parent neutral. After the second
			# gesture has armed, crossing the bridge back toward the root must not
			# erase a valid root-facing child direction.
			if not _submenu_directional_armed:
				_set_submenu_hover(-1)
			_preserve_submenu_parent_hover()
			return

		if _should_switch_root_from_open_submenu(root_hit):
			_close_submenu()
			_set_root_hover(root_hit)
			return

		if _selection_mode == AppSettingsStore.PieSelectionMode.DIRECTIONAL_GESTURE:
			_update_submenu_directional_arm(screen_position)
			if _submenu_directional_armed:
				var directional_child: int = _submenu_direction_index_at(screen_position)
				if directional_child >= 0:
					_set_submenu_hover(directional_child)
					_preserve_submenu_parent_hover()
					return

		if _pointer_is_inside_active_submenu(screen_position):
			_set_submenu_hover(-1)
			_preserve_submenu_parent_hover()
			return

		if root_hit == _submenu_parent_slot:
			_set_submenu_hover(-1)
			_set_root_hover(_submenu_parent_slot)
			return

		# Neutral space does not close a submenu. This mirrors the prototype marking
		# menu contract and lets a user re-aim before committing a second gesture.
		_set_submenu_hover(-1)
		_set_root_hover(-1)
		return

	_set_root_hover(root_hit)


func _set_submenu_hover(next_index: int) -> void:
	if next_index == _submenu_selected_index:
		return
	_submenu_selected_index = next_index
	if next_index >= 0:
		_trigger_hover_impact(0.72)
	queue_redraw()


func _update_submenu_directional_arm(point: Vector2) -> void:
	if _submenu_directional_armed or _submenu_parent_slot < 0:
		return
	if _submenu_style == AppActionDefinition.SubmenuStyle.SIDE:
		# Gesture semantics use the stable solved center, never the animated/float
		# presentation center. Juice is feedback and must not bend motor geometry.
		var gesture_center: Vector2 = _submenu_center
		var delta: Vector2 = point - gesture_center
		var deadzone: float = _motor.side_inner_radius * _motor.directional_side_deadzone_factor
		if delta.length() <= deadzone:
			_submenu_directional_armed = true
			return
		# Crossing the perpendicular plane through the child origin is equivalent to
		# passing through the center during a fast flick, even if no sampled event
		# lands exactly inside the dead-zone.
		var launch_direction: Vector2 = (gesture_center - _display_center).normalized()
		if delta.dot(launch_direction) >= 0.0:
			_submenu_directional_armed = true
		return

	# HALF shares the root center. Reaching the actual outer half-ring is enough to
	# arm the unbounded second ray; exact cell hits are handled before this helper.
	if point.distance_to(_display_center) >= _outer_radius + _motor.half_ring_gap * 0.5:
		_submenu_directional_armed = true


func _should_switch_root_from_open_submenu(root_hit: int) -> bool:
	if root_hit < 0 or root_hit == _submenu_parent_slot:
		_reset_root_reentry_candidate()
		return false
	if _selection_mode != AppSettingsStore.PieSelectionMode.DIRECTIONAL_GESTURE or not _submenu_directional_armed:
		return true
	if _root_reentry_slot != root_hit:
		_root_reentry_slot = root_hit
		_root_reentry_started_msec = Time.get_ticks_msec()
		return false
	return Time.get_ticks_msec() - _root_reentry_started_msec >= _motor.directional_root_reentry_dwell_ms


func _reset_root_reentry_candidate() -> void:
	_root_reentry_slot = -1
	_root_reentry_started_msec = 0


func _preserve_submenu_parent_hover() -> void:
	if _submenu_parent_slot < 0:
		return
	if _selected_slot != _submenu_parent_slot:
		_selected_slot = _submenu_parent_slot
		queue_redraw()


func _set_root_hover(next_slot: int) -> void:
	if next_slot == _selected_slot:
		return
	_selected_slot = next_slot
	_submenu_selected_index = -1
	_root_hover_started_msec = Time.get_ticks_msec()
	_trigger_hover_impact(1.0)
	queue_redraw()


func _pointer_is_inside_active_submenu(point: Vector2) -> bool:
	if _submenu_parent_slot < 0 or _submenu_actions.is_empty():
		return false
	if _submenu_style == AppActionDefinition.SubmenuStyle.SIDE:
		var distance: float = point.distance_to(_active_side_center())
		return distance >= _motor.side_inner_radius - 10.0 and distance <= _active_side_radius() + 28.0

	var direction: Vector2 = point - _display_center
	var distance: float = direction.length()
	var open_visual: float = clampf(_submenu_open_visual(), 0.0, 1.0)
	var target_inner: float = _outer_radius + _motor.half_ring_gap
	var target_outer: float = target_inner + _motor.half_ring_thickness
	var active_inner: float = lerpf(_outer_radius + 30.0, target_inner, open_visual)
	var active_outer: float = lerpf(_outer_radius + 58.0, target_outer, open_visual)
	if distance < active_inner - 12.0 or distance > active_outer + 30.0:
		return false
	var relative: float = _signed_angle_delta(_active_half_arc_center(), direction.angle())
	return absf(relative) <= _half_arc_span * 0.5 + 0.08


func _pointer_is_inside_submenu_bridge(point: Vector2) -> bool:
	if _submenu_parent_slot < 0:
		return false
	if _submenu_style == AppActionDefinition.SubmenuStyle.SIDE:
		var active_center: Vector2 = _active_side_center()
		var parent_direction: Vector2 = Vector2.from_angle(_slot_angle(_submenu_parent_slot))
		var root_edge: Vector2 = _display_center + parent_direction * (_outer_radius + 10.0)
		var connector_direction: Vector2 = (active_center - _display_center).normalized()
		var side_edge: Vector2 = active_center - connector_direction * (_motor.side_inner_radius - 8.0)
		return _distance_to_segment(point, root_edge, side_edge) <= _motor.submenu_bridge_radius

	var direction: Vector2 = point - _display_center
	var distance: float = direction.length()
	var half_inner: float = _outer_radius + _motor.half_ring_gap
	if distance < _outer_radius - 2.0 or distance > half_inner + 14.0:
		return false
	var relative: float = _signed_angle_delta(_active_half_arc_center(), direction.angle())
	return absf(relative) <= _half_arc_span * 0.5 + 0.06


func _distance_to_segment(point: Vector2, segment_start: Vector2, segment_end: Vector2) -> float:
	var segment: Vector2 = segment_end - segment_start
	var length_squared: float = segment.length_squared()
	if length_squared <= 0.001:
		return point.distance_to(segment_start)
	var t: float = clampf((point - segment_start).dot(segment) / length_squared, 0.0, 1.0)
	return point.distance_to(segment_start + segment * t)


func _update_pointer_angular_motion(screen_position: Vector2) -> void:
	var delta_from_center: Vector2 = screen_position - _gesture_origin
	if delta_from_center.length_squared() <= 4.0:
		return
	var now_msec: int = Time.get_ticks_msec()
	var elapsed: float = maxf(float(now_msec - _last_pointer_msec) * 0.001, 0.001)
	var angle: float = delta_from_center.angle()
	var delta_angle: float = _signed_angle_delta(_previous_pointer_angle, angle)
	var raw_velocity: float = delta_angle / elapsed
	_angular_velocity = lerpf(_angular_velocity, raw_velocity, clampf(elapsed * 8.0, 0.0, 1.0))
	_previous_pointer_angle = angle
	_last_pointer_msec = now_msec


func _trigger_hover_impact(strength: float) -> void:
	if _feel == AppSettingsStore.InteractionFeel.OFFICIAL:
		return
	var impact: float = clampf(strength, 0.0, 1.0)
	_hover_pulse = maxf(_hover_pulse, impact)
	_center_punch = maxf(_center_punch, _motion.center_punch_strength * impact)
	# The reference gives every non-official mode an immediate impact response;
	# stronger modes simply keep it alive longer through their decay settings.
	_shockwave_energy = maxf(_shockwave_energy, impact)
	_shockwave_progress = 0.0


func _root_slot_at(screen_position: Vector2) -> int:
	# Once a submenu is open, switching families stays an explicit act: the pointer
	# must enter another visible root cell. This is what lets a displaced submenu
	# remain persistent while the user travels through arbitrary empty space.
	if _submenu_parent_slot >= 0 or _selection_mode == AppSettingsStore.PieSelectionMode.CELL_HIT:
		return _root_cell_slot_at(screen_position)
	return _root_direction_slot_at(screen_position)


func _root_cell_slot_at(screen_position: Vector2) -> int:
	var delta: Vector2 = screen_position - _display_center
	var distance: float = delta.length()
	if distance < _inner_radius or distance > _outer_radius + 22.0:
		return -1
	return _slot_from_direction(delta)


func _root_direction_slot_at(screen_position: Vector2) -> int:
	# Marking-menu mode deliberately has no outer radius. The gesture originates at
	# the invocation point rather than the clamped visual center, so edge avoidance
	# never changes the motor direction the user expressed.
	var delta: Vector2 = screen_position - _gesture_origin
	if delta.length() < _inner_radius * _motor.directional_root_deadzone_factor:
		return -1
	return _slot_from_direction(delta)


func _slot_from_direction(delta: Vector2) -> int:
	if delta.length_squared() <= 0.001:
		return -1
	var angle_from_north: float = atan2(delta.y, delta.x) + PI * 0.5
	var slot: int = posmod(int(floor((fposmod(angle_from_north, TAU) + PI * 0.125) / (PI * 0.25))), SLOT_COUNT)
	return slot if _slot_actions[slot] != null else -1


func _maybe_open_submenu() -> void:
	if _submenu_parent_slot >= 0 or _selected_slot < 0:
		return
	var action: AppActionDefinition = _slot_actions[_selected_slot]
	if action == null or not action.has_children():
		return
	if Time.get_ticks_msec() - _root_hover_started_msec < _submenu_dwell_ms:
		return
	_open_submenu(_selected_slot)


func _open_submenu(parent_slot: int) -> void:
	if parent_slot < 0 or parent_slot >= SLOT_COUNT:
		return
	var parent_action: AppActionDefinition = _slot_actions[parent_slot]
	if parent_action == null or not parent_action.has_children():
		return
	if _submenu_parent_slot == parent_slot:
		return
	_submenu_parent_slot = parent_slot
	_reset_root_reentry_candidate()
	_submenu_actions = parent_action.children.duplicate()
	_submenu_selected_index = -1
	_submenu_directional_armed = false
	_submenu_hover_value = 0.0
	_submenu_hover_velocity = 0.0
	var requested_style: AppActionDefinition.SubmenuStyle = parent_action.submenu_style
	if _submenu_preference == AppSettingsStore.PieSubmenuPreference.SIDE:
		requested_style = AppActionDefinition.SubmenuStyle.SIDE
	elif _submenu_preference == AppSettingsStore.PieSubmenuPreference.HALF:
		requested_style = AppActionDefinition.SubmenuStyle.HALF
	_submenu_layout = PieLayoutSolver.solve(
		size,
		_display_center,
		parent_slot,
		_submenu_actions.size(),
		requested_style,
		_outer_radius,
		_motor.side_radius,
		_submenu_gap,
		_outer_radius + _motor.half_ring_gap + _motor.half_ring_thickness
	)
	_submenu_style = _submenu_layout.style
	_submenu_center = _submenu_layout.side_center
	_half_arc_center = _submenu_layout.half_arc_center_angle
	_half_arc_span = _submenu_layout.half_arc_span
	_submenu_open_progress = minf(_submenu_open_progress, 0.08)
	# The reference prototype only kicks the submenu spring in WHY? mode.
	# Juice/ABSURD get overshoot from damping itself, avoiding the exaggerated
	# rubber-band launch that made the production Pie feel less controllable.
	if _feel == AppSettingsStore.InteractionFeel.WHY:
		_submenu_open_velocity += 4.0 * _submenu_spring
	_shockwave_energy = maxf(_shockwave_energy, 0.72 if _feel >= AppSettingsStore.InteractionFeel.ABSURD else 0.35)
	_shockwave_progress = 0.0
	queue_redraw()


func _close_submenu(animate: bool = true) -> void:
	_submenu_parent_slot = -1
	_reset_root_reentry_candidate()
	_submenu_actions.clear()
	_submenu_selected_index = -1
	_submenu_directional_armed = false
	_submenu_style = AppActionDefinition.SubmenuStyle.AUTO
	_submenu_hover_value = 0.0
	_submenu_hover_velocity = 0.0
	if not animate:
		_submenu_open_progress = 0.0
		_submenu_open_velocity = 0.0


func _submenu_index_at(point: Vector2) -> int:
	# Used by pointer activation. Exact visual cells always work, even when the
	# global selection mode is directional; gesture rays are an extension, not a
	# replacement for visible UI hit-testing.
	var exact_index: int = _submenu_cell_index_at(point)
	if exact_index >= 0:
		return exact_index
	if _selection_mode != AppSettingsStore.PieSelectionMode.DIRECTIONAL_GESTURE:
		return -1
	_update_submenu_directional_arm(point)
	return _submenu_direction_index_at(point) if _submenu_directional_armed else -1


func _submenu_cell_index_at(point: Vector2) -> int:
	if _submenu_actions.is_empty():
		return -1
	if _submenu_style == AppActionDefinition.SubmenuStyle.SIDE:
		return _side_submenu_cell_index_at(point)
	return _half_submenu_cell_index_at(point)


func _submenu_direction_index_at(point: Vector2) -> int:
	if _submenu_actions.is_empty() or not _submenu_directional_armed:
		return -1
	if _submenu_style == AppActionDefinition.SubmenuStyle.SIDE:
		return _side_submenu_direction_index_at(point)
	return _half_submenu_direction_index_at(point)


func _side_submenu_cell_index_at(point: Vector2) -> int:
	var active_center: Vector2 = _active_side_center()
	var delta: Vector2 = point - active_center
	var distance: float = delta.length()
	var active_radius: float = _active_side_radius()
	if distance < _motor.side_inner_radius or distance > active_radius + 26.0:
		return -1
	return _side_child_index_from_direction(delta)


func _side_submenu_direction_index_at(point: Vector2) -> int:
	# Unbounded rays are evaluated from the stable layout center. Visual spring and
	# WHY? float are intentionally excluded from input semantics.
	var gesture_center: Vector2 = _submenu_center
	var delta: Vector2 = point - gesture_center
	if delta.length() < _motor.side_inner_radius * _motor.directional_side_deadzone_factor:
		return -1
	# Once armed, every direction is valid — including the sector that points back
	# toward the parent Pie. This is the essential difference between a gesture ray
	# and a one-way radial submenu.
	return _side_child_index_from_direction(delta)


func _side_child_index_from_direction(delta: Vector2) -> int:
	if delta.length_squared() <= 0.001:
		return -1
	var angle: float = fposmod(atan2(delta.y, delta.x) + PI * 0.5, TAU)
	var sector: float = TAU / float(_submenu_actions.size())
	return posmod(int(floor((angle + sector * 0.5) / sector)), _submenu_actions.size())


func _half_submenu_cell_index_at(point: Vector2) -> int:
	var delta: Vector2 = point - _display_center
	var distance: float = delta.length()
	var open_visual: float = _submenu_open_visual()
	var target_inner: float = _outer_radius + _motor.half_ring_gap
	var target_outer: float = target_inner + _motor.half_ring_thickness
	var active_inner: float = lerpf(_outer_radius + 30.0, target_inner, clampf(open_visual, 0.0, 1.0))
	var active_outer: float = lerpf(_outer_radius + 58.0, target_outer, clampf(open_visual, 0.0, 1.0))
	if _feel == AppSettingsStore.InteractionFeel.WHY:
		var overshoot: float = open_visual - 1.0
		active_inner += overshoot * 12.0 * _submenu_spring
		active_outer += overshoot * 34.0 * _submenu_spring
	if distance < active_inner - 8.0 or distance > active_outer + 28.0:
		return -1
	return _half_child_index_from_direction(delta, _active_half_arc_center())


func _half_submenu_direction_index_at(point: Vector2) -> int:
	var delta: Vector2 = point - _display_center
	# HALF children share the root center, so the second gesture begins after the
	# root ring. There is intentionally no outer bound in directional mode.
	if delta.length() < _outer_radius + 4.0:
		return -1
	return _half_child_index_from_direction(delta, _half_arc_center)


func _half_child_index_from_direction(delta: Vector2, arc_center: float) -> int:
	if delta.length_squared() <= 0.001:
		return -1
	var relative: float = _signed_angle_delta(arc_center, delta.angle())
	if absf(relative) > _half_arc_span * 0.5:
		return -1
	var normalized: float = (relative + _half_arc_span * 0.5) / _half_arc_span
	return clampi(int(floor(normalized * float(_submenu_actions.size()))), 0, _submenu_actions.size() - 1)


func _submenu_open_visual() -> float:
	if _feel == AppSettingsStore.InteractionFeel.OFFICIAL:
		return clampf(_submenu_open_progress, 0.0, 1.0)
	if _feel == AppSettingsStore.InteractionFeel.WHY:
		return clampf(_submenu_open_progress, 0.0, 1.34)
	return clampf(_submenu_open_progress, 0.0, 1.18)


func _submenu_hover_visual() -> float:
	if _feel == AppSettingsStore.InteractionFeel.WHY:
		return clampf(_submenu_hover_value, 0.0, 1.32)
	return clampf(_submenu_hover_value, 0.0, 1.12)


func _active_side_center() -> Vector2:
	var parent_direction: Vector2 = Vector2.from_angle(_slot_angle(_submenu_parent_slot))
	var target_center: Vector2 = _submenu_center
	if _feel == AppSettingsStore.InteractionFeel.WHY and _submenu_float > 0.001:
		var tangent: Vector2 = Vector2(-parent_direction.y, parent_direction.x)
		target_center += tangent * sin(_time_alive * 3.2) * 4.0 * _reactivity * _submenu_float
		target_center += parent_direction * cos(_time_alive * 2.4) * 2.5 * _reactivity * _submenu_float
	var collapsed_origin: Vector2 = _display_center + parent_direction * (_outer_radius + 30.0)
	return collapsed_origin.lerp(target_center, _submenu_open_visual())


func _active_side_radius() -> float:
	var visual: float = _submenu_open_visual()
	var radius: float = _motor.side_radius * lerpf(0.50, 1.0, clampf(visual, 0.0, 1.0))
	if visual > 1.0:
		radius += (visual - 1.0) * (18.0 if _feel == AppSettingsStore.InteractionFeel.JUICE else 28.0)
	return radius


func _active_half_arc_center() -> float:
	if _feel == AppSettingsStore.InteractionFeel.WHY and _submenu_float > 0.001:
		return _half_arc_center + sin(_time_alive * 3.2) * 0.018 * _reactivity * _submenu_float
	return _half_arc_center


func _signed_angle_delta(from_angle: float, to_angle: float) -> float:
	return fposmod(to_angle - from_angle + PI, TAU) - PI


func _update_radii() -> void:
	var half_extent: float = minf(size.x, size.y) * 0.5 - _motor.edge_margin
	_outer_radius = clampf(minf(_motor.outer_radius, half_extent), _motor.min_outer_radius, _motor.outer_radius)
	_inner_radius = _motor.inner_radius * (_outer_radius / _motor.outer_radius)


func _clamped_display_center(origin: Vector2) -> Vector2:
	var safe_margin: float = _outer_radius + _motor.edge_margin
	if size.x <= safe_margin * 2.0 or size.y <= safe_margin * 2.0:
		return size * 0.5
	return Vector2(
		clampf(origin.x, safe_margin, size.x - safe_margin),
		clampf(origin.y, safe_margin, size.y - safe_margin)
	)


func _slot_angle(slot: int) -> float:
	return -PI * 0.5 + float(slot) * PI * 0.25


func _root_sector_polygon(slot: int) -> PackedVector2Array:
	var base_angle: float = _slot_angle(slot)
	# The reference keeps logical sector angles fixed during opening. Only radius
	# and feedback offsets animate, which avoids the first-frame angular twitch.
	var center_angle: float = base_angle + _visual_rotation
	var half_sector: float = PI * 0.125 - 0.018
	var outer: float = _root_visual_outer_radius(slot)
	var inner: float = _inner_radius * lerpf(0.92, 1.0, clampf(_open_progress * 1.5, 0.0, 1.0))
	var center_offset: Vector2 = _root_visual_center_offset(slot)
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in range(_motor.root_sector_steps + 1):
		var t: float = float(index) / float(_motor.root_sector_steps)
		var angle: float = lerpf(center_angle - half_sector, center_angle + half_sector, t)
		points.append(_display_center + center_offset + Vector2.from_angle(angle) * outer)
	for index: int in range(_motor.root_sector_steps, -1, -1):
		var t: float = float(index) / float(_motor.root_sector_steps)
		var angle: float = lerpf(center_angle - half_sector, center_angle + half_sector, t)
		points.append(_display_center + center_offset + Vector2.from_angle(angle) * inner)
	return points


func _root_visual_outer_radius(slot: int) -> float:
	var outer: float = _outer_radius * _animated_root_scale()
	if slot == _selected_slot:
		if _feel == AppSettingsStore.InteractionFeel.OFFICIAL:
			outer += 5.0
		elif _feel == AppSettingsStore.InteractionFeel.JUICE:
			outer += 8.0 + _hover_energy * 4.0 + _hover_pulse * 5.0 * _reactivity
		else:
			var burst: float = _hover_pulse * _hover_pulse
			outer += 15.0 + _hover_energy * 10.0 + burst * 15.0 * _reactivity
	elif _feel >= AppSettingsStore.InteractionFeel.ABSURD and _selected_slot >= 0:
		var neighbor: float = _root_neighbor_strength(slot, _selected_slot)
		outer -= neighbor * (2.5 + _hover_pulse * 3.0) * _reactivity
	return outer


func _root_visual_center_offset(slot: int) -> Vector2:
	var direction: Vector2 = Vector2.from_angle(_slot_angle(slot))
	if slot == _selected_slot:
		if _feel == AppSettingsStore.InteractionFeel.JUICE:
			return direction * 2.5 * _reactivity
		if _feel >= AppSettingsStore.InteractionFeel.ABSURD:
			var burst: float = _hover_pulse * _hover_pulse
			return direction * (8.0 + _hover_energy * 7.0 + burst * 9.0) * _reactivity
	elif _feel >= AppSettingsStore.InteractionFeel.ABSURD and _selected_slot >= 0:
		var neighbor: float = _root_neighbor_strength(slot, _selected_slot)
		return -direction * neighbor * (2.5 + _hover_pulse * 3.0) * _reactivity
	return Vector2.ZERO


func _root_neighbor_strength(slot: int, target: int) -> float:
	var clockwise: int = posmod(slot - target, SLOT_COUNT)
	var counter_clockwise: int = posmod(target - slot, SLOT_COUNT)
	var distance: int = mini(clockwise, counter_clockwise)
	if distance == 1:
		return 1.0
	if distance == 2:
		return 0.35
	return 0.0


func _animated_root_scale() -> float:
	# One coherent opening impulse is easier for the eye to parse than several
	# overlapping sine springs. Stronger feel modes still overshoot, but only once;
	# hover/submenu feedback remains free to be expressive after the wheel exists.
	var t: float = clampf(_open_progress, 0.0, 1.0)
	if _feel == AppSettingsStore.InteractionFeel.OFFICIAL:
		return lerpf(0.95, 1.0, _ease_out_cubic(t))
	var start_scale: float = 0.84
	var overshoot: float = 0.34
	if _feel == AppSettingsStore.InteractionFeel.ABSURD:
		start_scale = 0.72
		overshoot = 0.58
	elif _feel == AppSettingsStore.InteractionFeel.WHY:
		start_scale = 0.64
		overshoot = 0.78
	var reactive_overshoot: float = overshoot * lerpf(0.72, 1.18, inverse_lerp(AppSettingsStore.MIN_PIE_REACTIVITY, AppSettingsStore.MAX_PIE_REACTIVITY, _reactivity))
	return lerpf(start_scale, 1.0, _ease_out_back(t, reactive_overshoot))


func _ease_out_cubic(value: float) -> float:
	var t: float = clampf(value, 0.0, 1.0)
	return 1.0 - pow(1.0 - t, 3.0)


func _ease_out_back(value: float, overshoot: float) -> float:
	var t: float = clampf(value, 0.0, 1.0) - 1.0
	var c: float = maxf(0.0, overshoot)
	return 1.0 + (c + 1.0) * t * t * t + c * t * t


func _draw() -> void:
	if not _active:
		return
	var surface: Color = NotLightTheme.semantic_color("surface")
	var text_color: Color = NotLightTheme.semantic_color("text")
	var muted_text: Color = NotLightTheme.semantic_color("text_muted")
	var accent: Color = NotLightTheme.semantic_color("accent")
	var text_on_accent: Color = NotLightTheme.semantic_color("text_on_accent")
	var danger: Color = NotLightTheme.semantic_color("danger")
	var border: Color = NotLightTheme.semantic_color("border_strong")
	var backdrop_alpha: float = 0.20 if _feel == AppSettingsStore.InteractionFeel.OFFICIAL else 0.25
	var opening_alpha: float = _ease_out_cubic(clampf(_open_progress * 2.0, 0.0, 1.0))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.04, 0.035, backdrop_alpha * opening_alpha), true)
	_draw_root_shadow()
	_draw_ambient_glow(accent)
	_draw_shockwave(accent)
	_draw_pointer_trail(accent)
	_draw_decorative_motion(accent)
	if _gesture_origin.distance_to(_display_center) > 4.0:
		draw_line(_gesture_origin, _display_center, Color(accent.r, accent.g, accent.b, 0.36 * opening_alpha), 2.0, true)
		var origin_color: Color = accent
		origin_color.a *= opening_alpha
		draw_circle(_gesture_origin, 4.0, origin_color, true)
	var font: Font = get_theme_default_font()
	for slot: int in range(SLOT_COUNT):
		var action: AppActionDefinition = _slot_actions[slot]
		if action == null:
			continue
		_draw_root_action(font, slot, action, surface, text_color, text_on_accent, accent, danger, border)
	if _submenu_parent_slot >= 0 and not _submenu_actions.is_empty():
		if _submenu_style == AppActionDefinition.SubmenuStyle.SIDE:
			_draw_side_submenu(font, surface, text_color, text_on_accent, accent, danger, border)
		else:
			_draw_half_submenu(font, surface, text_color, text_on_accent, accent, danger, border)
	# The center is deliberately calm even in WHY mode: it is the visual anchor
	# that keeps the menu readable while outer geometry reacts.
	var center_open: float = lerpf(0.82, 1.0, clampf(_open_progress * 1.7, 0.0, 1.0))
	var center_radius: float = (_inner_radius - 4.0) * center_open + _center_punch * 0.20
	draw_circle(_display_center, center_radius, Color(surface.r, surface.g, surface.b, 0.995 * opening_alpha), true)
	var center_border: Color = border
	center_border.a *= opening_alpha
	draw_arc(_display_center, center_radius, 0.0, TAU, 64, center_border, 1.2, true)
	var hint_key: String = "pie.hint.latched" if _latched else "pie.hint.release"
	if _submenu_parent_slot >= 0:
		hint_key = "pie.hint.submenu"
	var hint: String = NotLightL10n.text(hint_key)
	var hint_width: float = maxf(84.0, (_inner_radius - 7.0) * 2.0)
	muted_text.a *= opening_alpha
	draw_multiline_string(
		font,
		Vector2(_display_center.x - hint_width * 0.5, _display_center.y - 10.0),
		hint,
		HORIZONTAL_ALIGNMENT_CENTER,
		hint_width,
		_motor.hint_font_size,
		2,
		muted_text
	)


func _draw_root_action(
	font: Font,
	slot: int,
	action: AppActionDefinition,
	surface: Color,
	text_color: Color,
	text_on_accent: Color,
	accent: Color,
	danger: Color,
	border: Color
) -> void:
	var selected: bool = slot == _selected_slot
	# Fade the actual sector geometry in together with its radius. Previously the
	# first rendered frame could already contain a fully opaque ~60-80% wheel,
	# which read as a one-frame pop even though the radius animation was smooth.
	var open_alpha: float = _ease_out_cubic(clampf(_open_progress * 2.35, 0.0, 1.0))
	var fill: Color = accent if selected else Color(surface.r, surface.g, surface.b, 0.985)
	if action.destructive and selected:
		fill = danger
	elif action.destructive:
		var danger_soft: Color = NotLightTheme.semantic_color("danger_soft")
		fill = Color(danger_soft.r, danger_soft.g, danger_soft.b, 0.985)
	fill.a *= open_alpha
	var polygon: PackedVector2Array = _root_sector_polygon(slot)
	draw_colored_polygon(polygon, fill)
	var outline: PackedVector2Array = polygon.duplicate()
	outline.append(polygon[0])
	var outline_color: Color = _cell_outline_color(selected, surface, accent, border)
	outline_color.a *= open_alpha
	var outline_width: float = 2.8 if _cell_light_outline else (2.0 if selected else 1.2)
	draw_polyline(outline, outline_color, outline_width, true)
	var direction: Vector2 = Vector2.from_angle(_slot_angle(slot) + _visual_rotation)
	var animated_outer: float = _outer_radius * _animated_root_scale()
	var label_radius: float = (_inner_radius + animated_outer) * 0.5
	if selected:
		if _feel == AppSettingsStore.InteractionFeel.OFFICIAL:
			label_radius += 2.0
		elif _feel == AppSettingsStore.InteractionFeel.JUICE:
			label_radius += 5.0 * _reactivity
		else:
			label_radius += (8.0 + _hover_pulse * 4.0) * _reactivity
	var label_center: Vector2 = _display_center + _root_visual_center_offset(slot) + direction * label_radius
	var label_color: Color = text_on_accent if selected else text_color
	label_color.a *= clampf(_open_progress * 2.2, 0.0, 1.0)
	_draw_action_label(font, action, label_center, _motor.root_label_width, _motor.root_font_size, label_color, selected)
	if action.has_children():
		var marker_radius: float = maxf(_inner_radius + 20.0, animated_outer - 14.0)
		var marker_position: Vector2 = _display_center + _root_visual_center_offset(slot) + direction * marker_radius
		var marker_color: Color = text_on_accent if selected else accent
		marker_color.a *= clampf(_open_progress * 2.2, 0.0, 1.0)
		draw_circle(marker_position, 3.2 if slot == _submenu_parent_slot else 2.2, marker_color, true)


func _draw_action_label(font: Font, action: AppActionDefinition, center: Vector2, width: float, font_size: int, color: Color, selected: bool) -> void:
	var icon_value: Variant = _icon_cache.get(action.action_id)
	if icon_value is Texture2D:
		var icon: Texture2D = icon_value as Texture2D
		var selected_scale: float = _motion.selected_scale if selected else 1.0
		var icon_extent: float = _motor.icon_size * selected_scale
		var icon_rect: Rect2 = Rect2(center - Vector2(icon_extent * 0.5, icon_extent + 10.0), Vector2(icon_extent, icon_extent))
		# Preserve SVG-authored colors. Multiplying an accent-colored glyph by the
		# selected label color can make it disappear into the selected sector. For
		# selection we draw a tiny glyph-shaped halo behind the SVG itself: this keeps
		# the icon legible without the old circular/plate badge that looked detached
		# from the artwork.
		if selected:
			var halo: Color = Color(NotLightTheme.semantic_color("surface"), 0.82 * color.a)
			const HALO_OFFSET: float = 1.15
			for offset: Vector2 in [
				Vector2(-HALO_OFFSET, 0.0),
				Vector2(HALO_OFFSET, 0.0),
				Vector2(0.0, -HALO_OFFSET),
				Vector2(0.0, HALO_OFFSET),
			]:
				draw_texture_rect(icon, Rect2(icon_rect.position + offset, icon_rect.size), false, halo)
		var icon_modulate: Color = Color(1.0, 1.0, 1.0, color.a)
		draw_texture_rect(icon, icon_rect, false, icon_modulate)
	var localized_label: String = action.display_label()
	var fit: Dictionary = _fit_action_label(font, localized_label, width, font_size)
	var lines: PackedStringArray = fit.get("lines", PackedStringArray()) as PackedStringArray
	var resolved_font_size: int = int(fit.get("font_size", font_size))
	var baseline_y: float = center.y + 4.0 + float(resolved_font_size)
	for line_index: int in range(lines.size()):
		var baseline: Vector2 = Vector2(center.x - width * 0.5, baseline_y + float(line_index) * (float(resolved_font_size) + _motor.label_line_gap))
		draw_string(font, baseline, lines[line_index], HORIZONTAL_ALIGNMENT_CENTER, width, resolved_font_size, color)


func _fit_action_label(font: Font, text: String, width: float, requested_font_size: int) -> Dictionary:
	var clean_text: String = text.strip_edges()
	if clean_text.is_empty():
		return {"lines": PackedStringArray(), "font_size": requested_font_size}
	var minimum_size: int = mini(requested_font_size, _motor.label_min_font_size)
	for candidate_size: int in range(requested_font_size, minimum_size - 1, -1):
		var candidate_lines: PackedStringArray = _wrap_action_label(font, clean_text, width, candidate_size)
		if candidate_lines.size() <= _motor.label_max_lines and _action_label_lines_fit(font, candidate_lines, width, candidate_size):
			return {"lines": candidate_lines, "font_size": candidate_size}
	var fallback_lines: PackedStringArray = _wrap_action_label(font, clean_text, width, minimum_size)
	return {
		"lines": _truncate_action_label_lines(font, fallback_lines, width, minimum_size),
		"font_size": minimum_size,
	}


func _wrap_action_label(font: Font, text: String, width: float, font_size: int) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	var words: PackedStringArray = text.split(" ", false)
	var current: String = ""
	for word: String in words:
		var candidate: String = word if current.is_empty() else "%s %s" % [current, word]
		if _label_text_width(font, candidate, font_size) <= width or current.is_empty():
			current = candidate
			continue
		result.append(current)
		current = word
	if not current.is_empty():
		result.append(current)
	if result.is_empty():
		result.append(text)
	return result


func _truncate_action_label_lines(font: Font, source: PackedStringArray, width: float, font_size: int) -> PackedStringArray:
	if source.size() <= _motor.label_max_lines:
		var fitted: PackedStringArray = PackedStringArray()
		for line: String in source:
			fitted.append(_ellipsize_action_label(font, line, width, font_size))
		return fitted
	var result: PackedStringArray = PackedStringArray()
	for index: int in range(_motor.label_max_lines - 1):
		result.append(_ellipsize_action_label(font, source[index], width, font_size))
	var tail: String = ""
	for index: int in range(_motor.label_max_lines - 1, source.size()):
		tail = source[index] if tail.is_empty() else "%s %s" % [tail, source[index]]
	result.append(_ellipsize_action_label(font, tail, width, font_size))
	return result


func _ellipsize_action_label(font: Font, text: String, width: float, font_size: int) -> String:
	if _label_text_width(font, text, font_size) <= width:
		return text
	const ELLIPSIS: String = "…"
	var result: String = text
	while result.length() > 1 and _label_text_width(font, result + ELLIPSIS, font_size) > width:
		result = result.left(result.length() - 1).strip_edges()
	return result + ELLIPSIS


func _label_text_width(font: Font, text: String, font_size: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x


func _action_label_lines_fit(font: Font, lines: PackedStringArray, width: float, font_size: int) -> bool:
	for line: String in lines:
		if _label_text_width(font, line, font_size) > width:
			return false
	return true


func _draw_side_submenu(font: Font, surface: Color, text_color: Color, text_on_accent: Color, accent: Color, danger: Color, border: Color) -> void:
	var progress: float = _submenu_open_visual()
	var hover_visual: float = _submenu_hover_visual()
	var visual_center: Vector2 = _active_side_center()
	var visual_radius: float = _active_side_radius()
	var parent_direction: Vector2 = Vector2.from_angle(_slot_angle(_submenu_parent_slot))
	var bridge_start: Vector2 = _display_center + parent_direction * (_outer_radius + 22.0)
	var connector_direction: Vector2 = (visual_center - _display_center).normalized()
	var bridge_end: Vector2 = visual_center - connector_direction * (visual_radius + 22.0)
	draw_line(bridge_start, bridge_end, Color(accent.r, accent.g, accent.b, 0.52 * minf(progress, 1.0)), 2.2, true)
	if _feel != AppSettingsStore.InteractionFeel.OFFICIAL:
		draw_circle(visual_center, visual_radius + 24.0, Color(accent.r, accent.g, accent.b, 0.038 * _reactivity * minf(progress, 1.0)), true)
	var count: int = _submenu_actions.size()
	var sector: float = TAU / float(count)
	var gap: float = minf(0.06, sector * 0.10)
	for index: int in range(count):
		var center_angle: float = -PI * 0.5 + float(index) * sector
		if _feel == AppSettingsStore.InteractionFeel.WHY:
			center_angle += sin(_time_alive * 4.0 + float(index) * 0.72) * 0.018 * _reactivity
		var selected: bool = index == _submenu_selected_index
		var action: AppActionDefinition = _submenu_actions[index]
		var draw_center: Vector2 = visual_center
		var radius: float = visual_radius
		if _feel == AppSettingsStore.InteractionFeel.WHY:
			radius += sin(_time_alive * 5.2 + float(index) * 0.9) * 2.2 * _reactivity
		if selected:
			var hover_launch: float = 6.0
			if _feel == AppSettingsStore.InteractionFeel.JUICE:
				hover_launch = 7.0 + _hover_pulse * 6.0 * _reactivity
			elif _feel == AppSettingsStore.InteractionFeel.ABSURD:
				hover_launch = 10.0 + _hover_pulse * 11.0 * _reactivity
			elif _feel == AppSettingsStore.InteractionFeel.WHY:
				hover_launch = 18.0 + _hover_energy * 8.0 + _hover_pulse * 18.0 * _reactivity + hover_visual * 14.0 * _submenu_spring
			radius += hover_launch
			if _feel >= AppSettingsStore.InteractionFeel.ABSURD:
				draw_center += Vector2.from_angle(center_angle) * (5.0 if _feel == AppSettingsStore.InteractionFeel.ABSURD else 11.0) * _reactivity
		elif _feel == AppSettingsStore.InteractionFeel.WHY and _submenu_selected_index >= 0:
			var neighbor: float = _submenu_neighbor_strength(index, _submenu_selected_index, count)
			draw_center -= Vector2.from_angle(center_angle) * neighbor * 4.0 * _reactivity
			radius -= neighbor * 3.0 * _reactivity
		var inner: float = _motor.side_inner_radius * lerpf(0.72, 1.0, clampf(progress, 0.0, 1.0))
		var polygon: PackedVector2Array = _annular_sector(draw_center, inner, radius, center_angle - sector * 0.5 + gap, center_angle + sector * 0.5 - gap, _motor.submenu_sector_steps)
		var fill: Color = accent if selected else Color(surface.r, surface.g, surface.b, 0.992)
		if action.destructive:
			fill = danger if selected else NotLightTheme.semantic_color("danger_soft")
		draw_colored_polygon(polygon, fill)
		var outline: PackedVector2Array = polygon.duplicate()
		outline.append(polygon[0])
		var outline_color: Color = _cell_outline_color(selected, surface, accent, border)
		var outline_width: float = 2.6 if _cell_light_outline else (2.0 if selected else 1.1)
		draw_polyline(outline, outline_color, outline_width, true)
		var label_center: Vector2 = draw_center + Vector2.from_angle(center_angle) * ((inner + radius) * 0.5)
		_draw_action_label(font, action, label_center, 118.0, _motor.child_font_size, text_on_accent if selected else text_color, selected)


func _draw_half_submenu(font: Font, surface: Color, text_color: Color, text_on_accent: Color, accent: Color, danger: Color, border: Color) -> void:
	var count: int = _submenu_actions.size()
	var open_visual: float = _submenu_open_visual()
	var hover_visual: float = _submenu_hover_visual()
	var target_inner: float = _outer_radius + _motor.half_ring_gap
	var target_outer: float = target_inner + _motor.half_ring_thickness
	var visual_inner: float = lerpf(_outer_radius + 30.0, target_inner, clampf(open_visual, 0.0, 1.0))
	var visual_outer: float = lerpf(_outer_radius + 58.0, target_outer, clampf(open_visual, 0.0, 1.0))
	if _feel == AppSettingsStore.InteractionFeel.WHY:
		var overshoot: float = open_visual - 1.0
		visual_inner += overshoot * 12.0 * _submenu_spring
		visual_outer += overshoot * 34.0 * _submenu_spring
	var arc_center: float = _active_half_arc_center()
	var sector_span: float = _half_arc_span / float(count)
	var gap: float = minf(0.055, sector_span * 0.10)
	for index: int in range(count):
		var start_angle: float = arc_center - _half_arc_span * 0.5 + sector_span * float(index) + gap
		var end_angle: float = arc_center - _half_arc_span * 0.5 + sector_span * float(index + 1) - gap
		var center_angle: float = (start_angle + end_angle) * 0.5
		var selected: bool = index == _submenu_selected_index
		var action: AppActionDefinition = _submenu_actions[index]
		var inner: float = visual_inner
		var outer: float = visual_outer
		if _feel == AppSettingsStore.InteractionFeel.WHY:
			outer += sin(_time_alive * 5.0 + float(index) * 0.85) * 3.0 * _reactivity
		if selected:
			if _feel == AppSettingsStore.InteractionFeel.OFFICIAL:
				outer += 7.0
			elif _feel == AppSettingsStore.InteractionFeel.JUICE:
				outer += 10.0 + _hover_pulse * 7.0 * _reactivity
			elif _feel == AppSettingsStore.InteractionFeel.ABSURD:
				outer += 13.0 + _hover_pulse * 12.0 * _reactivity
			else:
				inner -= (5.0 + _hover_pulse * 4.0) * _reactivity
				outer += 22.0 + _hover_energy * 9.0 + _hover_pulse * 20.0 * _reactivity + hover_visual * 16.0 * _submenu_spring
		elif _feel == AppSettingsStore.InteractionFeel.WHY and _submenu_selected_index >= 0:
			var neighbor: float = _submenu_neighbor_strength(index, _submenu_selected_index, count)
			inner += neighbor * 4.0 * _reactivity
			outer -= neighbor * 3.0 * _reactivity
		var polygon: PackedVector2Array = _annular_sector(_display_center, inner, outer, start_angle, end_angle, _motor.submenu_sector_steps)
		var fill: Color = accent if selected else Color(surface.r, surface.g, surface.b, 0.992)
		if action.destructive:
			fill = danger if selected else NotLightTheme.semantic_color("danger_soft")
		draw_colored_polygon(polygon, fill)
		var outline: PackedVector2Array = polygon.duplicate()
		outline.append(polygon[0])
		var outline_color: Color = _cell_outline_color(selected, surface, accent, border)
		var outline_width: float = 2.6 if _cell_light_outline else (2.0 if selected else 1.1)
		draw_polyline(outline, outline_color, outline_width, true)
		var label_center: Vector2 = _display_center + Vector2.from_angle(center_angle) * ((inner + outer) * 0.5)
		_draw_action_label(font, action, label_center, 122.0, _motor.child_font_size, text_on_accent if selected else text_color, selected)


func _cell_outline_color(selected: bool, surface: Color, accent: Color, border: Color) -> Color:
	if not _cell_light_outline:
		return accent if selected else border
	# Prototype-style light framing. Derive it from the active NotLight surface
	# instead of hard-coding white so custom palettes keep their character.
	var light: Color = surface.lightened(0.16)
	light.a = 0.98
	return light


func _submenu_neighbor_strength(index: int, target: int, count: int) -> float:
	if target < 0 or count <= 1:
		return 0.0
	var clockwise: int = posmod(index - target, count)
	var counter_clockwise: int = posmod(target - index, count)
	var distance: int = mini(clockwise, counter_clockwise)
	if distance == 1:
		return 1.0
	if distance == 2:
		return 0.35
	return 0.0


func _annular_sector(center: Vector2, inner: float, outer: float, start_angle: float, end_angle: float, steps: int) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in range(steps + 1):
		var t: float = float(index) / float(steps)
		points.append(center + Vector2.from_angle(lerpf(start_angle, end_angle, t)) * outer)
	for index: int in range(steps, -1, -1):
		var t: float = float(index) / float(steps)
		points.append(center + Vector2.from_angle(lerpf(start_angle, end_angle, t)) * inner)
	return points


func _draw_root_shadow() -> void:
	var opening: float = clampf(_open_progress * 1.8, 0.0, 1.0)
	var alpha: float = (0.10 + _hover_energy * (0.035 if _feel >= AppSettingsStore.InteractionFeel.ABSURD else 0.018)) * opening
	var expansion: float = _motion.shadow_expansion + _hover_energy * 4.0
	var animated_outer: float = _outer_radius * _animated_root_scale()
	draw_circle(_display_center + Vector2(0.0, 10.0 + expansion * 0.15), animated_outer + expansion, Color(0.02, 0.05, 0.03, alpha), true)


func _draw_ambient_glow(accent: Color) -> void:
	if _motion.glow_alpha <= 0.001:
		return
	var now: float = Time.get_ticks_msec() * 0.001
	var breathe: float = 0.72 + sin(now * (2.2 if _feel == AppSettingsStore.InteractionFeel.JUICE else 3.5)) * 0.28
	var alpha: float = _motion.glow_alpha * breathe * clampf(_open_progress, 0.0, 1.0)
	var animated_outer: float = _outer_radius * _animated_root_scale()
	draw_circle(_display_center, animated_outer + 34.0 + _hover_energy * 8.0, Color(accent.r, accent.g, accent.b, alpha * 0.42), true)
	draw_arc(_display_center, animated_outer + 12.0 + _hover_energy * 5.0, 0.0, TAU, 72, Color(accent.r, accent.g, accent.b, alpha), 2.0, true)


func _draw_shockwave(accent: Color) -> void:
	if _shockwave_energy <= 0.001:
		return
	var eased: float = 1.0 - pow(1.0 - clampf(_shockwave_progress, 0.0, 1.0), 2.0)
	var radius: float = lerpf(_inner_radius + 8.0, _outer_radius + 72.0, eased)
	var alpha: float = _shockwave_energy * (1.0 - eased) * 0.48
	draw_arc(_display_center, radius, 0.0, TAU, 64, Color(accent.r, accent.g, accent.b, alpha), 2.5 + _shockwave_energy * 2.0, true)


func _draw_pointer_trail(accent: Color) -> void:
	if _motion.trail_points <= 0 or _pointer_trail.size() < 2:
		return
	var count: int = _pointer_trail.size()
	for index: int in range(count - 1):
		var alpha: float = float(index + 1) / float(count) * 0.22
		draw_line(_pointer_trail[index], _pointer_trail[index + 1], Color(accent.r, accent.g, accent.b, alpha), 1.5 + alpha * 5.0, true)


func _draw_decorative_motion(accent: Color) -> void:
	if _motion.decorative_rings <= 0:
		return
	var now: float = Time.get_ticks_msec() * 0.001
	for ring: int in range(_motion.decorative_rings):
		var radius: float = _outer_radius + 20.0 + float(ring) * 18.0 + sin(now * (1.4 + ring * 0.2)) * _motion.orbit_amplitude
		var alpha: float = 0.10 + float(ring) * 0.025
		var start_angle: float = now * (0.22 + 0.05 * ring) * (-1.0 if ring % 2 == 0 else 1.0)
		draw_arc(_display_center, radius, start_angle, start_angle + PI * 0.78, 32, Color(accent.r, accent.g, accent.b, alpha), 1.2, true)
		if _feel >= AppSettingsStore.InteractionFeel.ABSURD:
			var orbit_point: Vector2 = _display_center + Vector2.from_angle(start_angle + PI * 0.22) * radius
			draw_circle(orbit_point, 2.4 + ring * 0.5, Color(accent.r, accent.g, accent.b, 0.34), true)


func _record_pointer_trail(point: Vector2) -> void:
	if _motion.trail_points <= 0:
		_pointer_trail = PackedVector2Array()
		return
	if _pointer_trail.is_empty() or _pointer_trail[_pointer_trail.size() - 1].distance_to(point) >= _motor.pointer_trail_sample_distance:
		_pointer_trail.append(point)
	while _pointer_trail.size() > _motion.trail_points:
		_pointer_trail.remove_at(0)


func _cache_action_icons(action: AppActionDefinition) -> void:
	if action == null:
		return
	if not action.icon_path.is_empty() and ResourceLoader.exists(action.icon_path):
		var loaded: Resource = load(action.icon_path)
		if loaded is Texture2D:
			_icon_cache[action.action_id] = loaded as Texture2D
	for child: AppActionDefinition in action.children:
		_cache_action_icons(child)


func _selection_mode_from_int(value: int) -> AppSettingsStore.PieSelectionMode:
	if value == int(AppSettingsStore.PieSelectionMode.CELL_HIT):
		return AppSettingsStore.PieSelectionMode.CELL_HIT
	return AppSettingsStore.PieSelectionMode.DIRECTIONAL_GESTURE


func _submenu_preference_from_int(value: int) -> AppSettingsStore.PieSubmenuPreference:
	match value:
		int(AppSettingsStore.PieSubmenuPreference.SIDE):
			return AppSettingsStore.PieSubmenuPreference.SIDE
		int(AppSettingsStore.PieSubmenuPreference.HALF):
			return AppSettingsStore.PieSubmenuPreference.HALF
		_:
			return AppSettingsStore.PieSubmenuPreference.SMART


func _feel_from_int(value: int) -> AppSettingsStore.InteractionFeel:
	match value:
		int(AppSettingsStore.InteractionFeel.JUICE):
			return AppSettingsStore.InteractionFeel.JUICE
		int(AppSettingsStore.InteractionFeel.ABSURD):
			return AppSettingsStore.InteractionFeel.ABSURD
		int(AppSettingsStore.InteractionFeel.WHY):
			return AppSettingsStore.InteractionFeel.WHY
		_:
			return AppSettingsStore.InteractionFeel.OFFICIAL
