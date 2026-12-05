# SPDX-License-Identifier: GPL-3.0-or-later
class_name PossibleFormulaPasteDialog
extends Control

signal paste_as_text_requested(text: String)
signal paste_as_formula_requested(text: String)
signal edit_formula_requested(text: String)

const MAX_CARD_WIDTH: float = 860.0
const MAX_CARD_HEIGHT: float = 720.0
const MIN_CARD_WIDTH: float = 420.0
const MIN_CARD_HEIGHT: float = 460.0
const VIEWPORT_MARGIN: float = 20.0
const SOURCE_PREVIEW_LIMIT: int = 1600
const RENDER_PREVIEW_EXTENT: float = 560.0

var _source_text: String = ""
var _interpreted_latex: String = ""
var _render_service: FormulaRenderService
var _backdrop: ColorRect
var _center: CenterContainer
var _card: PanelContainer
var _source_preview: RichTextLabel
var _render_preview: TextureRect
var _render_status: Label
var _render_record: Dictionary = {}
var _open_pending: bool = false
var _layout_warmup: ControlLayoutWarmup = ControlLayoutWarmup.new()


func _init() -> void:
	visible = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	z_as_relative = false
	z_index = RenderingServer.CANVAS_ITEM_Z_MAX - 2
	_build_ui()
	_fit_card_to_viewport()
	resized.connect(_on_dialog_resized)


func configure(render_service: FormulaRenderService) -> void:
	if _render_service != null:
		if _render_service.texture_ready.is_connected(_on_texture_ready):
			_render_service.texture_ready.disconnect(_on_texture_ready)
		if _render_service.render_failed.is_connected(_on_render_failed):
			_render_service.render_failed.disconnect(_on_render_failed)
	_render_service = render_service
	if _render_service != null:
		_render_service.texture_ready.connect(_on_texture_ready)
		_render_service.render_failed.connect(_on_render_failed)
	if visible:
		_request_formula_preview()


func open_for_text(text: String) -> void:
	_source_text = text
	var interpretation: FormulaTextInterpretation = FormulaTextInputInterpreter.interpret(text)
	_interpreted_latex = interpretation.latex if interpretation.recognized else ""
	var preview_text: String = text.strip_edges()
	if preview_text.length() > SOURCE_PREVIEW_LIMIT:
		preview_text = preview_text.left(SOURCE_PREVIEW_LIMIT) + "…"
	_source_preview.text = preview_text
	_render_record = {
		"source_latex": _interpreted_latex,
		"display_mode": FormulaStore.DISPLAY_BLOCK,
		"font_scale": FormulaStore.DEFAULT_FONT_SCALE,
		"foreground": FormulaStore.DEFAULT_FOREGROUND,
	}
	_begin_dialog_layout_warmup()
	_request_formula_preview()


func _begin_dialog_layout_warmup() -> void:
	_layout_warmup.cancel()
	_open_pending = true
	visible = true
	move_to_front()
	modulate.a = 0.0
	_stabilize_pending_dialog_layout()
	_layout_warmup.schedule(
		self,
		Callable(self, "_finish_pending_dialog_open"),
		ControlLayoutWarmup.DEFAULT_FRAME_COUNT,
		Callable(self, "_stabilize_pending_dialog_layout")
	)


func _stabilize_pending_dialog_layout() -> void:
	if not _open_pending or not visible or _card == null:
		return
	_fit_card_to_viewport()
	ControlLayoutWarmup.refresh_layout_tree(_card)
	_fit_card_to_viewport()


func _finish_pending_dialog_open() -> void:
	if not _open_pending or not visible:
		return
	_stabilize_pending_dialog_layout()
	_open_pending = false
	modulate.a = 1.0
	# Preserve the established post-layout recheck as a final safety pass. It runs
	# only after the transparent warmup, so it can no longer expose bad geometry.
	call_deferred("_fit_card_to_viewport")
	call_deferred("_request_formula_preview")
	# Rebind cached textures immediately as well; the deferred call covers textures
	# that become available on the same frame the final layout is committed.
	_request_formula_preview()
	# Focus the modal surface itself, never an action button or text field. Plain
	# Space therefore remains the contextual Pie trigger.
	grab_focus()


func close_dialog() -> void:
	if not visible and not _open_pending:
		return
	_layout_warmup.cancel()
	_open_pending = false
	visible = false
	modulate.a = 1.0
	_source_text = ""
	_interpreted_latex = ""
	_render_record = {}
	if _render_preview != null:
		_render_preview.texture = null
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null and focused.is_inside_tree() and is_ancestor_of(focused):
		focused.release_focus()


func has_source() -> bool:
	return visible and not _source_text.is_empty()


func request_paste_as_text() -> bool:
	if not has_source():
		return false
	_paste_as_text()
	return true


func request_paste_as_formula() -> bool:
	if not has_source() or _interpreted_latex.is_empty():
		return false
	_paste_as_formula()
	return true


func request_edit_formula() -> bool:
	if not has_source() or _interpreted_latex.is_empty():
		return false
	_edit_formula()
	return true


func request_cancel() -> bool:
	if not visible:
		return false
	close_dialog()
	return true


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.015, 0.020, 0.018, 0.58)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	_center = CenterContainer.new()
	_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_center)

	_card = PanelContainer.new()
	_card.theme = NotLightTheme.create_theme()
	_card.theme_type_variation = "CardPanel"
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_center.add_child(_card)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_bottom", 18)
	_card.add_child(margin)

	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	root.add_child(header)
	var title_label: Label = Label.new()
	NotLightL10n.bind_text(title_label, "paste.formula_detected.title")
	title_label.theme_type_variation = "TitleLabel"
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_label)
	var close_button: Button = Button.new()
	close_button.text = "×"
	close_button.theme_type_variation = "IconButton"
	close_button.custom_minimum_size = Vector2(38.0, 38.0)
	close_button.focus_mode = Control.FOCUS_NONE
	NotLightL10n.bind_tooltip(close_button, "common.close")
	close_button.pressed.connect(close_dialog)
	header.add_child(close_button)

	var body_label: Label = Label.new()
	NotLightL10n.bind_text(body_label, "paste.formula_detected.body_preview")
	body_label.theme_type_variation = "BodyMutedLabel"
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(body_label)

	var motor_hint: Label = Label.new()
	NotLightL10n.bind_text(motor_hint, "paste.formula_detected.motor_hint")
	motor_hint.theme_type_variation = "CaptionStrongLabel"
	motor_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	motor_hint.add_theme_color_override("font_color", NotLightTheme.semantic_color("accent"))
	root.add_child(motor_hint)

	var source_caption: Label = Label.new()
	NotLightL10n.bind_text(source_caption, "paste.formula_detected.source_caption")
	source_caption.theme_type_variation = "CaptionStrongLabel"
	root.add_child(source_caption)

	var source_panel: PanelContainer = PanelContainer.new()
	source_panel.theme_type_variation = "SettingsInfoPanel"
	source_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	source_panel.custom_minimum_size = Vector2(0.0, 112.0)
	root.add_child(source_panel)
	var source_margin: MarginContainer = MarginContainer.new()
	source_margin.add_theme_constant_override("margin_left", 12)
	source_margin.add_theme_constant_override("margin_top", 8)
	source_margin.add_theme_constant_override("margin_right", 12)
	source_margin.add_theme_constant_override("margin_bottom", 8)
	source_panel.add_child(source_margin)
	_source_preview = RichTextLabel.new()
	_source_preview.theme_type_variation = "BodyLabel"
	_source_preview.bbcode_enabled = false
	_source_preview.fit_content = false
	_source_preview.scroll_active = true
	_source_preview.scroll_following = false
	_source_preview.selection_enabled = true
	_source_preview.context_menu_enabled = true
	_source_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_source_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_source_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_source_preview.custom_minimum_size = Vector2(0.0, 92.0)
	source_margin.add_child(_source_preview)

	var render_caption: Label = Label.new()
	NotLightL10n.bind_text(render_caption, "paste.formula_detected.render_caption")
	render_caption.theme_type_variation = "CaptionStrongLabel"
	root.add_child(render_caption)

	var render_panel: PanelContainer = PanelContainer.new()
	render_panel.theme_type_variation = "SoftPanel"
	render_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	render_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	render_panel.custom_minimum_size = Vector2(0.0, 170.0)
	root.add_child(render_panel)
	var render_stack: VBoxContainer = VBoxContainer.new()
	render_stack.add_theme_constant_override("separation", 4)
	render_panel.add_child(render_stack)
	var render_center: CenterContainer = CenterContainer.new()
	render_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	render_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	render_center.custom_minimum_size = Vector2(0.0, 138.0)
	render_stack.add_child(render_center)
	_render_preview = TextureRect.new()
	_render_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_render_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	# A TextureRect with zero minimum width inside CenterContainer can collapse to
	# 0 px on the first layout pass even when a valid texture is already cached.
	# Give the preview a real expandable surface so the cold-first-open path is as
	# reliable as subsequent opens.
	_render_preview.custom_minimum_size = Vector2(360.0, 132.0)
	_render_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_render_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_render_preview.modulate = FormulaStore.DEFAULT_FOREGROUND
	render_center.add_child(_render_preview)
	_render_status = Label.new()
	_render_status.theme_type_variation = "CaptionLabel"
	_render_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_render_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	render_stack.add_child(_render_status)

	var actions: GridContainer = GridContainer.new()
	actions.columns = 2
	actions.add_theme_constant_override("h_separation", 8)
	actions.add_theme_constant_override("v_separation", 8)
	root.add_child(actions)

	var text_button: Button = Button.new()
	NotLightL10n.bind_text(text_button, "paste.formula_detected.as_text")
	text_button.theme_type_variation = "GhostButton"
	text_button.focus_mode = Control.FOCUS_NONE
	text_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_button.custom_minimum_size = Vector2(170.0, 42.0)
	text_button.pressed.connect(_paste_as_text)
	actions.add_child(text_button)

	var edit_button: Button = Button.new()
	NotLightL10n.bind_text(edit_button, "paste.formula_detected.edit_formula")
	edit_button.theme_type_variation = "GhostButton"
	edit_button.focus_mode = Control.FOCUS_NONE
	edit_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit_button.custom_minimum_size = Vector2(170.0, 42.0)
	edit_button.pressed.connect(_edit_formula)
	actions.add_child(edit_button)

	var cancel_button: Button = Button.new()
	NotLightL10n.bind_text(cancel_button, "common.cancel")
	cancel_button.theme_type_variation = "GhostButton"
	cancel_button.focus_mode = Control.FOCUS_NONE
	cancel_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_button.custom_minimum_size = Vector2(170.0, 42.0)
	cancel_button.pressed.connect(close_dialog)
	actions.add_child(cancel_button)

	var formula_button: Button = Button.new()
	NotLightL10n.bind_text(formula_button, "paste.formula_detected.as_formula_direct")
	formula_button.theme_type_variation = "PrimaryButton"
	formula_button.focus_mode = Control.FOCUS_NONE
	formula_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	formula_button.custom_minimum_size = Vector2(190.0, 42.0)
	formula_button.pressed.connect(_paste_as_formula)
	actions.add_child(formula_button)


func _on_dialog_resized() -> void:
	_fit_card_to_viewport()
	if _open_pending and _card != null:
		ControlLayoutWarmup.refresh_layout_tree(_card)


func _fit_card_to_viewport() -> void:
	if _card == null or get_viewport() == null:
		return
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var available_width: float = maxf(1.0, viewport_size.x - VIEWPORT_MARGIN * 2.0)
	var available_height: float = maxf(1.0, viewport_size.y - VIEWPORT_MARGIN * 2.0)
	var card_width: float = minf(MAX_CARD_WIDTH, available_width)
	var card_height: float = minf(MAX_CARD_HEIGHT, available_height)
	if available_width >= MIN_CARD_WIDTH:
		card_width = maxf(MIN_CARD_WIDTH, card_width)
	if available_height >= MIN_CARD_HEIGHT:
		card_height = maxf(MIN_CARD_HEIGHT, card_height)
	var target: Vector2 = Vector2(floorf(card_width), floorf(card_height))
	_card.custom_minimum_size = target
	_card.size = target


func _gui_input(event: InputEvent) -> void:
	if not visible or event is not InputEventKey:
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	if key_event.keycode == KEY_ESCAPE:
		close_dialog()
		accept_event()


func _request_formula_preview() -> void:
	if _render_preview == null or _render_status == null:
		return
	_render_preview.texture = null
	if _interpreted_latex.is_empty():
		_render_status.text = NotLightL10n.text("paste.formula_detected.render_unavailable")
		return
	if _render_service == null:
		_render_status.text = NotLightL10n.text("paste.formula_detected.render_unavailable")
		return
	var texture: Texture2D = _render_service.request_texture(_render_record, RENDER_PREVIEW_EXTENT)
	if texture != null:
		_render_preview.texture = texture
		_render_status.text = NotLightL10n.text("paste.formula_detected.render_ready")
	else:
		_render_status.text = NotLightL10n.text("paste.formula_detected.render_loading")


func _on_texture_ready(_cache_key: String) -> void:
	if visible and not _render_record.is_empty():
		_request_formula_preview()


func _on_render_failed(_cache_key: String, _message: String, _detail: String) -> void:
	if visible and _render_status != null:
		_render_status.text = NotLightL10n.text("paste.formula_detected.render_failed")


func _paste_as_text() -> void:
	var text: String = _source_text
	close_dialog()
	paste_as_text_requested.emit(text)


func _paste_as_formula() -> void:
	var text: String = _source_text
	close_dialog()
	paste_as_formula_requested.emit(text)


func _edit_formula() -> void:
	var text: String = _source_text
	close_dialog()
	edit_formula_requested.emit(text)
