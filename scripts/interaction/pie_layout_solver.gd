# SPDX-License-Identifier: GPL-3.0-or-later
class_name PieLayoutSolver
extends RefCounted

# Geometry solver deliberately owns no input or rendering state. It turns a
# root location + requested submenu style into a viewport-safe layout. This
# keeps the motor geometry testable and lets visual juice reuse the exact same
# solved geometry instead of inventing a second hit-test world.

const SIDE_CANDIDATE_OFFSETS: Array[float] = [
	0.0,
	-PI / 8.0,
	PI / 8.0,
	-PI / 4.0,
	PI / 4.0,
	-3.0 * PI / 8.0,
	3.0 * PI / 8.0,
	-PI / 2.0,
	PI / 2.0,
	PI,
]
const EDGE_SAMPLE_MARGIN: float = 16.0
const SIDE_VISUAL_MARGIN: float = 30.0
const FALLBACK_SIDE_SCORE: float = -5000.0
const SIDE_STYLE_FALLBACK_THRESHOLD: float = -4000.0


static func solve(
	viewport_size: Vector2,
	root_center: Vector2,
	parent_slot: int,
	child_count: int,
	requested_style: AppActionDefinition.SubmenuStyle,
	root_outer_radius: float,
	side_radius: float,
	side_gap: float,
	half_outer_radius: float
) -> PieSubmenuLayout:
	var side: PieSubmenuLayout = _best_side_candidate(
		viewport_size,
		root_center,
		parent_slot,
		root_outer_radius,
		side_radius,
		side_gap
	)
	var half: PieSubmenuLayout = _best_half_candidate(
		viewport_size,
		root_center,
		parent_slot,
		maxi(1, child_count),
		half_outer_radius
	)
	if requested_style == AppActionDefinition.SubmenuStyle.SIDE:
		# A side-wheel request is a preference, not permission to create an
		# unreachable child menu. Near a constrained edge the side solver may have to
		# use its emergency fallback; prefer a valid half-pie instead when it gives the
		# user a cleaner second gesture.
		return half if side.score <= SIDE_STYLE_FALLBACK_THRESHOLD and half.valid else side
	if requested_style == AppActionDefinition.SubmenuStyle.HALF:
		return half if half.valid else side
	# SMART/AUTO: detached side wheels scale better for larger families, while a
	# compact half-pie is faster for two or three choices and near constrained
	# edges. Scores include edge clearance and directional alignment.
	if child_count >= 4 and side.valid and side.score > half.score - 24.0:
		return side
	if child_count <= 3 and half.valid and half.score > side.score - 8.0:
		return half
	if side.valid and (not half.valid or side.score >= half.score):
		return side
	if half.valid:
		return half
	return side


static func _best_side_candidate(
	viewport_size: Vector2,
	root_center: Vector2,
	parent_slot: int,
	root_outer_radius: float,
	side_radius: float,
	side_gap: float
) -> PieSubmenuLayout:
	var result: PieSubmenuLayout = PieSubmenuLayout.new()
	result.style = AppActionDefinition.SubmenuStyle.SIDE
	var parent_angle: float = _slot_angle(parent_slot)
	var distance: float = root_outer_radius + side_radius + side_gap
	var required_distance: float = distance - 2.0
	var best_score: float = -100000.0
	for offset: float in SIDE_CANDIDATE_OFFSETS:
		var candidate_angle: float = parent_angle + offset
		var candidate: Vector2 = root_center + Vector2.from_angle(candidate_angle) * distance
		var edge_clearance: float = _circle_edge_clearance(candidate, side_radius + SIDE_VISUAL_MARGIN, viewport_size)
		if edge_clearance < 0.0:
			continue
		if candidate.distance_to(root_center) < required_distance:
			continue
		var alignment: float = cos(offset)
		var score: float = minf(edge_clearance, 120.0) * 1.4 + alignment * 85.0 - absf(offset) * 16.0
		if score > best_score:
			best_score = score
			result.side_center = candidate
			result.valid = true
	if not result.valid:
		# If the preferred direction points off-screen, do not merely clamp that one
		# point: clamping can collapse the child wheel back onto the root and make the
		# submenu feel as if it never opened. Search the entire safe viewport boundary
		# and choose the most separated, directionally sensible fallback instead.
		var margin: float = side_radius + SIDE_VISUAL_MARGIN
		var min_x: float = margin
		var max_x: float = viewport_size.x - margin
		var min_y: float = margin
		var max_y: float = viewport_size.y - margin
		if max_x >= min_x and max_y >= min_y:
			var outward: Vector2 = Vector2.from_angle(parent_angle)
			var desired: Vector2 = root_center + outward * distance
			var middle_x: float = (min_x + max_x) * 0.5
			var middle_y: float = (min_y + max_y) * 0.5
			var candidates: PackedVector2Array = PackedVector2Array([
				Vector2(clampf(desired.x, min_x, max_x), clampf(desired.y, min_y, max_y)),
				Vector2(min_x, min_y),
				Vector2(max_x, min_y),
				Vector2(min_x, max_y),
				Vector2(max_x, max_y),
				Vector2(middle_x, min_y),
				Vector2(middle_x, max_y),
				Vector2(min_x, middle_y),
				Vector2(max_x, middle_y),
			])
			var fallback_score: float = -100000.0
			for candidate: Vector2 in candidates:
				if _circle_edge_clearance(candidate, side_radius + SIDE_VISUAL_MARGIN, viewport_size) < -0.01:
					continue
				var delta: Vector2 = candidate - root_center
				var separation: float = delta.length()
				if separation <= 0.001:
					continue
				var alignment: float = outward.dot(delta / separation)
				var overlap_penalty: float = maxf(0.0, required_distance - separation) * 5.0
				var score: float = minf(separation, required_distance * 1.6) * 1.6 + alignment * 52.0 - overlap_penalty
				if score > fallback_score:
					fallback_score = score
					result.side_center = candidate
					result.valid = true
			if result.valid:
				result.score = FALLBACK_SIDE_SCORE + clampf(fallback_score, 0.0, 900.0) * 0.1
		if not result.valid:
			# Extremely small windows cannot physically fit both circles. Keep the menu
			# alive at a deterministic viewport-safe center so callers can still fall back
			# to another style instead of receiving an invalid layout.
			result.side_center = viewport_size * 0.5
			result.score = FALLBACK_SIDE_SCORE - 1000.0
			result.valid = true
	else:
		result.score = best_score
	return result


static func _best_half_candidate(
	viewport_size: Vector2,
	root_center: Vector2,
	parent_slot: int,
	child_count: int,
	half_outer_radius: float
) -> PieSubmenuLayout:
	var result: PieSubmenuLayout = PieSubmenuLayout.new()
	result.style = AppActionDefinition.SubmenuStyle.HALF
	var span_degrees: float = clampf(44.0 + float(child_count) * 36.0, 116.0, 180.0)
	var span: float = deg_to_rad(span_degrees)
	var parent_angle: float = _slot_angle(parent_slot)
	var inward: Vector2 = viewport_size * 0.5 - root_center
	var inward_angle: float = parent_angle if inward.length() <= 0.001 else inward.angle()
	var candidates: PackedFloat32Array = PackedFloat32Array([
		parent_angle,
		parent_angle - PI / 6.0,
		parent_angle + PI / 6.0,
		parent_angle - PI / 3.0,
		parent_angle + PI / 3.0,
		inward_angle,
		lerp_angle(parent_angle, inward_angle, 0.5),
	])
	var best_score: float = -100000.0
	for candidate_angle: float in candidates:
		var clearance: float = _half_arc_clearance(root_center, candidate_angle, span, half_outer_radius, viewport_size)
		if clearance < -8.0:
			continue
		var score: float = minf(clearance, 120.0) * 1.7 - _angle_distance(candidate_angle, parent_angle) * 42.0
		if score > best_score:
			best_score = score
			result.half_arc_center_angle = candidate_angle
			result.half_arc_span = span
			result.valid = true
	result.score = best_score
	return result


static func _half_arc_clearance(
	root_center: Vector2,
	arc_center_angle: float,
	span: float,
	radius: float,
	viewport_size: Vector2
) -> float:
	const SAMPLE_COUNT: int = 13
	var minimum_clearance: float = 100000.0
	for sample: int in range(SAMPLE_COUNT):
		var t: float = float(sample) / float(SAMPLE_COUNT - 1)
		var angle: float = lerpf(arc_center_angle - span * 0.5, arc_center_angle + span * 0.5, t)
		var point: Vector2 = root_center + Vector2.from_angle(angle) * (radius + EDGE_SAMPLE_MARGIN)
		var clearance: float = minf(
			minf(point.x, viewport_size.x - point.x),
			minf(point.y, viewport_size.y - point.y)
		)
		minimum_clearance = minf(minimum_clearance, clearance)
	return minimum_clearance


static func _circle_edge_clearance(point: Vector2, radius: float, viewport_size: Vector2) -> float:
	return minf(
		minf(point.x - radius, viewport_size.x - point.x - radius),
		minf(point.y - radius, viewport_size.y - point.y - radius)
	)


static func _angle_distance(first: float, second: float) -> float:
	return absf(fposmod(first - second + PI, TAU) - PI)


static func _slot_angle(slot: int) -> float:
	return -PI * 0.5 + float(clampi(slot, 0, 7)) * PI * 0.25
