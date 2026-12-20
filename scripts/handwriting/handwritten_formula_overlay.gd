# SPDX-License-Identifier: GPL-3.0-or-later
class_name HandwrittenFormulaOverlay
extends Control

signal closed
signal draft_committed(draft: HandwrittenFormulaDraft)
signal error_requested(message: String)
signal latex_reference_requested

const PREVIEW_EXTENT: float = 512.0
const PREVIEW_DEBOUNCE_SECONDS: float = 0.32

var _recognition_service: HandwrittenMathRecognitionService
var _render_service: FormulaRenderService
var _draft: HandwrittenFormulaDraft = HandwrittenFormulaDraft.new()
var _shell: AdaptiveModalWorkspaceShell
var _canvas: HandwritingInkCanvas
var _runtime_status: Label
var _recognize_button: Button
var _commit_button: Button
var _undo_button: Button
var _clear_button: Button
var _choose_runtime_button: Button
var _busy_indicator: ProgressBar
var _source_edit: TextEdit
var _mode_option: OptionButton
var _scale_slider: HSlider
var _scale_label: Label
var _preview: TextureRect
var _preview_status: Label
var _disposition_row: HBoxContainer
var _disposition_option: OptionButton
var _folder_dialog: FileDialog
var _preview_timer: Timer
var _request_id: String = ""
var _current_cache_key: String = ""
var _preview_token: int = 0
var _syncing: bool = false


func _ready() -> void:
	z_index = 470
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	_build_folder_dialog()
	_preview_timer = Timer.new()
	_preview_timer.one_shot = true
	_preview_timer.wait_time = PREVIEW_DEBOUNCE_SECONDS
	_preview_timer.timeout.connect(_request_preview)
	add_child(_preview_timer)


func configure(recognition_service: HandwrittenMathRecognitionService, render_service: FormulaRenderService) -> void:
	if _recognition_service != null:
		_disconnect_recognition_service(_recognition_service)
	if _render_service != null:
		_disconnect_render_service(_render_service)
	_recognition_service = recognition_service
	_render_service = render_service
	if _recognition_service != null:
		_recognition_service.recognition_started.connect(_on_recognition_started)
		_recognition_service.recognition_succeeded.connect(_on_recognition_succeeded)
		_recognition_service.recognition_failed.connect(_on_recognition_failed)
		_recognition_service.recognition_cancelled.connect(_on_recognition_cancelled)
		_recognition_service.runtime_changed.connect(_on_runtime_changed)
	if _render_service != null:
		_render_service.texture_ready.connect(_on_texture_ready)
		_render_service.render_failed.connect(_on_render_failed)
		_render_service.backend_status_changed.connect(_on_backend_status_changed)
	_refresh_runtime_state()


func open_overlay(clear_expression: bool = true) -> void:
	var draft: HandwrittenFormulaDraft = _draft.duplicate_draft()
	if clear_expression:
		draft = HandwrittenFormulaDraft.new()
	open_draft(draft)


func open_draft(draft: HandwrittenFormulaDraft, recognize_immediately: bool = false) -> void:
	_request_id = ""
	_draft = draft.duplicate_draft() if draft != null else HandwrittenFormulaDraft.new()
	if _draft.expression == null:
		_draft.expression = InkExpression.new()
	_canvas.set_expression(_draft.expression)
	_syncing = true
	var normalized: Dictionary = FormulaRenderService.normalize_record(_draft.formula_record)
	_source_edit.text = str(normalized.get("source_latex", ""))
	_select_mode(int(normalized.get("display_mode", FormulaStore.DEFAULT_DISPLAY_MODE)))
	_scale_slider.value = float(normalized.get("font_scale", FormulaStore.DEFAULT_FONT_SCALE))
	_scale_label.text = NotLightL10n.text("ui.format.scale_two_decimals") % _scale_slider.value
	var foreground_value: Variant = normalized.get("foreground", FormulaStore.DEFAULT_FOREGROUND)
	_preview.modulate = foreground_value if foreground_value is Color else FormulaStore.DEFAULT_FOREGROUND
	_syncing = false
	_disposition_row.visible = _draft.has_source_strokes()
	_disposition_option.select(0)
	_preview.texture = null
	_current_cache_key = ""
	_preview_token += 1
	visible = true
	_shell.present()
	_refresh_runtime_state()
	_refresh_actions()
	_schedule_preview(true)
	_canvas.grab_focus()
	if recognize_immediately:
		call_deferred("_recognize_if_ready")


func is_open() -> bool:
	return visible


func apply_companion_layout(plan: CompanionPanelLayoutPlan) -> void:
	if _shell == null or plan == null:
		return
	_shell.set_panel_rect_override(plan.workspace_rect)
	_shell.set_panel_visible(plan.workspace_visible)
	# While a companion surface owns the foreground interaction context, a click
	# in the shared backdrop must not accidentally dismiss the handwriting draft.
	_shell.set_dismiss_on_scrim_enabled(false)


func clear_companion_layout() -> void:
	if _shell == null:
		return
	_shell.set_panel_visible(true)
	_shell.set_dismiss_on_scrim_enabled(true)
	_shell.clear_panel_rect_override()


func close_overlay() -> void:
	if not _request_id.is_empty() and _recognition_service != null:
		_recognition_service.cancel_active()
	_request_id = ""
	if _preview_timer != null:
		_preview_timer.stop()
	visible = false
	clear_companion_layout()
	_shell.dismiss()
	_set_busy(false)
	closed.emit()


func _build_ui() -> void:
	_shell = AdaptiveModalWorkspaceShell.new()
	_shell.configure(Vector2(1060.0, 680.0), Vector2(760.0, 560.0))
	_shell.dismiss_requested.connect(close_overlay)
	add_child(_shell)
	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 9)
	_shell.content_host.add_child(root)
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	root.add_child(header)
	var title_stack: VBoxContainer = VBoxContainer.new()
	title_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_stack.add_theme_constant_override("separation", 2)
	header.add_child(title_stack)
	var title: Label = Label.new()
	NotLightL10n.bind_text(title, "handwriting.workspace_title")
	title.theme_type_variation = "SectionTitleLabel"
	title_stack.add_child(title)
	var description: Label = Label.new()
	NotLightL10n.bind_text(description, "handwriting.workspace_description")
	description.theme_type_variation = "CaptionLabel"
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_stack.add_child(description)
	var close_button: Button = Button.new()
	close_button.text = "×"
	close_button.theme_type_variation = "IconButton"
	close_button.custom_minimum_size = Vector2(38.0, 38.0)
	NotLightL10n.bind_tooltip(close_button, "common.close")
	close_button.pressed.connect(close_overlay)
	header.add_child(close_button)
	var runtime_row: HBoxContainer = HBoxContainer.new()
	runtime_row.add_theme_constant_override("separation", 8)
	root.add_child(runtime_row)
	_runtime_status = Label.new()
	_runtime_status.theme_type_variation = "CaptionStrongLabel"
	_runtime_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	runtime_row.add_child(_runtime_status)
	_choose_runtime_button = Button.new()
	NotLightL10n.bind_text(_choose_runtime_button, "handwriting.choose_seshat")
	_choose_runtime_button.theme_type_variation = "GhostButton"
	_choose_runtime_button.pressed.connect(_open_folder_dialog)
	runtime_row.add_child(_choose_runtime_button)
	var workspace: HSplitContainer = HSplitContainer.new()
	workspace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	workspace.size_flags_vertical = Control.SIZE_EXPAND_FILL
	workspace.split_offset = 110
	root.add_child(workspace)
	workspace.add_child(_build_ink_column())
	workspace.add_child(_build_formula_column())
	_busy_indicator = ProgressBar.new()
	_busy_indicator.indeterminate = true
	_busy_indicator.show_percentage = false
	_busy_indicator.visible = false
	_busy_indicator.custom_minimum_size = Vector2(0.0, 4.0)
	root.add_child(_busy_indicator)
	var actions: HBoxContainer = HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	root.add_child(actions)
	_undo_button = Button.new()
	NotLightL10n.bind_text(_undo_button, "handwriting.undo_stroke")
	_undo_button.theme_type_variation = "GhostButton"
	_undo_button.pressed.connect(func() -> void: _canvas.undo_stroke())
	actions.add_child(_undo_button)
	_clear_button = Button.new()
	NotLightL10n.bind_text(_clear_button, "common.clear")
	_clear_button.theme_type_variation = "GhostButton"
	_clear_button.pressed.connect(_canvas.clear_expression)
	actions.add_child(_clear_button)
	var gesture_hint: Label = Label.new()
	NotLightL10n.bind_text(gesture_hint, "handwriting.gesture_hint")
	gesture_hint.theme_type_variation = "CaptionLabel"
	gesture_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gesture_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	actions.add_child(gesture_hint)
	var cancel_button: Button = Button.new()
	NotLightL10n.bind_text(cancel_button, "common.cancel")
	cancel_button.theme_type_variation = "GhostButton"
	cancel_button.pressed.connect(close_overlay)
	actions.add_child(cancel_button)
	_recognize_button = Button.new()
	NotLightL10n.bind_text(_recognize_button, "handwriting.recognize")
	_recognize_button.theme_type_variation = "SecondaryButton"
	_recognize_button.pressed.connect(_recognize)
	actions.add_child(_recognize_button)
	_commit_button = Button.new()
	NotLightL10n.bind_text(_commit_button, "handwriting.insert_formula")
	_commit_button.theme_type_variation = "PrimaryButton"
	_commit_button.pressed.connect(_commit)
	actions.add_child(_commit_button)


func _build_ink_column() -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.custom_minimum_size = Vector2(410.0, 0.0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 6)
	var label: Label = Label.new()
	NotLightL10n.bind_text(label, "handwriting.ink_title")
	label.theme_type_variation = "CaptionStrongLabel"
	column.add_child(label)
	var canvas_panel: PanelContainer = PanelContainer.new()
	canvas_panel.theme_type_variation = "SoftPanel"
	canvas_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas_panel.clip_contents = true
	column.add_child(canvas_panel)
	_canvas = HandwritingInkCanvas.new()
	_canvas.custom_minimum_size = Vector2(410.0, 300.0)
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.expression_changed.connect(_on_expression_changed)
	canvas_panel.add_child(_canvas)
	var hint: Label = Label.new()
	NotLightL10n.bind_text(hint, "handwriting.canvas_hint")
	hint.theme_type_variation = "CaptionLabel"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(hint)
	return column


func _build_formula_column() -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.custom_minimum_size = Vector2(330.0, 0.0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 7)
	var label: Label = Label.new()
	NotLightL10n.bind_text(label, "handwriting.result_title")
	label.theme_type_variation = "CaptionStrongLabel"
	column.add_child(label)
	_source_edit = TextEdit.new()
	_source_edit.theme_type_variation = "FormulaSourceEdit"
	_source_edit.custom_minimum_size = Vector2(0.0, 120.0)
	_source_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_source_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	NotLightL10n.bind_placeholder_text(_source_edit, "handwriting.result_placeholder")
	_source_edit.text_changed.connect(_on_source_changed)
	column.add_child(_source_edit)
	var options: HBoxContainer = HBoxContainer.new()
	options.add_theme_constant_override("separation", 8)
	column.add_child(options)
	_mode_option = OptionButton.new()
	_mode_option.add_item(NotLightL10n.text("formula.mode.inline"), FormulaStore.DISPLAY_INLINE)
	_mode_option.add_item(NotLightL10n.text("formula.mode.block"), FormulaStore.DISPLAY_BLOCK)
	_mode_option.item_selected.connect(func(_index: int) -> void: _schedule_preview())
	options.add_child(_mode_option)
	var scale_caption: Label = Label.new()
	NotLightL10n.bind_text(scale_caption, "formula.editor.scale")
	scale_caption.theme_type_variation = "CaptionLabel"
	options.add_child(scale_caption)
	_scale_slider = HSlider.new()
	_scale_slider.min_value = FormulaStore.MIN_FONT_SCALE
	_scale_slider.max_value = FormulaStore.MAX_FONT_SCALE
	_scale_slider.step = 0.05
	_scale_slider.value = FormulaStore.DEFAULT_FONT_SCALE
	_scale_slider.scrollable = false
	_scale_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scale_slider.value_changed.connect(_on_scale_changed)
	options.add_child(_scale_slider)
	_scale_label = Label.new()
	_scale_label.custom_minimum_size = Vector2(48.0, 0.0)
	_scale_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	options.add_child(_scale_label)
	var reference_button: Button = Button.new()
	NotLightL10n.bind_text(reference_button, "pie.action.formula_reference")
	reference_button.theme_type_variation = "GhostButton"
	NotLightL10n.bind_tooltip(reference_button, "handwriting.reference_tooltip")
	reference_button.pressed.connect(func() -> void: latex_reference_requested.emit())
	column.add_child(reference_button)
	var preview_panel: PanelContainer = PanelContainer.new()
	preview_panel.theme_type_variation = "SoftPanel"
	preview_panel.custom_minimum_size = Vector2(0.0, 150.0)
	preview_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_panel.clip_contents = true
	column.add_child(preview_panel)
	var preview_center: CenterContainer = CenterContainer.new()
	preview_panel.add_child(preview_center)
	_preview = TextureRect.new()
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.custom_minimum_size = Vector2(300.0, 132.0)
	_preview.modulate = FormulaStore.DEFAULT_FOREGROUND
	preview_center.add_child(_preview)
	_preview_status = Label.new()
	_preview_status.theme_type_variation = "CaptionLabel"
	_preview_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_preview_status)
	_disposition_row = HBoxContainer.new()
	_disposition_row.add_theme_constant_override("separation", 8)
	column.add_child(_disposition_row)
	var disposition_label: Label = Label.new()
	NotLightL10n.bind_text(disposition_label, "handwriting.source_strokes")
	disposition_label.theme_type_variation = "CaptionStrongLabel"
	_disposition_row.add_child(disposition_label)
	_disposition_option = OptionButton.new()
	_disposition_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_disposition_option.add_item(NotLightL10n.text("handwriting.keep_strokes"), HandwrittenFormulaDraft.SourceDisposition.KEEP_STROKES)
	_disposition_option.add_item(NotLightL10n.text("handwriting.replace_strokes"), HandwrittenFormulaDraft.SourceDisposition.REPLACE_STROKES)
	_disposition_row.add_child(_disposition_option)
	return column


func _build_folder_dialog() -> void:
	_folder_dialog = FileDialog.new()
	_folder_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	_folder_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_folder_dialog.use_native_dialog = false
	_folder_dialog.mode_overrides_title = false
	_folder_dialog.title = NotLightL10n.text("handwriting.choose_seshat_title")
	_folder_dialog.dir_selected.connect(_on_runtime_directory_selected)
	add_child(_folder_dialog)


func _open_folder_dialog() -> void:
	if _folder_dialog == null:
		return
	if _recognition_service != null and not _recognition_service.runtime_root().is_empty():
		_folder_dialog.current_dir = _recognition_service.runtime_root()
	_folder_dialog.popup_centered_ratio(0.72)


func _on_runtime_directory_selected(path: String) -> void:
	if _recognition_service == null:
		return
	var validation_error: StringName = _recognition_service.runtime_root_validation_error(path)
	if not validation_error.is_empty():
		error_requested.emit(NotLightL10n.text(String(validation_error)))
		_refresh_runtime_state()
		return
	if not _recognition_service.set_runtime_root(path):
		error_requested.emit(NotLightL10n.text("handwriting.error.runtime_settings_save_failed"))
	_refresh_runtime_state()


func _recognize() -> bool:
	if _recognition_service == null or not _recognition_service.is_runtime_available():
		error_requested.emit(NotLightL10n.text("optional.need_seshat"))
		return false
	if _canvas == null or _canvas.is_empty() or not _request_id.is_empty():
		return false
	_request_id = _recognition_service.request_expression(_canvas.expression_copy())
	if _request_id.is_empty():
		error_requested.emit(NotLightL10n.text("handwriting.error.start_failed"))
		return false
	_set_busy(true)
	return true


func _commit() -> bool:
	var record: Dictionary = _current_record()
	if str(record.get("source_latex", "")).strip_edges().is_empty():
		_preview_status.text = NotLightL10n.text("formula.error.empty")
		return false
	_draft.expression = _canvas.expression_copy()
	_draft.formula_record = record
	_draft.source_disposition = _disposition_option.get_selected_id() if _draft.has_source_strokes() else HandwrittenFormulaDraft.SourceDisposition.KEEP_STROKES
	var committed: HandwrittenFormulaDraft = _draft.duplicate_draft()
	visible = false
	clear_companion_layout()
	_shell.dismiss()
	draft_committed.emit(committed)
	closed.emit()
	return true


func _on_expression_changed() -> void:
	_draft.expression = _canvas.expression_copy()
	_refresh_actions()


func _on_source_changed() -> void:
	if _syncing:
		return
	if _source_edit.text.length() > FormulaStore.MAX_SOURCE_LENGTH:
		_syncing = true
		_source_edit.text = FormulaStore.normalize_source(_source_edit.text)
		_syncing = false
	_schedule_preview()
	_refresh_actions()


func _on_scale_changed(value: float) -> void:
	_scale_label.text = NotLightL10n.text("ui.format.scale_two_decimals") % value
	if not _syncing:
		_schedule_preview()


func _current_record() -> Dictionary:
	var foreground_value: Variant = _draft.formula_record.get("foreground", FormulaStore.DEFAULT_FOREGROUND)
	var foreground: Color = foreground_value if foreground_value is Color else FormulaStore.DEFAULT_FOREGROUND
	return FormulaRenderService.normalize_record({
		"source_latex": _source_edit.text,
		"display_mode": _mode_option.get_selected_id(),
		"font_scale": float(_scale_slider.value),
		"foreground": foreground,
	})


func _schedule_preview(immediate: bool = false) -> void:
	if _preview_timer == null:
		return
	_preview_timer.stop()
	if immediate:
		_request_preview()
	else:
		_preview_timer.start()


func _request_preview() -> void:
	_preview_token += 1
	_current_cache_key = ""
	_preview.texture = null
	var record: Dictionary = _current_record()
	if str(record.get("source_latex", "")).strip_edges().is_empty():
		_preview_status.text = NotLightL10n.text("handwriting.preview_waiting")
		return
	if _render_service == null or not _render_service.backend_available():
		_preview_status.text = _render_service.backend_status_text() if _render_service != null else NotLightL10n.text("formula.backend.unavailable")
		return
	_current_cache_key = _render_service.cache_key_for_record(record, PREVIEW_EXTENT)
	var texture: Texture2D = _render_service.request_preview_texture(record, PREVIEW_EXTENT, _preview_token)
	if texture != null:
		_preview.texture = texture
		_preview_status.text = NotLightL10n.text("formula.editor.ready")
	else:
		_preview_status.text = NotLightL10n.text("handwriting.preview_rendering")


func _on_texture_ready(cache_key: String) -> void:
	if not visible or _render_service == null or cache_key != _current_cache_key:
		return
	var texture: Texture2D = _render_service.get_cached_texture(_current_record(), PREVIEW_EXTENT)
	if texture != null:
		_preview.texture = texture
		_preview_status.text = NotLightL10n.text("formula.editor.ready")


func _on_render_failed(cache_key: String, message: String, detail: String) -> void:
	if not visible or cache_key != _current_cache_key:
		return
	_preview.texture = null
	_preview_status.text = NotLightL10n.text("formula.editor.error", {"message": message})
	if not detail.strip_edges().is_empty():
		_preview_status.tooltip_text = detail


func _on_backend_status_changed() -> void:
	if visible:
		_schedule_preview(true)


func _on_recognition_started(request_id: String) -> void:
	if request_id == _request_id:
		_set_busy(true)


func _on_recognition_succeeded(result: HandwrittenMathRecognitionResult) -> void:
	if result == null or result.request_id != _request_id:
		return
	_request_id = ""
	_set_busy(false)
	_syncing = true
	_source_edit.text = FormulaStore.normalize_source(result.latex)
	_syncing = false
	_source_edit.set_caret_line(_source_edit.get_line_count() - 1)
	_source_edit.set_caret_column(_source_edit.get_line(_source_edit.get_caret_line()).length())
	_schedule_preview(true)
	_refresh_actions()


func _on_recognition_failed(request_id: String, error_key: String, diagnostic: String) -> void:
	if request_id != _request_id:
		return
	_request_id = ""
	_set_busy(false)
	var message: String = NotLightL10n.text(error_key)
	if not diagnostic.strip_edges().is_empty():
		message += "\n" + diagnostic.strip_edges()
	error_requested.emit(message)


func _on_recognition_cancelled(request_id: String) -> void:
	if request_id == _request_id:
		_request_id = ""
		_set_busy(false)


func _on_runtime_changed(_available: bool, _root: String) -> void:
	_refresh_runtime_state()


func _refresh_runtime_state() -> void:
	if _runtime_status == null:
		return
	if _recognition_service != null and _recognition_service.is_runtime_available():
		_runtime_status.text = NotLightL10n.text("handwriting.seshat_auto_ready")
		_runtime_status.tooltip_text = _recognition_service.runtime_root()
	else:
		_runtime_status.text = NotLightL10n.text("optional.need_seshat")
		_runtime_status.tooltip_text = ""
	_refresh_actions()


func _refresh_actions() -> void:
	var busy: bool = not _request_id.is_empty()
	if _undo_button != null:
		_undo_button.disabled = busy or _canvas == null or _canvas.is_empty()
	if _clear_button != null:
		_clear_button.disabled = busy or _canvas == null or _canvas.is_empty()
	if _recognize_button != null:
		_recognize_button.disabled = busy or _canvas == null or _canvas.is_empty()
		_recognize_button.text = NotLightL10n.text("handwriting.recognize_again") if _source_edit != null and not _source_edit.text.strip_edges().is_empty() else NotLightL10n.text("handwriting.recognize")
	if _commit_button != null:
		_commit_button.disabled = busy or _source_edit == null or _source_edit.text.strip_edges().is_empty()


func _set_busy(busy: bool) -> void:
	if _canvas != null:
		_canvas.set_input_enabled(not busy)
	if _busy_indicator != null:
		_busy_indicator.visible = busy
	if _choose_runtime_button != null:
		_choose_runtime_button.disabled = busy
	if _source_edit != null:
		_source_edit.editable = not busy
	_refresh_actions()


func _select_mode(mode: int) -> void:
	for index: int in range(_mode_option.item_count):
		if _mode_option.get_item_id(index) == mode:
			_mode_option.select(index)
			return


func _disconnect_recognition_service(service: HandwrittenMathRecognitionService) -> void:
	if service.recognition_started.is_connected(_on_recognition_started):
		service.recognition_started.disconnect(_on_recognition_started)
	if service.recognition_succeeded.is_connected(_on_recognition_succeeded):
		service.recognition_succeeded.disconnect(_on_recognition_succeeded)
	if service.recognition_failed.is_connected(_on_recognition_failed):
		service.recognition_failed.disconnect(_on_recognition_failed)
	if service.recognition_cancelled.is_connected(_on_recognition_cancelled):
		service.recognition_cancelled.disconnect(_on_recognition_cancelled)
	if service.runtime_changed.is_connected(_on_runtime_changed):
		service.runtime_changed.disconnect(_on_runtime_changed)


func _disconnect_render_service(service: FormulaRenderService) -> void:
	if service.texture_ready.is_connected(_on_texture_ready):
		service.texture_ready.disconnect(_on_texture_ready)
	if service.render_failed.is_connected(_on_render_failed):
		service.render_failed.disconnect(_on_render_failed)
	if service.backend_status_changed.is_connected(_on_backend_status_changed):
		service.backend_status_changed.disconnect(_on_backend_status_changed)


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or event is not InputEventKey:
		return
	var key: InputEventKey = event as InputEventKey
	if key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		close_overlay()
		get_viewport().set_input_as_handled()


func has_ink() -> bool:
	return _canvas != null and not _canvas.is_empty()


func has_latex() -> bool:
	return _source_edit != null and not _source_edit.text.strip_edges().is_empty()


func is_busy() -> bool:
	return not _request_id.is_empty()


func has_source_strokes() -> bool:
	return _draft != null and _draft.has_source_strokes()


func replaces_source_strokes() -> bool:
	return has_source_strokes() and _disposition_option != null and _disposition_option.get_selected_id() == HandwrittenFormulaDraft.SourceDisposition.REPLACE_STROKES


func action_recognize() -> bool:
	return _recognize()


func action_commit() -> bool:
	return _commit()


func action_undo_stroke() -> bool:
	if is_busy() or not has_ink():
		return false
	_canvas.undo_stroke()
	return true


func action_clear() -> bool:
	if is_busy() or not has_ink():
		return false
	_canvas.clear_expression()
	return true


func action_focus_source() -> bool:
	if _source_edit == null:
		return false
	_source_edit.grab_focus()
	return true


func action_toggle_disposition() -> bool:
	if is_busy() or not has_source_strokes() or _disposition_option == null:
		return false
	var next_id: int = HandwrittenFormulaDraft.SourceDisposition.KEEP_STROKES if replaces_source_strokes() else HandwrittenFormulaDraft.SourceDisposition.REPLACE_STROKES
	for index: int in range(_disposition_option.item_count):
		if _disposition_option.get_item_id(index) == next_id:
			_disposition_option.select(index)
			return true
	return false


func action_cancel() -> bool:
	if not visible:
		return false
	close_overlay()
	return true


func insert_reference_entry(entry_id: StringName) -> bool:
	if _source_edit == null:
		return false
	_syncing = true
	var inserted: bool = LatexSourceEditing.insert_reference_entry(_source_edit, entry_id)
	_syncing = false
	if inserted:
		_schedule_preview(true)
		_refresh_actions()
	return inserted


func _recognize_if_ready() -> void:
	if visible and _recognition_service != null and _recognition_service.is_runtime_available() and has_ink():
		_recognize()
