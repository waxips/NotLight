# SPDX-License-Identifier: GPL-3.0-or-later
class_name AppActionEnvironment
extends RefCounted

# Runtime targets available to contextual/motor semantic action handlers.
# Conventional UI and application hotkeys may call the same semantic screen/domain
# actions directly; they are peers, not clients that must route through Pie.
var surface: Control
var hub_screen: HubScreen
var board_screen: BoardScreen


static func from_screens(hub: HubScreen, board: BoardScreen) -> AppActionEnvironment:
	var result: AppActionEnvironment = AppActionEnvironment.new()
	result.hub_screen = hub
	result.board_screen = board
	result.surface = hub if hub != null else board
	return result


func active_resource_preview() -> AssetPreviewOverlay:
	if hub_screen != null:
		var hub_preview: AssetPreviewOverlay = hub_screen.get_active_resource_preview()
		if hub_preview != null:
			return hub_preview
	if board_screen != null:
		return board_screen.get_active_resource_preview()
	return null
