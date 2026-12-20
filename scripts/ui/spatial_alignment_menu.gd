# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightSpatialAlignmentMenu
extends RefCounted

static func populate_menu(menu: MenuButton, count: int) -> void:
	var popup: PopupMenu = menu.get_popup()
	popup.clear()
	for index: int in range(BoardSpatialAlignment.KEYS.size()):
		if index == 6: popup.add_separator()
		popup.add_item(NotLightL10n.text(BoardSpatialAlignment.KEYS[index]), index)
		popup.set_item_disabled(popup.item_count - 1, count < (3 if index >= 6 else 2))

