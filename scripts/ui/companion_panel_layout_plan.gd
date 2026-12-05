# SPDX-License-Identifier: GPL-3.0-or-later
class_name CompanionPanelLayoutPlan
extends RefCounted

var workspace_rect: Rect2 = Rect2()
var companion_rect: Rect2 = Rect2()
var workspace_visible: bool = true
var side_by_side: bool = true


func configure(workspace: Rect2, companion: Rect2, show_workspace: bool, use_side_by_side: bool) -> CompanionPanelLayoutPlan:
	workspace_rect = workspace
	companion_rect = companion
	workspace_visible = show_workspace
	side_by_side = use_side_by_side
	return self
