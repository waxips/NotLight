# SPDX-License-Identifier: GPL-3.0-or-later
class_name FormulaComputationResultPanel
extends PanelContainer

signal place_requested(result: MathComputationResult)
signal replace_requested(result: MathComputationResult)
signal cancel_requested
signal close_requested

const VIEWPORT_MARGIN: float = 18.0
const TOP_UI_SAFE_Y: float = 92.0
const ANCHOR_GAP: float = 14.0
const PANEL_WIDTH: float = 420.0
const PREVIEW_EXTENT: float = 760.0

var _service: FormulaRenderService
var _result: MathComputationResult
var _template: Dictionary = {}
var _operation: StringName = &""
var _busy: bool = false
var _cache_key: String = ""
var _anchor_rect: Rect2 = Rect2()
var _viewport_size: Vector2 = Vector2.ZERO

var _title: Label
var _status: Label
var _motor_hint: Label
var _preview_shell: PanelContainer
var _preview: TextureRect
var _fallback: Label
var _place_button: Button
var _replace_button: Button
var _copy_button: Button
var _cancel_button: Button
var _close_button: Button


func _ready() -> void:
	theme_type_variation = "FloatingPanel"
	z_index = 445
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	_build_ui()


func configure(service: FormulaRenderService) -> void:
	if _service != null:
		if _service.texture_ready.is_connected(_on_texture_ready):
			_service.texture_ready.disconnect(_on_texture_ready)
		if _service.render_failed.is_connected(_on_render_failed):
			_service.render_failed.disconnect(_on_render_failed)
	_service = service
	if _service != null:
		if not _service.texture_ready.is_connected(_on_texture_ready):
			_service.texture_ready.connect(_on_texture_ready)
		if not _service.render_failed.is_connected(_on_render_failed):
			_service.render_failed.connect(_on_render_failed)


func show_pending(operation: StringName, anchor_rect: Rect2, viewport_size: Vector2) -> void:
	_result = null
	_template = {}
	_operation = operation
	_busy = true
	_cache_key = ""
	_anchor_rect = anchor_rect
	_viewport_size = viewport_size
	_title.text = NotLightL10n.text(MathComputationOperation.label_key(operation))
	NotLightL10n.bind_text(_status, "formula.compute.pending")
	_preview.texture = null
	_fallback.text = "ƒx"
	_fallback.visible = true
	_preview_shell.visible = true
	_place_button.visible = false
	_replace_button.visible = false
	_copy_button.visible = false
	_cancel_button.visible = true
	_close_button.visible = false
	visible = true
	call_deferred("_place_near_anchor")


func show_result(result: MathComputationResult, template: Dictionary, can_replace: bool) -> void:
	if result == null or not result.ok:
		return
	_result = result
	_template = template.duplicate(true)
	_operation = result.operation
	_busy = false
	_title.text = NotLightL10n.text(MathComputationOperation.label_key(result.operation))
	NotLightL10n.bind_text(_status, "formula.compute.done")
	_place_button.visible = true
	_replace_button.visible = can_replace
	_copy_button.visible = true
	_cancel_button.visible = false
	_close_button.visible = true
	_request_preview()
	call_deferred("_place_near_anchor")


func show_error_key(message_key: String) -> void:
	_result = null
	_busy = false
	_cache_key = ""
	_preview.texture = null
	_preview_shell.visible = false
	NotLightL10n.bind_text(_status, message_key)
	_place_button.visible = false
	_replace_button.visible = false
	_copy_button.visible = false
	_cancel_button.visible = false
	_close_button.visible = true
	visible = true
	call_deferred("_place_near_anchor")


func close_panel() -> void:
	_busy = false
	_result = null
	_template = {}
	_cache_key = ""
	_preview.texture = null
	visible = false


func is_busy() -> bool:
	return visible and _busy


func has_result() -> bool:
	return visible and _result != null and _result.ok


func can_place_result() -> bool:
	return has_result() and _place_button != null and _place_button.visible


func can_replace_result() -> bool:
	return has_result() and _replace_button != null and _replace_button.visible


func can_cancel_request() -> bool:
	return visible and _busy


func action_place() -> bool:
	if not can_place_result():
		return false
	_on_place_pressed()
	return true


func action_replace() -> bool:
	if not can_replace_result():
		return false
	_on_replace_pressed()
	return true


func action_copy() -> bool:
	if not has_result():
		return false
	_on_copy_pressed()
	return true


func action_cancel() -> bool:
	if not can_cancel_request():
		return false
	cancel_requested.emit()
	return true


func action_close() -> bool:
	if not visible or _busy:
		return false
	close_requested.emit()
	return true


func _build_ui() -> void:
	var outer: VBoxContainer = VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	add_child(outer)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	outer.add_child(header)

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

	_title = Label.new()
	_title.theme_type_variation = "SectionTitleLabel"
	title_box.add_child(_title)

	var backend: Label = Label.new()
	NotLightL10n.bind_text(backend, "formula.compute.local_backend")
	backend.theme_type_variation = "CaptionLabel"
	backend.add_theme_color_override("font_color", NotLightTheme.semantic_color("text_muted"))
	title_box.add_child(backend)

	_status = Label.new()
	_status.theme_type_variation = "BodyMutedLabel"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	outer.add_child(_status)

	_motor_hint = Label.new()
	_motor_hint.theme_type_variation = "CaptionLabel"
	_motor_hint.add_theme_color_override("font_color", NotLightTheme.semantic_color("text_muted"))
	_motor_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var bindings: InteractionGestureBindings = InteractionConfigCatalog.gesture_bindings()
	_motor_hint.text = NotLightL10n.text("formula.compute.result_motor_hint", {
		"trigger": bindings.decision_trigger_display_name(),
	})
	outer.add_child(_motor_hint)

	_preview_shell = PanelContainer.new()
	_preview_shell.theme_type_variation = "SoftPanel"
	_preview_shell.custom_minimum_size = Vector2(PANEL_WIDTH - 24.0, 128.0)
	outer.add_child(_preview_shell)

	var preview_center: CenterContainer = CenterContainer.new()
	preview_center.custom_minimum_size = Vector2(0.0, 128.0)
	_preview_shell.add_child(preview_center)

	_preview = TextureRect.new()
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.custom_minimum_size = Vector2(PANEL_WIDTH - 56.0, 104.0)
	preview_center.add_child(_preview)

	_fallback = Label.new()
	_fallback.theme_type_variation = "DisplayLabel"
	_fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fallback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fallback.add_theme_color_override("font_color", NotLightTheme.semantic_color("text_muted"))
	_fallback.custom_minimum_size = Vector2(PANEL_WIDTH - 56.0, 104.0)
	preview_center.add_child(_fallback)

	var buttons: HFlowContainer = HFlowContainer.new()
	buttons.add_theme_constant_override("h_separation", 6)
	buttons.add_theme_constant_override("v_separation", 6)
	outer.add_child(buttons)

	_place_button = Button.new()
	NotLightL10n.bind_text(_place_button, "formula.compute.place")
	_place_button.theme_type_variation = "PrimaryButton"
	_place_button.pressed.connect(_on_place_pressed)
	buttons.add_child(_place_button)

	_replace_button = Button.new()
	NotLightL10n.bind_text(_replace_button, "formula.compute.replace")
	_replace_button.theme_type_variation = "SecondaryButton"
	_replace_button.pressed.connect(_on_replace_pressed)
	buttons.add_child(_replace_button)

	_copy_button = Button.new()
	NotLightL10n.bind_text(_copy_button, "formula.compute.copy")
	_copy_button.theme_type_variation = "GhostButton"
	_copy_button.pressed.connect(_on_copy_pressed)
	buttons.add_child(_copy_button)

	_cancel_button = Button.new()
	NotLightL10n.bind_text(_cancel_button, "formula.compute.cancel")
	_cancel_button.theme_type_variation = "GhostButton"
	_cancel_button.pressed.connect(func() -> void: cancel_requested.emit())
	buttons.add_child(_cancel_button)

	_close_button = Button.new()
	NotLightL10n.bind_text(_close_button, "common.close")
	_close_button.theme_type_variation = "GhostButton"
	_close_button.pressed.connect(func() -> void: close_requested.emit())
	buttons.add_child(_close_button)


func _request_preview() -> void:
	_preview.texture = null
	_fallback.text = _result.plain if _result != null and not _result.plain.strip_edges().is_empty() else (_result.latex if _result != null else "ƒx")
	_fallback.visible = true
	_preview_shell.visible = true
	if _service == null or _result == null:
		return
	var record: Dictionary = _result.formula_record(_template)
	if record.is_empty():
		return
	var texture: Texture2D = _service.request_texture(record, PREVIEW_EXTENT)
	_cache_key = _service.cache_key_for_record(record, PREVIEW_EXTENT)
	if texture != null:
		_apply_preview_texture(texture, record)


func _on_texture_ready(cache_key: String) -> void:
	if not visible or _result == null or _service == null:
		return
	var record: Dictionary = _result.formula_record(_template)
	if _cache_key.is_empty():
		_cache_key = _service.cache_key_for_record(record, PREVIEW_EXTENT)
	if cache_key != _cache_key:
		return
	var texture: Texture2D = _service.get_cached_texture(record, PREVIEW_EXTENT)
	if texture != null:
		_apply_preview_texture(texture, record)


func _on_render_failed(cache_key: String, _message: String, _detail: String) -> void:
	if visible and cache_key == _cache_key:
		_fallback.visible = true


func _apply_preview_texture(texture: Texture2D, record: Dictionary) -> void:
	_preview.texture = texture
	_fallback.visible = false
	var raw_color: Variant = record.get("foreground", FormulaStore.DEFAULT_FOREGROUND)
	_preview.modulate = raw_color if raw_color is Color else FormulaStore.DEFAULT_FOREGROUND


func _on_place_pressed() -> void:
	if _result != null and _result.ok:
		place_requested.emit(_result)


func _on_replace_pressed() -> void:
	if _result != null and _result.ok:
		replace_requested.emit(_result)


func _on_copy_pressed() -> void:
	if _result == null:
		return
	var text: String = _result.latex if not _result.latex.is_empty() else _result.plain
	if not text.is_empty():
		ClipboardService.copy_text(text)


func _place_near_anchor() -> void:
	if not visible:
		return
	var desired: Vector2 = get_combined_minimum_size()
	desired.x = minf(PANEL_WIDTH, maxf(320.0, _viewport_size.x - VIEWPORT_MARGIN * 2.0))
	var x: float = clampf(
		_anchor_rect.end.x + ANCHOR_GAP,
		VIEWPORT_MARGIN,
		maxf(VIEWPORT_MARGIN, _viewport_size.x - desired.x - VIEWPORT_MARGIN)
	)
	if x < _anchor_rect.end.x and _anchor_rect.position.x - desired.x - ANCHOR_GAP >= VIEWPORT_MARGIN:
		x = _anchor_rect.position.x - desired.x - ANCHOR_GAP
	var y: float = clampf(
		_anchor_rect.get_center().y - desired.y * 0.5,
		TOP_UI_SAFE_Y,
		maxf(TOP_UI_SAFE_Y, _viewport_size.y - desired.y - VIEWPORT_MARGIN)
	)
	position = Vector2(x, y)
	size = desired
