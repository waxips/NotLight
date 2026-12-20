# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	# Exercise the real header builder without loading a user's library or boards.
	var view: AssetLibraryView = AssetLibraryView.new()
	view.set_compact_mode(true)
	var header: VBoxContainer = VBoxContainer.new()
	view.add_child(header)
	view._build_header(header)
	var views: MenuButton = header.find_child("CompactViewsMenu", true, false) as MenuButton
	assert(views != null, "Compact library views menu missing")
	var menu: PopupMenu = views.get_popup()
	assert(menu.item_count == 4, "Compact library must expose four views")
	var actions: Array[int] = []
	view.feed_requested.connect(func() -> void: actions.append(0))
	view.spatial_requested.connect(func() -> void: actions.append(1))
	view.resource_graph_requested.connect(func() -> void: actions.append(2))
	view.notes_graph_requested.connect(func() -> void: actions.append(3))
	for index: int in range(4):
		assert(menu.get_item_id(index) == index, "Unexpected compact library menu ID")
		menu.id_pressed.emit(index)
	assert(actions == [0, 1, 2, 3], "Compact library menu routed an incorrect action")
	menu.id_pressed.emit(99)
	assert(actions.size() == 4, "Unknown menu ID must not dispatch an action")
	menu.set_item_text(0, "stale label")
	menu.about_to_popup.emit()
	for index: int in range(4):
		assert(menu.get_item_text(index) == NotLightL10n.text(AssetLibraryView.COMPACT_VIEW_KEYS[index]), "Compact library menu label was not refreshed")
	view.free()
	print("NotLight compact library menu smoke test passed.")
	quit(0)
