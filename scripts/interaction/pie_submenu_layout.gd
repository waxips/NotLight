# SPDX-License-Identifier: GPL-3.0-or-later
class_name PieSubmenuLayout
extends RefCounted

var style: AppActionDefinition.SubmenuStyle = AppActionDefinition.SubmenuStyle.SIDE
var side_center: Vector2 = Vector2.ZERO
var half_arc_center_angle: float = -PI * 0.5
var half_arc_span: float = PI
var score: float = -100000.0
var valid: bool = false
