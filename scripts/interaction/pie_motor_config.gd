# SPDX-License-Identifier: GPL-3.0-or-later
class_name PieMotorConfig
extends RefCounted

# Stable eight-slot grammar stays a code invariant. Everything below is motor
# geometry/presentation tuning and may be edited in config/interaction/motor.json.
var inner_radius: float = 64.0
var outer_radius: float = 232.0
var min_outer_radius: float = 176.0
var edge_margin: float = 16.0
var root_sector_steps: int = 34
var submenu_sector_steps: int = 34
var submenu_bridge_radius: float = 20.0
var icon_size: float = 28.0
var root_label_width: float = 136.0
var root_font_size: int = 18
var child_font_size: int = 16
var hint_font_size: int = 11
var label_min_font_size: int = 11
var label_max_lines: int = 3
var label_line_gap: float = 2.0
var tap_threshold_ms: int = 160
var side_radius: float = 148.0
var side_inner_radius: float = 44.0
var side_gap: float = 38.0
var half_ring_thickness: float = 128.0
var half_ring_gap: float = 16.0
var pointer_trail_sample_distance: float = 8.0
var directional_root_deadzone_factor: float = 0.62
var directional_side_deadzone_factor: float = 0.72
var directional_root_reentry_dwell_ms: int = 90
