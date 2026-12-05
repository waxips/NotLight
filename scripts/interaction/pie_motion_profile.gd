# SPDX-License-Identifier: GPL-3.0-or-later
class_name PieMotionProfile
extends RefCounted

# Pure presentation tuning. Nothing here is allowed to gate or postpone the
# semantic action: the action layer stays immediate while these values only
# change how the control catches up visually. Built-in profile values live in
# config/interaction/motor.json so feel experiments do not require code edits.
var selected_scale: float = 1.018
var orbit_amplitude: float = 0.0
var trail_points: int = 0
var decorative_rings: int = 0
var glow_alpha: float = 0.0
var shadow_expansion: float = 12.0
var rotation_scale: float = 0.0
var rotation_limit: float = 0.0
var hover_pulse_decay: float = 8.0
var shockwave_decay: float = 3.5
var center_punch_strength: float = 0.0


static func for_feel(feel: int, reactivity: float) -> PieMotionProfile:
	var result: PieMotionProfile = PieMotionProfile.new()
	var profile_key: StringName = _profile_key(feel)
	var values: Dictionary = InteractionConfigCatalog.feel_profile_values(profile_key)
	if not values.is_empty():
		result.selected_scale = float(values.get("selected_scale", result.selected_scale))
		result.orbit_amplitude = float(values.get("orbit_amplitude", result.orbit_amplitude))
		result.trail_points = int(values.get("trail_points", result.trail_points))
		result.decorative_rings = int(values.get("decorative_rings", result.decorative_rings))
		result.glow_alpha = float(values.get("glow_alpha", result.glow_alpha))
		result.shadow_expansion = float(values.get("shadow_expansion", result.shadow_expansion))
		result.rotation_scale = float(values.get("rotation_scale", result.rotation_scale))
		result.rotation_limit = float(values.get("rotation_limit", result.rotation_limit))
		result.hover_pulse_decay = float(values.get("hover_pulse_decay", result.hover_pulse_decay))
		result.shockwave_decay = float(values.get("shockwave_decay", result.shockwave_decay))
		result.center_punch_strength = float(values.get("center_punch_strength", result.center_punch_strength))
	var scale: float = clampf(reactivity, 0.35, 2.5)
	var visual_scale: float = lerpf(0.68, 1.55, inverse_lerp(0.35, 2.5, scale))
	result.orbit_amplitude *= visual_scale
	result.glow_alpha *= visual_scale
	result.center_punch_strength *= visual_scale
	return result


static func _profile_key(feel: int) -> StringName:
	match feel:
		AppSettingsStore.InteractionFeel.JUICE:
			return &"juice"
		AppSettingsStore.InteractionFeel.ABSURD:
			return &"absurd"
		AppSettingsStore.InteractionFeel.WHY:
			return &"why"
	return &"official"
