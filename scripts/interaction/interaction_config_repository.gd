# SPDX-License-Identifier: GPL-3.0-or-later
class_name InteractionConfigRepository
extends RefCounted

const MOTOR_PATH: String = "res://config/interaction/motor.json"
const GESTURES_PATH: String = "res://config/interaction/gestures.json"
const MOTOR_SCHEMA: String = "notlight.interaction.motor"
const GESTURES_SCHEMA: String = "notlight.interaction.gestures"
const SUPPORTED_VERSION: int = 1

var _loaded: bool = false
var _errors: PackedStringArray = PackedStringArray()
var _pie_motor: PieMotorConfig = PieMotorConfig.new()
var _decision_motor: DecisionGestureConfig = DecisionGestureConfig.new()
var _gesture_bindings: InteractionGestureBindings = InteractionGestureBindings.new()
var _feel_profiles: Dictionary = {}


func load_definitions() -> bool:
	_errors = PackedStringArray()
	_loaded = false
	_pie_motor = PieMotorConfig.new()
	_decision_motor = DecisionGestureConfig.new()
	_gesture_bindings = InteractionGestureBindings.new()
	_feel_profiles = {}
	var motor_root: Dictionary = _load_json_object(MOTOR_PATH)
	var gestures_root: Dictionary = _load_json_object(GESTURES_PATH)
	if motor_root.is_empty() or gestures_root.is_empty():
		return false
	if not _validate_header(motor_root, MOTOR_SCHEMA, MOTOR_PATH):
		return false
	if not _validate_header(gestures_root, GESTURES_SCHEMA, GESTURES_PATH):
		return false
	if not _parse_pie_motor(motor_root.get("pie", {})):
		return false
	if not _parse_decision_motor(motor_root.get("binary_decision", {})):
		return false
	if not _parse_feel_profiles(motor_root.get("feel_profiles", {})):
		return false
	if not _parse_gestures(gestures_root):
		return false
	_loaded = true
	return true


func is_loaded() -> bool:
	return _loaded


func errors() -> PackedStringArray:
	return _errors.duplicate()


func pie_motor() -> PieMotorConfig:
	return _pie_motor


func decision_motor() -> DecisionGestureConfig:
	return _decision_motor


func gesture_bindings() -> InteractionGestureBindings:
	return _gesture_bindings


func feel_profile_values(profile_key: StringName) -> Dictionary:
	var key: String = String(profile_key)
	if _feel_profiles.has(key):
		return (_feel_profiles[key] as Dictionary).duplicate(true)
	return {}


func _load_json_object(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		_fail(NotLightL10n.text("interaction.config.file_open_failed", {"path": path}))
		return {}
	var text: String = file.get_as_text()
	file.close()
	var parser: JSON = JSON.new()
	var parse_error: Error = parser.parse(text)
	if parse_error != OK:
		_fail(NotLightL10n.text("interaction.config.file_parse_failed", {"path": path, "line": parser.get_error_line(), "error": parser.get_error_message()}))
		return {}
	var parsed: Variant = parser.data
	if parsed is not Dictionary:
		_fail(NotLightL10n.text("interaction.config.root_object_required", {"path": path}))
		return {}
	return parsed as Dictionary


func _validate_header(root: Dictionary, expected_schema: String, path: String) -> bool:
	if String(root.get("schema", "")) != expected_schema:
		_fail(NotLightL10n.text("interaction.config.invalid_schema", {"path": path}))
		return false
	if int(root.get("version", 0)) != SUPPORTED_VERSION:
		_fail(NotLightL10n.text("interaction.config.unsupported_version", {"path": path}))
		return false
	return true


func _parse_pie_motor(source_variant: Variant) -> bool:
	if source_variant is not Dictionary:
		_fail(NotLightL10n.text("interaction.config.section_object_required", {"section": "motor.json / pie"}))
		return false
	var source: Dictionary = source_variant as Dictionary
	var required: PackedStringArray = PackedStringArray([
		"inner_radius", "outer_radius", "min_outer_radius", "edge_margin", "root_sector_steps",
		"submenu_sector_steps", "submenu_bridge_radius", "icon_size", "root_label_width",
		"root_font_size", "child_font_size", "hint_font_size", "label_min_font_size",
		"label_max_lines", "label_line_gap", "tap_threshold_ms", "side_radius",
		"side_inner_radius", "side_gap", "half_ring_thickness", "half_ring_gap",
		"pointer_trail_sample_distance", "directional_root_deadzone_factor",
		"directional_side_deadzone_factor", "directional_root_reentry_dwell_ms"
	])
	if not _has_keys(source, required, "motor.json pie"):
		return false
	_pie_motor.inner_radius = float(source["inner_radius"])
	_pie_motor.outer_radius = float(source["outer_radius"])
	_pie_motor.min_outer_radius = float(source["min_outer_radius"])
	_pie_motor.edge_margin = float(source["edge_margin"])
	_pie_motor.root_sector_steps = int(source["root_sector_steps"])
	_pie_motor.submenu_sector_steps = int(source["submenu_sector_steps"])
	_pie_motor.submenu_bridge_radius = float(source["submenu_bridge_radius"])
	_pie_motor.icon_size = float(source["icon_size"])
	_pie_motor.root_label_width = float(source["root_label_width"])
	_pie_motor.root_font_size = int(source["root_font_size"])
	_pie_motor.child_font_size = int(source["child_font_size"])
	_pie_motor.hint_font_size = int(source["hint_font_size"])
	_pie_motor.label_min_font_size = int(source["label_min_font_size"])
	_pie_motor.label_max_lines = int(source["label_max_lines"])
	_pie_motor.label_line_gap = float(source["label_line_gap"])
	_pie_motor.tap_threshold_ms = int(source["tap_threshold_ms"])
	_pie_motor.side_radius = float(source["side_radius"])
	_pie_motor.side_inner_radius = float(source["side_inner_radius"])
	_pie_motor.side_gap = float(source["side_gap"])
	_pie_motor.half_ring_thickness = float(source["half_ring_thickness"])
	_pie_motor.half_ring_gap = float(source["half_ring_gap"])
	_pie_motor.pointer_trail_sample_distance = float(source["pointer_trail_sample_distance"])
	_pie_motor.directional_root_deadzone_factor = float(source["directional_root_deadzone_factor"])
	_pie_motor.directional_side_deadzone_factor = float(source["directional_side_deadzone_factor"])
	_pie_motor.directional_root_reentry_dwell_ms = int(source["directional_root_reentry_dwell_ms"])
	return _validate_pie_motor()


func _validate_pie_motor() -> bool:
	var ok: bool = true
	ok = _require_range(_pie_motor.inner_radius, 24.0, 180.0, "pie.inner_radius") and ok
	ok = _require_range(_pie_motor.outer_radius, 96.0, 420.0, "pie.outer_radius") and ok
	ok = _require_range(_pie_motor.min_outer_radius, 80.0, _pie_motor.outer_radius, "pie.min_outer_radius") and ok
	if _pie_motor.outer_radius <= _pie_motor.inner_radius + 32.0:
		_fail(NotLightL10n.text("interaction.config.pie_ring_too_thin"))
		ok = false
	ok = _require_range(_pie_motor.edge_margin, 0.0, 96.0, "pie.edge_margin") and ok
	ok = _require_int_range(_pie_motor.root_sector_steps, 8, 96, "pie.root_sector_steps") and ok
	ok = _require_int_range(_pie_motor.submenu_sector_steps, 8, 96, "pie.submenu_sector_steps") and ok
	ok = _require_range(_pie_motor.submenu_bridge_radius, 4.0, 64.0, "pie.submenu_bridge_radius") and ok
	ok = _require_range(_pie_motor.icon_size, 12.0, 64.0, "pie.icon_size") and ok
	ok = _require_range(_pie_motor.root_label_width, 64.0, 240.0, "pie.root_label_width") and ok
	ok = _require_int_range(_pie_motor.root_font_size, 10, 32, "pie.root_font_size") and ok
	ok = _require_int_range(_pie_motor.child_font_size, 9, 30, "pie.child_font_size") and ok
	ok = _require_int_range(_pie_motor.hint_font_size, 8, 24, "pie.hint_font_size") and ok
	ok = _require_int_range(_pie_motor.label_min_font_size, 8, _pie_motor.root_font_size, "pie.label_min_font_size") and ok
	ok = _require_int_range(_pie_motor.label_max_lines, 1, 5, "pie.label_max_lines") and ok
	ok = _require_range(_pie_motor.label_line_gap, 0.0, 8.0, "pie.label_line_gap") and ok
	ok = _require_int_range(_pie_motor.tap_threshold_ms, 40, 600, "pie.tap_threshold_ms") and ok
	ok = _require_range(_pie_motor.side_radius, 72.0, 280.0, "pie.side_radius") and ok
	ok = _require_range(_pie_motor.side_inner_radius, 20.0, _pie_motor.side_radius - 16.0, "pie.side_inner_radius") and ok
	ok = _require_range(_pie_motor.side_gap, 0.0, 160.0, "pie.side_gap") and ok
	ok = _require_range(_pie_motor.half_ring_thickness, 48.0, 240.0, "pie.half_ring_thickness") and ok
	ok = _require_range(_pie_motor.half_ring_gap, 0.0, 96.0, "pie.half_ring_gap") and ok
	ok = _require_range(_pie_motor.pointer_trail_sample_distance, 2.0, 32.0, "pie.pointer_trail_sample_distance") and ok
	ok = _require_range(_pie_motor.directional_root_deadzone_factor, 0.2, 0.95, "pie.directional_root_deadzone_factor") and ok
	ok = _require_range(_pie_motor.directional_side_deadzone_factor, 0.2, 0.95, "pie.directional_side_deadzone_factor") and ok
	ok = _require_int_range(_pie_motor.directional_root_reentry_dwell_ms, 0, 500, "pie.directional_root_reentry_dwell_ms") and ok
	return ok


func _parse_decision_motor(source_variant: Variant) -> bool:
	if source_variant is not Dictionary:
		_fail(NotLightL10n.text("interaction.config.section_object_required", {"section": "motor.json / binary_decision"}))
		return false
	var source: Dictionary = source_variant as Dictionary
	var required: PackedStringArray = PackedStringArray(["inner_radius", "outer_radius", "deadzone_radius", "sector_steps", "label_width", "font_size", "vertical_axis_ratio"])
	if not _has_keys(source, required, "motor.json binary_decision"):
		return false
	_decision_motor.inner_radius = float(source["inner_radius"])
	_decision_motor.outer_radius = float(source["outer_radius"])
	_decision_motor.deadzone_radius = float(source["deadzone_radius"])
	_decision_motor.sector_steps = int(source["sector_steps"])
	_decision_motor.label_width = float(source["label_width"])
	_decision_motor.font_size = int(source["font_size"])
	_decision_motor.vertical_axis_ratio = float(source["vertical_axis_ratio"])
	var ok: bool = true
	ok = _require_range(_decision_motor.inner_radius, 16.0, 100.0, "binary_decision.inner_radius") and ok
	ok = _require_range(_decision_motor.outer_radius, _decision_motor.inner_radius + 20.0, 240.0, "binary_decision.outer_radius") and ok
	ok = _require_range(_decision_motor.deadzone_radius, 8.0, _decision_motor.inner_radius, "binary_decision.deadzone_radius") and ok
	ok = _require_int_range(_decision_motor.sector_steps, 8, 96, "binary_decision.sector_steps") and ok
	ok = _require_range(_decision_motor.label_width, 48.0, 240.0, "binary_decision.label_width") and ok
	ok = _require_int_range(_decision_motor.font_size, 9, 30, "binary_decision.font_size") and ok
	ok = _require_range(_decision_motor.vertical_axis_ratio, 0.2, 1.0, "binary_decision.vertical_axis_ratio") and ok
	return ok


func _parse_feel_profiles(source_variant: Variant) -> bool:
	if source_variant is not Dictionary:
		_fail(NotLightL10n.text("interaction.config.section_object_required", {"section": "motor.json / feel_profiles"}))
		return false
	var source: Dictionary = source_variant as Dictionary
	for profile_name: String in ["official", "juice", "absurd", "why"]:
		var profile_variant: Variant = source.get(profile_name, null)
		if profile_variant is not Dictionary:
			_fail(NotLightL10n.text("interaction.config.missing_feel_profile", {"profile": profile_name}))
			return false
		var profile: Dictionary = profile_variant as Dictionary
		var required: PackedStringArray = PackedStringArray(["selected_scale", "orbit_amplitude", "trail_points", "decorative_rings", "glow_alpha", "shadow_expansion", "rotation_scale", "rotation_limit", "hover_pulse_decay", "shockwave_decay", "center_punch_strength"])
		if not _has_keys(profile, required, "feel profile %s" % profile_name):
			return false
		if not _validate_feel_profile(profile, profile_name):
			return false
		_feel_profiles[profile_name] = profile.duplicate(true)
	return true


func _validate_feel_profile(profile: Dictionary, name: String) -> bool:
	var ok: bool = true
	ok = _require_range(float(profile["selected_scale"]), 0.8, 1.5, "%s.selected_scale" % name) and ok
	ok = _require_range(float(profile["orbit_amplitude"]), 0.0, 40.0, "%s.orbit_amplitude" % name) and ok
	ok = _require_int_range(int(profile["trail_points"]), 0, 64, "%s.trail_points" % name) and ok
	ok = _require_int_range(int(profile["decorative_rings"]), 0, 12, "%s.decorative_rings" % name) and ok
	ok = _require_range(float(profile["glow_alpha"]), 0.0, 0.5, "%s.glow_alpha" % name) and ok
	ok = _require_range(float(profile["shadow_expansion"]), 0.0, 80.0, "%s.shadow_expansion" % name) and ok
	ok = _require_range(float(profile["rotation_scale"]), 0.0, 0.03, "%s.rotation_scale" % name) and ok
	ok = _require_range(float(profile["rotation_limit"]), 0.0, 0.25, "%s.rotation_limit" % name) and ok
	ok = _require_range(float(profile["hover_pulse_decay"]), 0.2, 20.0, "%s.hover_pulse_decay" % name) and ok
	ok = _require_range(float(profile["shockwave_decay"]), 0.2, 20.0, "%s.shockwave_decay" % name) and ok
	ok = _require_range(float(profile["center_punch_strength"]), 0.0, 40.0, "%s.center_punch_strength" % name) and ok
	return ok


func _parse_gestures(root: Dictionary) -> bool:
	var pie_variant: Variant = root.get("pie", null)
	var decision_variant: Variant = root.get("binary_decision", null)
	if pie_variant is not Dictionary or decision_variant is not Dictionary:
		_fail(NotLightL10n.text("interaction.config.gesture_sections_required"))
		return false
	var pie: Dictionary = pie_variant as Dictionary
	var decision: Dictionary = decision_variant as Dictionary
	if not _has_keys(pie, PackedStringArray(["trigger_physical_key", "cancel_key", "text_input_requires_command_modifier"]), "gestures.json pie"):
		return false
	if not _has_keys(decision, PackedStringArray(["trigger_physical_key", "cancel_key", "text_input_requires_command_modifier"]), "gestures.json binary_decision"):
		return false
	_gesture_bindings.pie_trigger_key = _parse_key(String(pie["trigger_physical_key"]), "pie.trigger_physical_key")
	_gesture_bindings.pie_cancel_key = _parse_key(String(pie["cancel_key"]), "pie.cancel_key")
	_gesture_bindings.pie_text_input_requires_command_modifier = bool(pie["text_input_requires_command_modifier"])
	_gesture_bindings.decision_trigger_key = _parse_key(String(decision["trigger_physical_key"]), "binary_decision.trigger_physical_key")
	_gesture_bindings.decision_cancel_key = _parse_key(String(decision["cancel_key"]), "binary_decision.cancel_key")
	_gesture_bindings.decision_text_input_requires_command_modifier = bool(decision["text_input_requires_command_modifier"])
	return _errors.is_empty()


func _parse_key(value: String, field: String) -> Key:
	var key: Key = OS.find_keycode_from_string(value.strip_edges())
	if key == KEY_NONE:
		_fail(NotLightL10n.text("interaction.config.unknown_key", {"field": field, "value": value}))
	return key


func _has_keys(source: Dictionary, keys: PackedStringArray, context: String) -> bool:
	for key: String in keys:
		if not source.has(key):
			_fail(NotLightL10n.text("interaction.config.missing_field", {"context": context, "field": key}))
			return false
	return true


func _require_range(value: float, minimum: float, maximum: float, field: String) -> bool:
	if not is_finite(value) or value < minimum or value > maximum:
		_fail(NotLightL10n.text("interaction.config.value_out_of_range", {"field": field}))
		return false
	return true


func _require_int_range(value: int, minimum: int, maximum: int, field: String) -> bool:
	if value < minimum or value > maximum:
		_fail(NotLightL10n.text("interaction.config.value_out_of_range", {"field": field}))
		return false
	return true


func _fail(message: String) -> void:
	_errors.append(message)
	push_error(message)
