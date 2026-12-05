# SPDX-License-Identifier: GPL-3.0-or-later
class_name AppActionDefinition
extends RefCounted

enum SubmenuStyle {
	AUTO,
	SIDE,
	HALF,
}

var action_id: StringName = &""
var label_key: String = ""
var icon_path: String = ""
var slot: int = 0
var destructive: bool = false
var enabled: bool = true
# Optional typed string argument for dynamic actions such as opening a recent board.
# Static action metadata stays in the catalog; user data is never encoded into action IDs.
var argument: String = ""
var label_override: String = ""
var submenu_style: SubmenuStyle = SubmenuStyle.AUTO
var children: Array[AppActionDefinition] = []


static func make(
	id: StringName,
	localized_label_key: String,
	direction_slot: int,
	icon_resource_path: String = "",
	is_destructive: bool = false
) -> AppActionDefinition:
	var result: AppActionDefinition = AppActionDefinition.new()
	result.action_id = id
	result.label_key = localized_label_key
	result.slot = clampi(direction_slot, 0, 7)
	result.icon_path = icon_resource_path
	result.destructive = is_destructive
	return result


static func make_group(
	id: StringName,
	localized_label_key: String,
	direction_slot: int,
	group_children: Array[AppActionDefinition],
	icon_resource_path: String = "",
	style: SubmenuStyle = SubmenuStyle.AUTO
) -> AppActionDefinition:
	var result: AppActionDefinition = make(id, localized_label_key, direction_slot, icon_resource_path)
	result.children = group_children.duplicate()
	result.submenu_style = style
	return result


static func make_dynamic(
	id: StringName,
	display_label: String,
	direction_slot: int,
	action_argument: String,
	icon_resource_path: String = ""
) -> AppActionDefinition:
	var result: AppActionDefinition = make(id, "", direction_slot, icon_resource_path)
	result.label_override = display_label
	result.argument = action_argument
	return result


func display_label() -> String:
	if not label_override.is_empty():
		return label_override
	var localized: String = NotLightL10n.text(label_key)
	if label_key.is_empty() or localized == label_key:
		# A missing translation is a developer error, but exposing a dotted
		# technical identifier inside a gesture UI is a user-facing failure. Keep
		# the validator loud while providing a readable runtime safety net.
		push_warning(NotLightL10n.text("pie.warning.missing_localization", {"key": label_key}))
		return NotLightL10n.text("pie.fallback.action")
	return localized


func has_children() -> bool:
	return not children.is_empty()
