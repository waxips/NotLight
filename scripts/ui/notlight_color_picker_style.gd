# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightColorPickerStyle
extends RefCounted

const COMPACT_MINIMUM_SIZE: Vector2 = Vector2(264.0, 286.0)


static func configure_picker(picker: ColorPicker, allow_alpha: bool, advanced: bool, show_modes: bool = true) -> void:
	if picker == null:
		return
	picker.edit_alpha = allow_alpha
	picker.deferred_mode = true
	picker.presets_visible = false
	picker.can_add_swatches = false
	picker.sampler_visible = false
	picker.color_modes_visible = advanced and show_modes
	picker.sliders_visible = advanced
	picker.hex_visible = advanced
	picker.picker_shape = ColorPicker.SHAPE_HSV_RECTANGLE
	picker.add_theme_constant_override("sv_width", 216)
	picker.add_theme_constant_override("sv_height", 168)
	picker.add_theme_constant_override("margin", 6)
	picker.custom_minimum_size = COMPACT_MINIMUM_SIZE


static func configure_button_popup(button: ColorPickerButton, viewport_height: float, allow_alpha: bool = false) -> void:
	if button == null:
		return
	configure_picker(button.get_picker(), allow_alpha, true)
	# In Godot 4.4 the signal belongs to the internal PopupPanel (Window),
	# not ColorPickerButton. Refresh the theme before each opening.
	var popup: PopupPanel = button.get_popup()
	if popup != null:
		var callback: Callable = _inherit_popup_theme.bind(button)
		if not popup.about_to_popup.is_connected(callback):
			popup.about_to_popup.connect(callback)
		_inherit_popup_theme(button)
		var height: float=viewport_height
		if button.is_inside_tree(): height=button.get_viewport_rect().size.y
		if height<100: height=720.0
		var usable_height: int = maxi(330, int(height) - 48)
		popup.min_size = Vector2i(292, 320)
		popup.max_size = Vector2i(364, mini(560, usable_height))


static func _inherit_popup_theme(button: ColorPickerButton) -> void:
	if not is_instance_valid(button): return
	var node: Node=button
	var inherited: Theme=null
	while node!=null:
		if node is Control and (node as Control).theme!=null:
			inherited=(node as Control).theme; break
		if node is Window and (node as Window).theme!=null:
			inherited=(node as Window).theme; break
		node=node.get_parent()
	if inherited==null: return
	button.get_popup().theme=inherited
	button.get_picker().theme=inherited
