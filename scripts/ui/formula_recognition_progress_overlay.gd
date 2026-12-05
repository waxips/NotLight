# SPDX-License-Identifier: GPL-3.0-or-later
class_name FormulaRecognitionProgressOverlay
extends Control

signal cancel_requested(request_id: String)

var _request_id: String = ""
var _source_preview: TextureRect
var _status: Label
var _details: Label
var _details_button: Button
var _cancel_button: Button
var _error_mode: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_as_relative = false
	z_index = RenderingServer.CANVAS_ITEM_Z_MAX - 8
	visible = false
	_build_ui()


func open_for_image(request_id: String, image: Image) -> void:
	_request_id = request_id
	_error_mode = false
	_details.text = ""
	_details.visible = false
	_details_button.visible = false
	NotLightL10n.bind_text(_cancel_button, "common.cancel")
	if image != null and not image.is_empty():
		_source_preview.texture = ImageTexture.create_from_image(image)
	else:
		_source_preview.texture = null
	NotLightL10n.bind_text(_status, "formula.ocr.status.preparing")
	visible = true


func set_status_key(request_id: String, status_key: String) -> void:
	if request_id != _request_id or not visible or _error_mode:
		return
	NotLightL10n.bind_text(_status, status_key)


func show_error(request_id: String, message: String, detail: String = "") -> void:
	if request_id != _request_id:
		return
	_error_mode = true
	_status.text = message
	_details.text = detail.strip_edges().left(8192)
	_details.visible = false
	_details_button.visible = not _details.text.is_empty()
	NotLightL10n.bind_text(_cancel_button, "common.close")
	visible = true


func close() -> void:
	visible = false
	_request_id = ""
	_source_preview.texture = null
	_details.text = ""
	_details.visible = false
	_details_button.visible = false
	_error_mode = false


func is_open() -> bool:
	return visible


func active_request_id() -> String:
	return _request_id


func _build_ui() -> void:
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.0, 0.0, 0.46)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = "FloatingPanel"
	panel.custom_minimum_size = Vector2(520.0, 0.0)
	center.add_child(panel)

	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	panel.add_child(root)

	var title: Label = Label.new()
	NotLightL10n.bind_text(title, "formula.ocr.title")
	title.theme_type_variation = "SectionTitleLabel"
	root.add_child(title)

	var hint: Label = Label.new()
	NotLightL10n.bind_text(hint, "formula.ocr.transient_hint")
	hint.theme_type_variation = "CaptionLabel"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(hint)

	var preview_panel: PanelContainer = PanelContainer.new()
	preview_panel.theme_type_variation = "SoftPanel"
	preview_panel.custom_minimum_size = Vector2(0.0, 220.0)
	preview_panel.clip_contents = true
	root.add_child(preview_panel)
	var preview_center: CenterContainer = CenterContainer.new()
	preview_panel.add_child(preview_center)
	_source_preview = TextureRect.new()
	_source_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_source_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_source_preview.custom_minimum_size = Vector2(470.0, 200.0)
	preview_center.add_child(_source_preview)

	_status = Label.new()
	_status.theme_type_variation = "CaptionStrongLabel"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_status)

	_details_button = Button.new()
	NotLightL10n.bind_text(_details_button, "formula.editor.details")
	_details_button.theme_type_variation = "GhostButton"
	_details_button.visible = false
	_details_button.pressed.connect(func() -> void: _details.visible = not _details.visible)
	root.add_child(_details_button)

	_details = Label.new()
	_details.theme_type_variation = "CaptionLabel"
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.visible = false
	root.add_child(_details)

	var actions: HBoxContainer = HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(actions)
	_cancel_button = Button.new()
	NotLightL10n.bind_text(_cancel_button, "common.cancel")
	_cancel_button.theme_type_variation = "GhostButton"
	_cancel_button.pressed.connect(_on_cancel_pressed)
	actions.add_child(_cancel_button)


func _on_cancel_pressed() -> void:
	if _request_id.is_empty():
		close()
		return
	cancel_requested.emit(_request_id)
