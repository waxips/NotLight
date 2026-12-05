# SPDX-License-Identifier: GPL-3.0-or-later
class_name CompanionPanelLayout
extends RefCounted

# Shared geometry primitive for a primary modal workspace plus a temporary
# companion surface. It deliberately owns geometry only: neither participant
# needs to know what the other panel contains or how it handles input.
static func horizontal(
	viewport_size: Vector2,
	workspace_preferred: Vector2,
	workspace_minimum: Vector2,
	companion_preferred_width: float,
	companion_minimum_width: float,
	gap: float,
	margin: float,
	max_height_ratio: float
) -> CompanionPanelLayoutPlan:
	var plan: CompanionPanelLayoutPlan = CompanionPanelLayoutPlan.new()
	var safe_margin: float = maxf(0.0, margin)
	var safe_gap: float = maxf(0.0, gap)
	var available_width: float = maxf(1.0, viewport_size.x - safe_margin * 2.0)
	var available_height: float = maxf(1.0, viewport_size.y - safe_margin * 2.0)
	var ratio_height: float = viewport_size.y * clampf(max_height_ratio, 0.1, 1.0)
	var panel_height: float = minf(workspace_preferred.y, minf(available_height, ratio_height))
	panel_height = maxf(minf(workspace_minimum.y, available_height), panel_height)
	var top: float = floorf((viewport_size.y - panel_height) * 0.5)

	var workspace_min_width: float = minf(maxf(1.0, workspace_minimum.x), available_width)
	var companion_min_width: float = minf(maxf(1.0, companion_minimum_width), available_width)
	var minimum_pair_width: float = workspace_min_width + safe_gap + companion_min_width
	if available_width + 0.5 >= minimum_pair_width:
		var workspace_width: float = minf(maxf(workspace_min_width, workspace_preferred.x), available_width - safe_gap - companion_min_width)
		var companion_width: float = minf(maxf(companion_min_width, companion_preferred_width), available_width - safe_gap - workspace_width)
		var used_width: float = workspace_width + safe_gap + companion_width
		if used_width < available_width:
			var companion_growth: float = minf(companion_preferred_width - companion_width, available_width - used_width)
			companion_width += maxf(0.0, companion_growth)
			used_width = workspace_width + safe_gap + companion_width
		if used_width < available_width:
			var workspace_growth: float = minf(workspace_preferred.x - workspace_width, available_width - used_width)
			workspace_width += maxf(0.0, workspace_growth)
			used_width = workspace_width + safe_gap + companion_width
		var group_left: float = floorf((viewport_size.x - used_width) * 0.5)
		var companion_rect: Rect2 = Rect2(Vector2(group_left, top), Vector2(companion_width, panel_height))
		var workspace_rect: Rect2 = Rect2(Vector2(group_left + companion_width + safe_gap, top), Vector2(workspace_width, panel_height))
		return plan.configure(workspace_rect, companion_rect, true, true)

	# Below the minimum pair width there is no honest way to keep both surfaces
	# readable without overlap. Give the companion the usable workspace and
	# temporarily suppress only the primary panel; closing the companion restores
	# the primary workspace in-place. Card internals remain horizontal.
	var focus_width: float = minf(maxf(companion_min_width, companion_preferred_width), available_width)
	var focus_left: float = floorf((viewport_size.x - focus_width) * 0.5)
	var focus_rect: Rect2 = Rect2(Vector2(focus_left, top), Vector2(focus_width, panel_height))
	var hidden_workspace_width: float = minf(workspace_preferred.x, available_width)
	hidden_workspace_width = maxf(minf(workspace_min_width, available_width), hidden_workspace_width)
	var hidden_workspace_left: float = floorf((viewport_size.x - hidden_workspace_width) * 0.5)
	var hidden_workspace_rect: Rect2 = Rect2(Vector2(hidden_workspace_left, top), Vector2(hidden_workspace_width, panel_height))
	return plan.configure(hidden_workspace_rect, focus_rect, false, false)
