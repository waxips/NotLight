# SPDX-License-Identifier: GPL-3.0-or-later
class_name FormulaEditorPanel
extends PanelContainer

signal apply_requested(record: Dictionary)
signal canceled
signal color_picker_requested(anchor_rect: Rect2, current_color: Color)
signal editor_visibility_changed(active: bool)
signal recognize_clipboard_requested
signal handwriting_requested
signal latex_reference_requested(spatial_mode: bool)
signal compute_requested(operation: StringName, record: Dictionary)
signal compute_cancel_requested

const PREVIEW_EXTENT: float = 512.0
const DEBOUNCE_SECONDS: float = 0.42
const VIEWPORT_MARGIN: float = 18.0
const PREFERRED_WIDTH: float = 452.0
const MINIMUM_WIDTH: float = 400.0
const PREFERRED_HEIGHT_RATIO: float = 0.86
const MINIMUM_HEIGHT: float = 560.0

var _service: FormulaRenderService
var _source_edit: TextEdit
var _mode_option: OptionButton
var _scale_slider: HSlider
var _scale_label: Label
var _color_button: Button
var _current_color: Color = FormulaStore.DEFAULT_FOREGROUND
var _preview: TextureRect
var _reference_panel: PanelContainer
var _reference_preview: TextureRect
var _motor_hint: Label
var _status: Label
var _details_button: Button
var _details: Label
var _apply_button: Button
var _title: Label
var _debounce_timer: Timer
var _syncing: bool = false
var _is_new: bool = false
var _current_cache_key: String = ""
var _last_error_detail: String = ""
var _preview_token: int = 0
var _recognized_draft: bool = false
var _opened_source_latex: String = ""
var _opened_math: Dictionary = {}
var _open_pending: bool = false
var _layout_warmup: ControlLayoutWarmup = ControlLayoutWarmup.new()

var _compute_primary_button: Button
var _compute_menu: MenuButton
var _compute_menu_operations: Dictionary = {}
var _compute_preferred_operation: StringName = &""
var _compute_status: Label
var _compute_result_shell: PanelContainer
var _compute_result_preview: TextureRect
var _compute_result_fallback: Label
var _compute_use_button: Button
var _compute_copy_button: Button
var _compute_cancel_button: Button
var _compute_result: MathComputationResult
var _compute_busy: bool = false
var _compute_cache_key: String = ""


func _ready() -> void:
	theme_type_variation = "FloatingPanel"
	z_index = 430
	visible = false
	custom_minimum_size = Vector2(MINIMUM_WIDTH, 0.0)
	set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_build_ui()
	_debounce_timer = Timer.new()
	_debounce_timer.one_shot = true
	_debounce_timer.wait_time = DEBOUNCE_SECONDS
	_debounce_timer.timeout.connect(_request_preview)
	add_child(_debounce_timer)
	get_viewport().size_changed.connect(_on_viewport_size_changed)
	# Establish the intended width/height before the first visible layout pass.
	_update_adaptive_geometry()


func _on_viewport_size_changed() -> void:
	_update_adaptive_geometry()
	if _open_pending:
		ControlLayoutWarmup.refresh_layout_tree(self)


func _update_adaptive_geometry() -> void:
	var viewport_size: Vector2 = get_viewport_rect().size
	var width: float = clampf(viewport_size.x * 0.34, MINIMUM_WIDTH, PREFERRED_WIDTH)
	var available_height: float = maxf(360.0, viewport_size.y - VIEWPORT_MARGIN * 2.0)
	var height: float = minf(available_height, maxf(minf(MINIMUM_HEIGHT, available_height), viewport_size.y * PREFERRED_HEIGHT_RATIO))
	offset_left = -width - VIEWPORT_MARGIN
	offset_right = -VIEWPORT_MARGIN
	offset_top = -height * 0.5
	offset_bottom = height * 0.5


func configure(service: FormulaRenderService) -> void:
	if _service != null:
		if _service.texture_ready.is_connected(_on_texture_ready):
			_service.texture_ready.disconnect(_on_texture_ready)
		if _service.render_failed.is_connected(_on_render_failed):
			_service.render_failed.disconnect(_on_render_failed)
		if _service.backend_status_changed.is_connected(_on_backend_status_changed):
			_service.backend_status_changed.disconnect(_on_backend_status_changed)
	_service = service
	if _service != null:
		_service.texture_ready.connect(_on_texture_ready)
		_service.render_failed.connect(_on_render_failed)
		_service.backend_status_changed.connect(_on_backend_status_changed)
	_refresh_backend_status()


func open_editor(record: Dictionary, is_new: bool) -> void:
	_is_new = is_new
	_recognized_draft = false
	_clear_reference_preview()
	_syncing = true
	var normalized: Dictionary = FormulaRenderService.normalize_record(record)
	_source_edit.text = str(normalized.get("source_latex", ""))
	_opened_source_latex = _source_edit.text
	_opened_math = MathContractV1.normalize_document(normalized.get("math", {}))
	_select_mode(int(normalized.get("display_mode", FormulaStore.DEFAULT_DISPLAY_MODE)))
	_scale_slider.value = float(normalized.get("font_scale", FormulaStore.DEFAULT_FONT_SCALE))
	_scale_label.text = NotLightL10n.text("ui.format.scale_two_decimals") % _scale_slider.value
	var color_value: Variant = normalized.get("foreground", FormulaStore.DEFAULT_FOREGROUND)
	_current_color = color_value if color_value is Color else FormulaStore.DEFAULT_FOREGROUND
	_update_color_button()
	_update_preview_tint()
	_title.text = NotLightL10n.text("formula.editor.new_title") if is_new else NotLightL10n.text("formula.editor.edit_title")
	_apply_button.text = NotLightL10n.text("formula.editor.insert") if is_new else NotLightL10n.text("common.save")
	_details.visible = false
	_details_button.visible = false
	_last_error_detail = ""
	_current_cache_key = ""
	_preview_token += 1
	_preview.texture = null
	_syncing = false
	_reset_compute_feedback()
	_refresh_compute_controls()
	_begin_editor_layout_warmup()


func _begin_editor_layout_warmup() -> void:
	_layout_warmup.cancel()
	_open_pending = true
	# Keep the editor visible to Godot's layout engine but transparent to the user.
	# A hidden Control is excluded from the container passes we need to settle.
	visible = true
	modulate.a = 0.0
	_stabilize_pending_editor_layout()
	_layout_warmup.schedule(
		self,
		Callable(self, "_finish_pending_editor_open"),
		ControlLayoutWarmup.DEFAULT_FRAME_COUNT,
		Callable(self, "_stabilize_pending_editor_layout")
	)


func _stabilize_pending_editor_layout() -> void:
	if not _open_pending or not visible:
		return
	_update_adaptive_geometry()
	ControlLayoutWarmup.refresh_layout_tree(self)
	_update_adaptive_geometry()


func _finish_pending_editor_open() -> void:
	if not _open_pending or not visible:
		return
	_stabilize_pending_editor_layout()
	_open_pending = false
	modulate.a = 1.0
	editor_visibility_changed.emit(true)
	_refresh_motor_hint()
	_motor_hint.visible = true
	_source_edit.grab_focus()
	_source_edit.set_caret_line(_source_edit.get_line_count() - 1)
	_source_edit.set_caret_column(_source_edit.get_line(_source_edit.get_caret_line()).length())
	_schedule_preview(true)


func open_recognized_draft(record: Dictionary, source_image: Image) -> void:
	open_editor(record, true)
	_recognized_draft = true
	_title.text = NotLightL10n.text("formula.ocr.review_title")
	if _reference_panel != null:
		_reference_panel.visible = source_image != null and not source_image.is_empty()
	if _reference_preview != null:
		_reference_preview.texture = ImageTexture.create_from_image(source_image) if source_image != null and not source_image.is_empty() else null
	if _motor_hint != null:
		_refresh_motor_hint()
		_motor_hint.visible = true


func apply_recognized_source(latex: String, source_image: Image) -> void:
	if not visible:
		return
	var normalized_source: String = FormulaStore.normalize_source(latex)
	if normalized_source.is_empty():
		return
	_syncing = true
	_source_edit.text = normalized_source
	_source_edit.set_caret_line(_source_edit.get_line_count() - 1)
	_source_edit.set_caret_column(_source_edit.get_line(_source_edit.get_caret_line()).length())
	_syncing = false
	_recognized_draft = true
	_title.text = NotLightL10n.text("formula.ocr.review_title")
	if _reference_panel != null:
		_reference_panel.visible = source_image != null and not source_image.is_empty()
	if _reference_preview != null:
		_reference_preview.texture = ImageTexture.create_from_image(source_image) if source_image != null and not source_image.is_empty() else null
	if _motor_hint != null:
		_refresh_motor_hint()
		_motor_hint.visible = true
	_invalidate_compute_for_source_change()
	_refresh_compute_controls()
	_schedule_preview(true)


func apply_handwritten_source(latex: String) -> void:
	if not visible:
		return
	var normalized_source: String = FormulaStore.normalize_source(latex)
	if normalized_source.is_empty():
		return
	_syncing = true
	_source_edit.text = normalized_source
	_source_edit.set_caret_line(_source_edit.get_line_count() - 1)
	_source_edit.set_caret_column(_source_edit.get_line(_source_edit.get_caret_line()).length())
	_syncing = false
	_recognized_draft = true
	_title.text = NotLightL10n.text("handwriting.review_title")
	_clear_reference_preview()
	_refresh_motor_hint()
	_motor_hint.visible = true
	_invalidate_compute_for_source_change()
	_refresh_compute_controls()
	_schedule_preview(true)


func open_handwritten_draft(record: Dictionary) -> void:
	open_editor(record, true)
	_recognized_draft = true
	_title.text = NotLightL10n.text("handwriting.review_title")
	_clear_reference_preview()
	_refresh_motor_hint()
	_motor_hint.visible = true


func is_recognized_draft() -> bool:
	return visible and _recognized_draft


func source_editor_has_focus() -> bool:
	return _source_edit != null and _source_edit.has_focus()


func apply_from_motor() -> void:
	if visible:
		_apply()


func cancel_from_motor() -> void:
	if visible:
		_cancel()



func action_apply() -> bool:
	if not visible:
		return false
	_apply()
	return true


func action_cancel() -> bool:
	if not visible:
		return false
	_cancel()
	return true


func action_recognize_clipboard() -> bool:
	if not visible:
		return false
	recognize_clipboard_requested.emit()
	return true


func action_copy_latex() -> bool:
	if not visible:
		return false
	_copy_latex()
	return true


func action_focus_source() -> bool:
	if not visible or _source_edit == null:
		return false
	_source_edit.grab_focus()
	return true


func action_set_display_mode(mode: int) -> bool:
	if not visible or mode not in [FormulaStore.DISPLAY_INLINE, FormulaStore.DISPLAY_BLOCK]:
		return false
	_syncing = true
	_select_mode(mode)
	_syncing = false
	_schedule_preview(true)
	return true


func action_set_scale(value: float) -> bool:
	if not visible or _scale_slider == null:
		return false
	_scale_slider.value = clampf(value, _scale_slider.min_value, _scale_slider.max_value)
	return true


func get_scale_value() -> float:
	return float(_scale_slider.value) if _scale_slider != null else FormulaStore.DEFAULT_FONT_SCALE


func get_scale_minimum() -> float:
	return float(_scale_slider.min_value) if _scale_slider != null else 0.5


func get_scale_maximum() -> float:
	return float(_scale_slider.max_value) if _scale_slider != null else 2.0


func action_open_color_picker() -> bool:
	if not visible or _color_button == null:
		return false
	color_picker_requested.emit(_color_button.get_global_rect(), _current_color)
	return true


func action_open_latex_reference(spatial_mode: bool = true) -> bool:
	if not visible:
		return false
	latex_reference_requested.emit(spatial_mode)
	return true


func close_editor() -> void:
	_layout_warmup.cancel()
	_open_pending = false
	var was_visible: bool = visible
	visible = false
	modulate.a = 1.0
	if was_visible:
		editor_visibility_changed.emit(false)
	_current_cache_key = ""
	_last_error_detail = ""
	_recognized_draft = false
	_opened_source_latex = ""
	_opened_math = {}
	_reset_compute_feedback()
	_clear_reference_preview()
	if _debounce_timer != null:
		_debounce_timer.stop()


func current_record() -> Dictionary:
	var editor_source: String = FormulaStore.normalize_source(_source_edit.text)
	var source_latex: String = editor_source
	var semantic_math: Dictionary = {}
	# Both compact school notation and the bounded school-LaTeX adapter can produce
	# Math Contract semantics. Arbitrary TeX remains presentation-only. Existing
	# semantics survive an unchanged presentation-only editor round-trip.
	var interpretation: FormulaTextInterpretation = FormulaTextInputInterpreter.interpret(editor_source)
	if interpretation.recognized and interpretation.has_semantic_math():
		source_latex = interpretation.latex
		semantic_math = interpretation.math
	elif editor_source == _opened_source_latex and MathContractV1.is_valid_document(_opened_math):
		semantic_math = _opened_math.duplicate(true)
	var record: Dictionary = {
		"source_latex": source_latex,
		"display_mode": _mode_option.get_selected_id(),
		"font_scale": float(_scale_slider.value),
		"foreground": _current_color,
	}
	if not semantic_math.is_empty():
		record["math"] = semantic_math
	return FormulaStore.normalize_record(record)


func _build_ui() -> void:
	# Keep the compact editor usable at the 960×640 minimum window and with long
	# compiler diagnostics. The panel itself stays fixed while its content scrolls;
	# this avoids the same minimum-size overflow class that previously affected the
	# Resource Library inspector.
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	scroll.follow_focus = true
	add_child(scroll)

	var root: VBoxContainer = VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 9)
	scroll.add_child(root)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	root.add_child(header)
	_title = Label.new()
	NotLightL10n.bind_text(_title, "formula.editor.new_title")
	_title.theme_type_variation = "SectionTitleLabel"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	var close_button: Button = Button.new()
	close_button.text = "×"
	NotLightL10n.bind_tooltip(close_button, "common.close")
	close_button.theme_type_variation = "IconButton"
	close_button.custom_minimum_size = Vector2(34.0, 34.0)
	close_button.pressed.connect(_cancel)
	header.add_child(close_button)

	var hint: Label = Label.new()
	NotLightL10n.bind_text(hint, "formula.editor.hint")
	hint.theme_type_variation = "CaptionLabel"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(hint)

	_reference_panel = PanelContainer.new()
	_reference_panel.theme_type_variation = "SoftPanel"
	_reference_panel.custom_minimum_size = Vector2(0.0, 128.0)
	_reference_panel.clip_contents = true
	_reference_panel.visible = false
	root.add_child(_reference_panel)
	var reference_root: VBoxContainer = VBoxContainer.new()
	reference_root.add_theme_constant_override("separation", 6)
	_reference_panel.add_child(reference_root)
	var reference_label: Label = Label.new()
	NotLightL10n.bind_text(reference_label, "formula.ocr.source_reference")
	reference_label.theme_type_variation = "CaptionStrongLabel"
	reference_root.add_child(reference_label)
	var reference_center: CenterContainer = CenterContainer.new()
	reference_center.custom_minimum_size = Vector2(0.0, 92.0)
	reference_root.add_child(reference_center)
	_reference_preview = TextureRect.new()
	_reference_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_reference_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_reference_preview.custom_minimum_size = Vector2(340.0, 88.0)
	reference_center.add_child(_reference_preview)

	_motor_hint = Label.new()
	NotLightL10n.bind_text(_motor_hint, "formula.ocr.motor_hint")
	_motor_hint.theme_type_variation = "CaptionLabel"
	_motor_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_motor_hint.visible = false
	root.add_child(_motor_hint)

	_source_edit = TextEdit.new()
	_source_edit.theme_type_variation = "FormulaSourceEdit"
	_source_edit.custom_minimum_size = Vector2(0.0, 124.0)
	NotLightL10n.bind_placeholder_text(_source_edit, "formula.editor.placeholder")
	_source_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	# The external LaTeX reference intentionally releases text focus so plain Space
	# can remain the motor trigger. Preserve the user's selection across that focus
	# hand-off so a reference entry can still wrap the selected source.
	_source_edit.deselect_on_focus_loss_enabled = false
	_source_edit.text_changed.connect(_on_source_changed)
	root.add_child(_source_edit)

	# Computation is a primary Formula capability, not a footer utility. Keep it
	# directly under the editable source so a recognized draft immediately exposes
	# its preferred action (Solve/Evaluate/Simplify) without scrolling past preview.
	_build_compute_section(root)

	var reference_actions: HFlowContainer = HFlowContainer.new()
	reference_actions.add_theme_constant_override("h_separation", 6)
	reference_actions.add_theme_constant_override("v_separation", 6)
	root.add_child(reference_actions)
	var reference_button: Button = Button.new()
	NotLightL10n.bind_text(reference_button, "formula.reference.open")
	NotLightL10n.bind_tooltip(reference_button, "formula.reference.open_tooltip")
	reference_button.icon = load("res://assets/icons/formula.svg") as Texture2D
	reference_button.theme_type_variation = "GhostButton"
	reference_button.pressed.connect(func() -> void: action_open_latex_reference(false))
	reference_actions.add_child(reference_button)
	var handwriting_button: Button = Button.new()
	NotLightL10n.bind_text(handwriting_button, "handwriting.editor_action")
	handwriting_button.icon = load("res://assets/icons/edit.svg") as Texture2D
	handwriting_button.theme_type_variation = "GhostButton"
	handwriting_button.pressed.connect(func() -> void: handwriting_requested.emit())
	reference_actions.add_child(handwriting_button)
	var reference_spatial_hint: Label = Label.new()
	NotLightL10n.bind_text(reference_spatial_hint, "formula.reference.spatial_hint")
	reference_spatial_hint.theme_type_variation = "CaptionLabel"
	reference_spatial_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reference_spatial_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(reference_spatial_hint)

	var options: HFlowContainer = HFlowContainer.new()
	options.add_theme_constant_override("h_separation", 8)
	options.add_theme_constant_override("v_separation", 6)
	root.add_child(options)
	_mode_option = OptionButton.new()
	_mode_option.custom_minimum_size = Vector2(136.0, 38.0)
	_mode_option.add_item(NotLightL10n.text("formula.mode.inline"), FormulaStore.DISPLAY_INLINE)
	_mode_option.add_item(NotLightL10n.text("formula.mode.block"), FormulaStore.DISPLAY_BLOCK)
	NotLightL10n.bind_tooltip(_mode_option, "formula.mode.help")
	_mode_option.item_selected.connect(_on_option_changed)
	options.add_child(_mode_option)
	_color_button = Button.new()
	_color_button.custom_minimum_size = Vector2(64.0, 38.0)
	NotLightL10n.bind_tooltip(_color_button, "formula.editor.color")
	_color_button.focus_mode = Control.FOCUS_NONE
	_color_button.pressed.connect(func() -> void:
		color_picker_requested.emit(_color_button.get_global_rect(), _current_color)
	)
	options.add_child(_color_button)
	_update_color_button()

	var scale_row: HBoxContainer = HBoxContainer.new()
	scale_row.add_theme_constant_override("separation", 8)
	root.add_child(scale_row)
	var scale_title: Label = Label.new()
	NotLightL10n.bind_text(scale_title, "formula.editor.scale")
	scale_title.theme_type_variation = "CaptionStrongLabel"
	scale_row.add_child(scale_title)
	_scale_slider = HSlider.new()
	_scale_slider.scrollable = false
	_scale_slider.min_value = FormulaStore.MIN_FONT_SCALE
	_scale_slider.max_value = FormulaStore.MAX_FONT_SCALE
	_scale_slider.step = 0.05
	_scale_slider.value = FormulaStore.DEFAULT_FONT_SCALE
	_scale_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scale_slider.value_changed.connect(_on_scale_changed)
	scale_row.add_child(_scale_slider)
	_scale_label = Label.new()
	_scale_label.text = NotLightL10n.text("ui.format.scale_two_decimals") % 1.0
	_scale_label.custom_minimum_size = Vector2(52.0, 0.0)
	_scale_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	scale_row.add_child(_scale_label)

	var preview_panel: PanelContainer = PanelContainer.new()
	preview_panel.theme_type_variation = "SoftPanel"
	preview_panel.custom_minimum_size = Vector2(0.0, 132.0)
	preview_panel.clip_contents = true
	root.add_child(preview_panel)
	var preview_center: CenterContainer = CenterContainer.new()
	preview_panel.add_child(preview_center)
	_preview = TextureRect.new()
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.custom_minimum_size = Vector2(340.0, 112.0)
	preview_center.add_child(_preview)

	_status = Label.new()
	_status.theme_type_variation = "CaptionLabel"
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

	var actions: HFlowContainer = HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 8)
	actions.add_theme_constant_override("v_separation", 6)
	root.add_child(actions)
	var recognize_button: Button = Button.new()
	NotLightL10n.bind_text(recognize_button, "formula.ocr.recognize_clipboard")
	recognize_button.theme_type_variation = "GhostButton"
	NotLightL10n.bind_tooltip(recognize_button, "formula.ocr.recognize_clipboard_tooltip")
	recognize_button.pressed.connect(func() -> void: recognize_clipboard_requested.emit())
	actions.add_child(recognize_button)
	var copy_button: Button = Button.new()
	NotLightL10n.bind_text(copy_button, "formula.editor.copy_latex")
	copy_button.theme_type_variation = "GhostButton"
	copy_button.pressed.connect(_copy_latex)
	actions.add_child(copy_button)
	var cancel_button: Button = Button.new()
	NotLightL10n.bind_text(cancel_button, "common.cancel")
	cancel_button.theme_type_variation = "GhostButton"
	cancel_button.pressed.connect(_cancel)
	actions.add_child(cancel_button)
	_apply_button = Button.new()
	NotLightL10n.bind_text(_apply_button, "formula.editor.insert")
	_apply_button.theme_type_variation = "PrimaryButton"
	_apply_button.pressed.connect(_apply)
	actions.add_child(_apply_button)


func _build_compute_section(root: VBoxContainer) -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = "SoftPanel"
	panel.custom_minimum_size = Vector2(0.0, 0.0)
	root.add_child(panel)

	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	box.add_child(header)

	var badge: Label = Label.new()
	badge.text = "ƒx"
	badge.theme_type_variation = "CaptionStrongLabel"
	badge.add_theme_color_override("font_color", NotLightTheme.semantic_color("accent"))
	badge.custom_minimum_size = Vector2(30.0, 30.0)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(badge)

	var title_box: VBoxContainer = VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 0)
	header.add_child(title_box)

	var title: Label = Label.new()
	NotLightL10n.bind_text(title, "formula.compute.editor_title")
	title.theme_type_variation = "CaptionStrongLabel"
	title_box.add_child(title)

	var backend: Label = Label.new()
	NotLightL10n.bind_text(backend, "formula.compute.local_backend")
	backend.theme_type_variation = "CaptionLabel"
	backend.add_theme_color_override("font_color", NotLightTheme.semantic_color("text_muted"))
	title_box.add_child(backend)

	var hint: Label = Label.new()
	NotLightL10n.bind_text(hint, "formula.compute.editor_hint")
	hint.theme_type_variation = "CaptionLabel"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(hint)

	var controls: HFlowContainer = HFlowContainer.new()
	controls.add_theme_constant_override("h_separation", 6)
	controls.add_theme_constant_override("v_separation", 6)
	box.add_child(controls)

	_compute_primary_button = Button.new()
	_compute_primary_button.theme_type_variation = "PrimaryButton"
	_compute_primary_button.custom_minimum_size = Vector2(128.0, 36.0)
	NotLightL10n.bind_tooltip(_compute_primary_button, "formula.compute.help")
	_compute_primary_button.pressed.connect(_on_editor_primary_compute_pressed)
	controls.add_child(_compute_primary_button)

	_compute_menu = MenuButton.new()
	NotLightL10n.bind_text(_compute_menu, "formula.compute.more")
	_compute_menu.theme_type_variation = "GhostButton"
	_compute_menu.custom_minimum_size = Vector2(142.0, 36.0)
	_compute_menu.get_popup().id_pressed.connect(_on_editor_compute_menu_id_pressed)
	controls.add_child(_compute_menu)

	_compute_status = Label.new()
	_compute_status.theme_type_variation = "CaptionLabel"
	_compute_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_compute_status)

	_compute_result_shell = PanelContainer.new()
	_compute_result_shell.theme_type_variation = "SoftPanel"
	_compute_result_shell.custom_minimum_size = Vector2(0.0, 92.0)
	_compute_result_shell.visible = false
	box.add_child(_compute_result_shell)

	var result_center: CenterContainer = CenterContainer.new()
	result_center.custom_minimum_size = Vector2(0.0, 92.0)
	_compute_result_shell.add_child(result_center)

	_compute_result_preview = TextureRect.new()
	_compute_result_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_compute_result_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_compute_result_preview.custom_minimum_size = Vector2(330.0, 82.0)
	result_center.add_child(_compute_result_preview)

	_compute_result_fallback = Label.new()
	_compute_result_fallback.theme_type_variation = "SectionTitleLabel"
	_compute_result_fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_compute_result_fallback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_compute_result_fallback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_compute_result_fallback.custom_minimum_size = Vector2(330.0, 82.0)
	result_center.add_child(_compute_result_fallback)

	var result_actions: HFlowContainer = HFlowContainer.new()
	result_actions.add_theme_constant_override("h_separation", 6)
	result_actions.add_theme_constant_override("v_separation", 6)
	box.add_child(result_actions)

	_compute_use_button = Button.new()
	NotLightL10n.bind_text(_compute_use_button, "formula.compute.use_result")
	_compute_use_button.theme_type_variation = "SecondaryButton"
	_compute_use_button.visible = false
	_compute_use_button.pressed.connect(_on_editor_compute_use_pressed)
	result_actions.add_child(_compute_use_button)

	_compute_copy_button = Button.new()
	NotLightL10n.bind_text(_compute_copy_button, "formula.compute.copy")
	_compute_copy_button.theme_type_variation = "GhostButton"
	_compute_copy_button.visible = false
	_compute_copy_button.pressed.connect(_on_editor_compute_copy_pressed)
	result_actions.add_child(_compute_copy_button)

	_compute_cancel_button = Button.new()
	NotLightL10n.bind_text(_compute_cancel_button, "formula.compute.cancel")
	_compute_cancel_button.theme_type_variation = "GhostButton"
	_compute_cancel_button.visible = false
	_compute_cancel_button.pressed.connect(_on_editor_compute_cancel_pressed)
	result_actions.add_child(_compute_cancel_button)


func current_math_document() -> Dictionary:
	return FormulaMathSemantics.document_for_record(current_record())


func action_compute(operation: StringName) -> bool:
	if not visible:
		return false
	var record: Dictionary = current_record()
	var math_document: Dictionary = FormulaMathSemantics.document_for_record(record)
	if not MathComputationOperation.available(operation, math_document):
		return false
	if not MathContractV1.is_valid_document(record.get("math", {})):
		record["math"] = math_document
	compute_requested.emit(operation, record)
	return true


func show_compute_pending(operation: StringName) -> void:
	if not visible:
		return
	_compute_busy = true
	_compute_result = null
	_compute_cache_key = ""
	_compute_result_preview.texture = null
	_compute_result_fallback.text = "ƒx"
	_compute_result_fallback.visible = true
	_compute_result_shell.visible = true
	_compute_use_button.visible = false
	_compute_copy_button.visible = false
	_compute_cancel_button.visible = true
	_compute_status.text = NotLightL10n.text("formula.compute.editor_pending", {
		"operation": NotLightL10n.text(MathComputationOperation.label_key(operation)),
	})
	_refresh_compute_controls()


func show_compute_result(result: MathComputationResult) -> void:
	if not visible or result == null or not result.ok:
		return
	_compute_busy = false
	_compute_result = result
	_compute_cache_key = ""
	NotLightL10n.bind_text(_compute_status, "formula.compute.editor_done")
	_compute_result_shell.visible = true
	_compute_use_button.visible = true
	_compute_copy_button.visible = true
	_compute_cancel_button.visible = false
	_request_compute_preview()
	_refresh_compute_controls()


func show_compute_error_key(message_key: String) -> void:
	if not visible:
		return
	_compute_busy = false
	_compute_result = null
	_compute_cache_key = ""
	_compute_result_preview.texture = null
	_compute_result_shell.visible = false
	_compute_use_button.visible = false
	_compute_copy_button.visible = false
	_compute_cancel_button.visible = false
	NotLightL10n.bind_text(_compute_status, message_key)
	_refresh_compute_controls(false)


func clear_compute_feedback() -> void:
	_reset_compute_feedback()
	_refresh_compute_controls()


func _refresh_compute_controls(update_status: bool = true) -> void:
	if _compute_primary_button == null or _compute_menu == null:
		return
	_compute_menu_operations.clear()
	_compute_preferred_operation = &""
	var popup: PopupMenu = _compute_menu.get_popup()
	popup.clear()
	var math_document: Dictionary = current_math_document() if _source_edit != null else {}
	var valid: bool = MathContractV1.is_valid_document(math_document)
	_compute_primary_button.disabled = not valid or _compute_busy
	_compute_menu.disabled = not valid or _compute_busy
	_compute_primary_button.text = NotLightL10n.text("formula.compute.group")
	if not valid:
		NotLightL10n.bind_tooltip(_compute_primary_button, "formula.compute.no_semantics_help")
		if update_status and not _compute_busy and _compute_result == null:
			NotLightL10n.bind_text(_compute_status, "formula.compute.editor_no_semantics")
		return
	NotLightL10n.bind_tooltip(_compute_primary_button, "formula.compute.help")
	_compute_preferred_operation = MathComputationOperation.preferred(math_document)
	_compute_primary_button.text = NotLightL10n.text(MathComputationOperation.label_key(_compute_preferred_operation))
	var operations: Array[StringName] = [
		MathComputationOperation.SOLVE,
		MathComputationOperation.SIMPLIFY,
		MathComputationOperation.FACTOR,
		MathComputationOperation.EXPAND,
		MathComputationOperation.EVALUATE,
	]
	var menu_id: int = 0
	for operation: StringName in operations:
		if not MathComputationOperation.available(operation, math_document):
			continue
		popup.add_item(NotLightL10n.text(MathComputationOperation.label_key(operation)), menu_id)
		_compute_menu_operations[menu_id] = operation
		menu_id += 1
	if update_status and not _compute_busy and _compute_result == null:
		NotLightL10n.bind_text(_compute_status, "formula.compute.editor_ready")


func _on_editor_primary_compute_pressed() -> void:
	if not _compute_preferred_operation.is_empty():
		action_compute(_compute_preferred_operation)


func _on_editor_compute_menu_id_pressed(id: int) -> void:
	if not _compute_menu_operations.has(id):
		return
	var operation: StringName = _compute_menu_operations[id]
	action_compute(operation)


func _on_editor_compute_cancel_pressed() -> void:
	if _compute_busy:
		compute_cancel_requested.emit()
	_reset_compute_feedback()
	_refresh_compute_controls()


func _on_editor_compute_use_pressed() -> void:
	if _compute_result == null or not _compute_result.ok:
		return
	var result_record: Dictionary = _compute_result.formula_record(current_record())
	if result_record.is_empty():
		return
	var result_source: String = str(result_record.get("source_latex", ""))
	if result_source.is_empty():
		return
	_syncing = true
	_source_edit.text = result_source
	_source_edit.set_caret_line(_source_edit.get_line_count() - 1)
	_source_edit.set_caret_column(_source_edit.get_line(_source_edit.get_caret_line()).length())
	_opened_source_latex = result_source
	_opened_math = MathContractV1.normalize_document(result_record.get("math", {}))
	_syncing = false
	_reset_compute_feedback()
	_refresh_compute_controls()
	_schedule_preview(true)
	_source_edit.grab_focus()


func _on_editor_compute_copy_pressed() -> void:
	if _compute_result == null:
		return
	var text: String = _compute_result.latex if not _compute_result.latex.is_empty() else _compute_result.plain
	if text.is_empty():
		return
	ClipboardService.copy_text(text)
	NotLightL10n.bind_text(_compute_status, "formula.compute.copied_result")


func _invalidate_compute_for_source_change() -> void:
	if _compute_busy:
		compute_cancel_requested.emit()
	if _compute_busy or _compute_result != null:
		_reset_compute_feedback()


func _reset_compute_feedback() -> void:
	_compute_busy = false
	_compute_result = null
	_compute_cache_key = ""
	if _compute_result_preview != null:
		_compute_result_preview.texture = null
	if _compute_result_fallback != null:
		_compute_result_fallback.text = ""
		_compute_result_fallback.visible = true
	if _compute_result_shell != null:
		_compute_result_shell.visible = false
	if _compute_use_button != null:
		_compute_use_button.visible = false
	if _compute_copy_button != null:
		_compute_copy_button.visible = false
	if _compute_cancel_button != null:
		_compute_cancel_button.visible = false


func _request_compute_preview() -> void:
	if _service == null or _compute_result == null:
		return
	var record: Dictionary = _compute_result.formula_record(current_record())
	if record.is_empty():
		return
	_compute_result_preview.texture = null
	_compute_result_fallback.text = _compute_result.plain if not _compute_result.plain.strip_edges().is_empty() else _compute_result.latex
	_compute_result_fallback.visible = true
	var texture: Texture2D = _service.request_texture(record, PREVIEW_EXTENT)
	_compute_cache_key = _service.cache_key_for_record(record, PREVIEW_EXTENT)
	if texture != null:
		_apply_compute_preview_texture(texture, record)


func _apply_compute_preview_texture(texture: Texture2D, record: Dictionary) -> void:
	if _compute_result_preview == null:
		return
	_compute_result_preview.texture = texture
	_compute_result_fallback.visible = false
	var raw_color: Variant = record.get("foreground", FormulaStore.DEFAULT_FOREGROUND)
	_compute_result_preview.modulate = raw_color if raw_color is Color else FormulaStore.DEFAULT_FOREGROUND


func _refresh_motor_hint() -> void:
	if _motor_hint == null:
		return
	var bindings: InteractionGestureBindings = InteractionConfigCatalog.gesture_bindings()
	var trigger: String = bindings.decision_trigger_display_name()
	var key: String = "formula.ocr.motor_hint" if _recognized_draft else "formula.editor.motor_hint"
	_motor_hint.text = NotLightL10n.text(key, {"trigger": trigger})


func _clear_reference_preview() -> void:
	if _reference_preview != null:
		_reference_preview.texture = null
	if _reference_panel != null:
		_reference_panel.visible = false


func insert_reference_entry(entry_id: StringName) -> void:
	if _source_edit == null:
		return
	_syncing = true
	var inserted: bool = LatexSourceEditing.insert_reference_entry(_source_edit, entry_id)
	_syncing = false
	if inserted:
		_invalidate_compute_for_source_change()
		_refresh_compute_controls()
		_schedule_preview(true)


func _on_source_changed() -> void:
	if _syncing:
		return
	_invalidate_compute_for_source_change()
	if _source_edit.text.length() > FormulaStore.MAX_SOURCE_LENGTH:
		_syncing = true
		_source_edit.text = FormulaStore.normalize_source(_source_edit.text)
		_source_edit.set_caret_line(_source_edit.get_line_count() - 1)
		_source_edit.set_caret_column(_source_edit.get_line(_source_edit.get_caret_line()).length())
		_syncing = false
	_refresh_compute_controls()
	_schedule_preview()


func _on_option_changed(_index: int) -> void:
	if not _syncing:
		_schedule_preview()


func _on_scale_changed(value: float) -> void:
	_scale_label.text = NotLightL10n.text("ui.format.scale_two_decimals") % value
	if not _syncing:
		_schedule_preview()


func apply_color_from_popover(color: Color) -> void:
	var normalized: Color = Color(color.r, color.g, color.b, 1.0)
	if normalized.to_html(false) == _current_color.to_html(false):
		return
	_current_color = normalized
	_update_color_button()
	_update_preview_tint()


func _update_preview_tint() -> void:
	if _preview != null:
		_preview.modulate = Color(_current_color.r, _current_color.g, _current_color.b, 1.0)


func _update_color_button() -> void:
	if _color_button == null:
		return
	_color_button.text = NotLightL10n.text("ui.format.hex_color") % _current_color.to_html(false).to_upper()
	var border: Color = NotLightTheme.semantic_color("border_strong")
	var normal: StyleBoxFlat = _color_swatch_style(_current_color, border)
	var hover: StyleBoxFlat = _color_swatch_style(_current_color.lightened(0.06), NotLightTheme.semantic_color("accent"))
	var pressed: StyleBoxFlat = _color_swatch_style(_current_color.darkened(0.04), NotLightTheme.semantic_color("accent"))
	_color_button.add_theme_stylebox_override("normal", normal)
	_color_button.add_theme_stylebox_override("hover", hover)
	_color_button.add_theme_stylebox_override("pressed", pressed)
	_color_button.add_theme_stylebox_override("hover_pressed", pressed)
	var luminance: float = 0.2126 * _current_color.r + 0.7152 * _current_color.g + 0.0722 * _current_color.b
	var text_color: Color = Color("#172019") if luminance > 0.58 else Color("#fffdf7")
	_color_button.add_theme_color_override("font_color", text_color)
	_color_button.add_theme_color_override("font_hover_color", text_color)
	_color_button.add_theme_color_override("font_pressed_color", text_color)


func _color_swatch_style(color: Color, border: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	return style


func _schedule_preview(immediate: bool = false) -> void:
	if not visible or _debounce_timer == null:
		return
	_debounce_timer.stop()
	if immediate:
		_request_preview()
	else:
		NotLightL10n.bind_text(_status, "formula.editor.waiting")
		_debounce_timer.start()


func _request_preview() -> void:
	_preview.texture = null
	_update_preview_tint()
	_details.visible = false
	_details_button.visible = false
	_last_error_detail = ""
	if _service == null:
		NotLightL10n.bind_text(_status, "formula.backend.unavailable")
		return
	var record: Dictionary = current_record()
	if str(record.get("source_latex", "")).strip_edges().is_empty():
		_current_cache_key = ""
		NotLightL10n.bind_text(_status, "formula.editor.empty_preview")
		return
	_status.text = _service.backend_status_text() if not _service.backend_available() else NotLightL10n.text("formula.editor.rendering")
	_preview_token += 1
	var texture: Texture2D = _service.request_preview_texture(record, PREVIEW_EXTENT, _preview_token)
	_current_cache_key = _service.cache_key_for_record(record, PREVIEW_EXTENT)
	if texture != null:
		_preview.texture = texture
		_update_preview_tint()
		NotLightL10n.bind_text(_status, "formula.editor.ready")
	elif not _current_cache_key.is_empty():
		# Deterministic failures are sticky by cache key to prevent hot retry loops.
		# Surface an existing failure immediately when reopening the same formula.
		var cached_failure: String = _service.get_failure_message(_current_cache_key)
		if not cached_failure.is_empty():
			var cached_detail: String = _service.get_failure_detail(_current_cache_key)
			_on_render_failed(_current_cache_key, cached_failure, cached_detail)


func _on_texture_ready(cache_key: String) -> void:
	if not visible or _service == null:
		return
	if _compute_result != null and not _compute_cache_key.is_empty() and cache_key == _compute_cache_key:
		var compute_record: Dictionary = _compute_result.formula_record(current_record())
		var compute_texture: Texture2D = _service.get_cached_texture(compute_record, PREVIEW_EXTENT)
		if compute_texture != null:
			_apply_compute_preview_texture(compute_texture, compute_record)
	if _current_cache_key.is_empty():
		_current_cache_key = _service.cache_key_for_record(current_record(), PREVIEW_EXTENT)
	if cache_key != _current_cache_key:
		return
	var texture: Texture2D = _service.get_cached_texture(current_record(), PREVIEW_EXTENT)
	if texture != null:
		_preview.texture = texture
		_update_preview_tint()
		NotLightL10n.bind_text(_status, "formula.editor.ready")
		_details_button.visible = false
		_details.visible = false


func _on_render_failed(cache_key: String, message: String, detail: String) -> void:
	if not visible:
		return
	if not _compute_cache_key.is_empty() and cache_key == _compute_cache_key:
		# The structured result is still valid even if the presentation renderer
		# cannot create a texture. Keep the plain/LaTeX fallback visible.
		_compute_result_preview.texture = null
		_compute_result_fallback.visible = true
	if cache_key != _current_cache_key:
		return
	_preview.texture = null
	_status.text = NotLightL10n.text("formula.editor.error", {"message": message})
	_last_error_detail = detail
	_details.text = detail
	_details_button.visible = not detail.is_empty()
	_details.visible = false


func _on_backend_status_changed() -> void:
	_refresh_backend_status()
	if visible:
		_schedule_preview(true)


func _refresh_backend_status() -> void:
	if _status == null or _service == null:
		return
	if visible and not _service.backend_available():
		_status.text = _service.backend_status_text()


func _select_mode(mode: int) -> void:
	for index: int in range(_mode_option.item_count):
		if _mode_option.get_item_id(index) == mode:
			_mode_option.select(index)
			return


func _copy_latex() -> void:
	ClipboardService.copy_text(FormulaStore.normalize_source(_source_edit.text))
	NotLightL10n.bind_text(_status, "formula.editor.copied")


func _cancel() -> void:
	close_editor()
	canceled.emit()


func _apply() -> void:
	var record: Dictionary = current_record()
	if str(record.get("source_latex", "")).strip_edges().is_empty():
		NotLightL10n.bind_text(_status, "formula.error.empty")
		return
	apply_requested.emit(record)
