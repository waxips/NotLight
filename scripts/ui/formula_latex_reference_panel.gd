# SPDX-License-Identifier: GPL-3.0-or-later
class_name FormulaLatexReferencePanel
extends PanelContainer

signal entry_requested(entry_id: StringName)
signal closed

const PREVIEW_EXTENT: float = 384.0
const SPATIAL_SCROLL_DEADZONE_RATIO: float = 0.30
const SPATIAL_SCROLL_MIN_SPEED: float = 150.0
const SPATIAL_SCROLL_MAX_SPEED: float = 980.0
const NORMAL_RIGHT_ANCHOR: float = 0.48
const SPATIAL_RIGHT_ANCHOR: float = 0.56
const CARD_HEIGHT: float = 150.0
const COMPACT_CARD_HEIGHT: float = 132.0
const PREVIEW_WIDTH: float = 286.0
const PREVIEW_HEIGHT: float = 108.0
const COMPACT_PREVIEW_MIN_WIDTH: float = 154.0
const COMPACT_PREVIEW_MAX_WIDTH: float = 188.0
const COMPACT_PREVIEW_HEIGHT: float = 82.0
const SYNTAX_FONT_SIZE: int = 18
const LAZY_PREVIEW_MARGIN: float = 180.0

var _service: FormulaRenderService
var _search: LineEdit
var _scroll: ScrollContainer
var _list: VBoxContainer
var _hint: Label
var _mode_hint: Label
var _empty_label: Label
var _buttons: Array[Button] = []
var _preview_rects: Array[TextureRect] = []
var _preview_panels: Array[PanelContainer] = []
var _preview_status_labels: Array[Label] = []
var _preview_cache_keys: Array[String] = []
var _title_labels: Array[Label] = []
var _preview_columns: Array[VBoxContainer] = []
var _arrows: Array[Label] = []
var _entries: Array[LatexReferenceEntry] = []
var _visible_indices: PackedInt32Array = PackedInt32Array()
var _active_entry_index: int = -1
var _keyboard_visible_index: int = -1
var _spatial_mode: bool = false
var _compact_mode: bool = false
var _spatial_input_suspended: bool = false
var _previous_focus: Control
var _layout_rect_override: Rect2 = Rect2()
var _layout_rect_override_enabled: bool = false
var _open_pending: bool = false
var _layout_warmup: ControlLayoutWarmup = ControlLayoutWarmup.new()
var _spatial_scroll_navigation: CursorSpatialNavigation = CursorSpatialNavigation.new()


func _ready() -> void:
	# This is a board-surface overlay, never a child of the compact Formula Editor.
	# Opening the reference also never grants focus to Search: the motor trigger must
	# remain available until the user explicitly clicks/focuses a text field.
	theme_type_variation = "FloatingPanel"
	z_index = 455
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	visible = false
	_spatial_scroll_navigation.configure(
		Vector2(0.0, 1.0),
		SPATIAL_SCROLL_MIN_SPEED,
		SPATIAL_SCROLL_MAX_SPEED,
		SPATIAL_SCROLL_DEADZONE_RATIO,
		1.45
	)
	_spatial_scroll_navigation.set_enabled(false)
	_build_ui()
	# Give every wrapped label/card a real panel width before the first show. The
	# panel stays hidden, but its geometry is no longer born at Vector2.ZERO.
	_apply_mode_layout()
	resized.connect(_on_panel_resized)
	set_process(false)


func configure(service: FormulaRenderService) -> void:
	_disconnect_service()
	_service = service
	if _service != null:
		_service.texture_ready.connect(_on_texture_ready)
		_service.render_failed.connect(_on_render_failed)
		_service.backend_status_changed.connect(_on_backend_status_changed)
	if visible:
		_refresh_previews()


func set_layout_rect_override(rect: Rect2) -> void:
	_layout_rect_override = rect
	_layout_rect_override_enabled = rect.size.x > 0.0 and rect.size.y > 0.0
	_apply_mode_layout()


func clear_layout_rect_override() -> void:
	_layout_rect_override = Rect2()
	_layout_rect_override_enabled = false
	_apply_mode_layout()


func open(spatial_mode: bool) -> void:
	_compact_mode = false
	_spatial_mode = spatial_mode
	_capture_and_release_incidental_focus()
	_prepare_open()


func open_compact() -> void:
	_compact_mode = true
	_spatial_mode = true
	_capture_and_release_incidental_focus()
	_prepare_open()


func _prepare_open() -> void:
	_layout_warmup.cancel()
	_active_entry_index = -1
	_keyboard_visible_index = -1
	_open_pending = true
	# A transparent-but-visible Control still participates in Container layout.
	# `visible = false` here was the reason the previous warmup never warmed: the
	# first real layout still happened only after the panel was revealed.
	visible = true
	move_to_front()
	modulate.a = 0.0
	scale = Vector2.ONE
	_spatial_scroll_navigation.set_enabled(false)
	set_process(false)
	_rebuild_filter()
	_stabilize_pending_open_layout()
	_layout_warmup.schedule(
		self,
		Callable(self, "_finish_pending_open"),
		ControlLayoutWarmup.DEFAULT_FRAME_COUNT,
		Callable(self, "_stabilize_pending_open_layout")
	)


func _stabilize_pending_open_layout() -> void:
	if not _open_pending or not visible:
		return
	_apply_mode_layout()
	ControlLayoutWarmup.refresh_layout_tree(self)
	_apply_mode_layout()


func _finish_pending_open() -> void:
	if not _open_pending or not visible:
		return
	_stabilize_pending_open_layout()
	_open_pending = false
	_present_motion()
	_spatial_scroll_navigation.set_enabled(_spatial_mode)
	_spatial_scroll_navigation.set_input_suspended(_spatial_input_suspended)
	set_process(_spatial_mode and not _spatial_input_suspended)
	call_deferred("_refresh_previews")


func toggle_compact() -> void:
	if is_open() and _compact_mode:
		close()
	else:
		open_compact()


func toggle(spatial_mode: bool) -> void:
	if is_open():
		if _spatial_mode == spatial_mode:
			close()
			return
		_spatial_mode = spatial_mode
		_apply_mode_layout()
		_spatial_scroll_navigation.set_enabled(spatial_mode)
		_spatial_scroll_navigation.set_input_suspended(_spatial_input_suspended)
		set_process(spatial_mode and not _spatial_input_suspended)
		_update_selection_style()
		return
	open(spatial_mode)


func toggle_mode() -> bool:
	if not visible:
		return false
	_spatial_mode = not _spatial_mode
	_apply_mode_layout()
	_spatial_scroll_navigation.set_enabled(_spatial_mode)
	_spatial_scroll_navigation.set_input_suspended(_spatial_input_suspended)
	set_process(_spatial_mode and not _spatial_input_suspended)
	_update_selection_style()
	return true


func close() -> void:
	if not visible and not _open_pending:
		return
	_layout_warmup.cancel()
	_open_pending = false
	visible = false
	modulate.a = 1.0
	scale = Vector2.ONE
	_spatial_scroll_navigation.set_enabled(false)
	set_process(false)
	_release_panel_focus()
	# The close signal lets a companion workspace restore its geometry first. This
	# matters on the narrow fallback where the previous focus owner is temporarily
	# hidden while the reference owns the readable foreground surface.
	closed.emit()
	_restore_previous_focus()


func is_open() -> bool:
	return visible or _open_pending


func is_spatial_mode() -> bool:
	return is_open() and _spatial_mode


func is_compact_mode() -> bool:
	return is_open() and _compact_mode


func set_spatial_input_suspended(suspended: bool) -> void:
	_spatial_input_suspended = suspended
	_spatial_scroll_navigation.set_input_suspended(suspended)
	set_process(visible and _spatial_mode and not suspended)


func get_active_entry_id() -> StringName:
	if _active_entry_index < 0 or _active_entry_index >= _entries.size():
		return &""
	if _active_entry_index >= _buttons.size() or not _buttons[_active_entry_index].visible:
		return &""
	return _entries[_active_entry_index].entry_id


func activate_current_entry() -> bool:
	var entry_id: StringName = get_active_entry_id()
	if entry_id.is_empty():
		return false
	entry_requested.emit(entry_id)
	return true


func focus_search() -> bool:
	if not visible or _search == null:
		return false
	_search.grab_focus()
	_search.caret_column = _search.text.length()
	return true


func handle_input(event: InputEvent) -> bool:
	if not visible or event is not InputEventKey:
		return false
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return false
	if key_event.keycode == KEY_ESCAPE:
		close()
		return true
	# Once the player explicitly focuses Search, its editing/navigation keys belong
	# to Search. Ctrl+Space remains the universal Pie escape hatch through AppRoot.
	if _search != null and _search.has_focus():
		return false
	if not _spatial_mode:
		return false
	match key_event.keycode:
		KEY_UP:
			_select_relative(-1)
			return true
		KEY_DOWN:
			_select_relative(1)
			return true
		KEY_PAGEUP:
			_select_relative(-4)
			return true
		KEY_PAGEDOWN:
			_select_relative(4)
			return true
		KEY_HOME:
			_select_visible(0)
			return true
		KEY_END:
			_select_visible(_visible_indices.size() - 1)
			return true
		KEY_ENTER, KEY_KP_ENTER:
			# Enter is a conventional explicit activation. Space is intentionally not
			# handled here: it opens the contextual Pie, where Insert/Close/Search are
			# separate semantic choices.
			return activate_current_entry()
	return false


func _apply_mode_layout() -> void:
	if _layout_rect_override_enabled:
		set_anchor(SIDE_LEFT, 0.0)
		set_anchor(SIDE_TOP, 0.0)
		set_anchor(SIDE_RIGHT, 0.0)
		set_anchor(SIDE_BOTTOM, 0.0)
		position = _layout_rect_override.position
		size = _layout_rect_override.size
		custom_minimum_size = Vector2.ZERO
	else:
		set_anchor(SIDE_LEFT, 0.0)
		set_anchor(SIDE_TOP, 0.0)
		set_anchor(SIDE_RIGHT, 0.34 if _compact_mode else (SPATIAL_RIGHT_ANCHOR if _spatial_mode else NORMAL_RIGHT_ANCHOR))
		set_anchor(SIDE_BOTTOM, 1.0)
		offset_left = 22.0 if _compact_mode else 16.0
		offset_top = 44.0 if _compact_mode else 80.0
		offset_right = -8.0
		offset_bottom = -44.0 if _compact_mode else -18.0
		custom_minimum_size = Vector2(380.0, 440.0) if _compact_mode else Vector2(480.0, 440.0)
	z_index = 490 if _compact_mode else 455
	if _hint != null:
		_hint.visible = not _compact_mode
	if _mode_hint != null:
		_mode_hint.text = NotLightL10n.text(
			"handwriting.reference_compact_hint" if _compact_mode else ("formula.reference.spatial_hint" if _spatial_mode else "formula.reference.motor_hint")
		)
	_apply_card_layout()


func _present_motion() -> void:
	modulate.a = 0.0
	scale = Vector2(0.992, 0.992)
	pivot_offset = size * 0.5
	var tween: Tween = create_tween()
	tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(self, "modulate:a", 1.0, 0.14)
	tween.parallel().tween_property(self, "scale", Vector2.ONE, 0.17)


func _apply_card_layout() -> void:
	var preview_width: float = PREVIEW_WIDTH
	var preview_height: float = PREVIEW_HEIGHT
	var card_height: float = CARD_HEIGHT
	if _compact_mode:
		var available_width: float = maxf(380.0, size.x if size.x > 1.0 else 430.0)
		preview_width = clampf(available_width * 0.39, COMPACT_PREVIEW_MIN_WIDTH, COMPACT_PREVIEW_MAX_WIDTH)
		preview_height = COMPACT_PREVIEW_HEIGHT
		card_height = COMPACT_CARD_HEIGHT
	for index: int in range(_buttons.size()):
		_buttons[index].custom_minimum_size = Vector2(0.0, card_height)
		if index < _preview_columns.size():
			_preview_columns[index].visible = true
		if index < _arrows.size():
			_arrows[index].visible = true
		if index < _preview_panels.size():
			_preview_panels[index].custom_minimum_size = Vector2(preview_width, preview_height)
		if index < _preview_rects.size():
			_preview_rects[index].custom_minimum_size = Vector2(maxf(120.0, preview_width - 14.0), maxf(56.0, preview_height - 10.0))


func _build_ui() -> void:
	var root: VBoxContainer = VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 9)
	add_child(root)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	root.add_child(header)
	var title: Label = Label.new()
	NotLightL10n.bind_text(title, "formula.reference.title")
	title.theme_type_variation = "TitleLabel"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_button: Button = Button.new()
	close_button.text = "×"
	close_button.theme_type_variation = "IconButton"
	close_button.custom_minimum_size = Vector2(38.0, 38.0)
	close_button.focus_mode = Control.FOCUS_NONE
	NotLightL10n.bind_tooltip(close_button, "common.close")
	close_button.pressed.connect(close)
	header.add_child(close_button)

	_hint = Label.new()
	NotLightL10n.bind_text(_hint, "formula.reference.hint")
	_hint.theme_type_variation = "BodyMutedLabel"
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_hint)

	_mode_hint = Label.new()
	_mode_hint.theme_type_variation = "CaptionStrongLabel"
	_mode_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mode_hint.add_theme_color_override("font_color", NotLightTheme.semantic_color("accent"))
	root.add_child(_mode_hint)

	_search = LineEdit.new()
	_search.custom_minimum_size = Vector2(0.0, 42.0)
	NotLightL10n.bind_placeholder_text(_search, "formula.reference.search")
	NotLightL10n.bind_tooltip(_search, "formula.reference.search_tooltip")
	_search.text_changed.connect(func(_value: String) -> void: _rebuild_filter())
	root.add_child(_search)

	var separator: HSeparator = HSeparator.new()
	root.add_child(separator)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	_scroll.follow_focus = false
	root.add_child(_scroll)
	var vertical_bar: VScrollBar = _scroll.get_v_scroll_bar()
	vertical_bar.value_changed.connect(_on_scroll_value_changed)

	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	_scroll.add_child(_list)

	_empty_label = Label.new()
	_empty_label.theme_type_variation = "BodyMutedLabel"
	_empty_label.text = NotLightL10n.text("formula.reference.empty")
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_label.custom_minimum_size = Vector2(0.0, 96.0)
	_empty_label.visible = false
	_list.add_child(_empty_label)

	_entries = LatexReferenceCatalog.entries()
	for index: int in range(_entries.size()):
		_build_entry_card(index, _entries[index])
	_rebuild_filter()


func _build_entry_card(index: int, entry: LatexReferenceEntry) -> void:
	var button: Button = Button.new()
	button.theme_type_variation = "GhostButton"
	button.custom_minimum_size = Vector2(0.0, CARD_HEIGHT)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Card activation is mouse-click explicit. Keeping cards out of keyboard focus
	# prevents Space from degrading into an accidental Button press.
	button.focus_mode = Control.FOCUS_NONE
	button.clip_contents = true
	button.tooltip_text = NotLightL10n.text("formula.reference.insert_tooltip", {"syntax": entry.syntax})
	button.pressed.connect(_request_entry.bind(entry.entry_id))
	button.mouse_entered.connect(_on_entry_hovered.bind(index))
	_list.add_child(button)
	_buttons.append(button)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 8)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(margin)

	var row: HBoxContainer = HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 9)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)

	var copy: VBoxContainer = VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.size_flags_vertical = Control.SIZE_EXPAND_FILL
	copy.add_theme_constant_override("separation", 5)
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(copy)

	var name_label: Label = Label.new()
	name_label.text = NotLightL10n.text(entry.label_key)
	name_label.theme_type_variation = "SectionLabel"
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.add_child(name_label)
	_title_labels.append(name_label)

	var syntax_caption: Label = Label.new()
	syntax_caption.text = NotLightL10n.text("formula.reference.syntax_caption")
	syntax_caption.theme_type_variation = "CaptionLabel"
	syntax_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.add_child(syntax_caption)

	var syntax_panel: PanelContainer = PanelContainer.new()
	syntax_panel.theme_type_variation = "SoftPanel"
	syntax_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	syntax_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	syntax_panel.custom_minimum_size = Vector2(0.0, 48.0)
	syntax_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.add_child(syntax_panel)
	var syntax_margin: MarginContainer = MarginContainer.new()
	syntax_margin.add_theme_constant_override("margin_left", 9)
	syntax_margin.add_theme_constant_override("margin_top", 6)
	syntax_margin.add_theme_constant_override("margin_right", 9)
	syntax_margin.add_theme_constant_override("margin_bottom", 6)
	syntax_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	syntax_panel.add_child(syntax_margin)
	var syntax_label: Label = Label.new()
	syntax_label.text = entry.syntax
	syntax_label.theme_type_variation = "BodyLabel"
	syntax_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	syntax_label.add_theme_font_size_override("font_size", SYNTAX_FONT_SIZE)
	syntax_label.add_theme_color_override("font_color", NotLightTheme.semantic_color("text"))
	syntax_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	syntax_margin.add_child(syntax_label)

	var arrow: Label = Label.new()
	arrow.text = "→"
	arrow.theme_type_variation = "SectionLabel"
	arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	arrow.add_theme_color_override("font_color", NotLightTheme.semantic_color("accent"))
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(arrow)
	_arrows.append(arrow)

	var preview_column: VBoxContainer = VBoxContainer.new()
	preview_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_column.add_theme_constant_override("separation", 3)
	preview_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(preview_column)
	_preview_columns.append(preview_column)
	var preview_caption: Label = Label.new()
	preview_caption.text = NotLightL10n.text("formula.reference.preview_caption")
	preview_caption.theme_type_variation = "CaptionLabel"
	preview_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_column.add_child(preview_caption)
	var preview_panel: PanelContainer = PanelContainer.new()
	preview_panel.theme_type_variation = "SoftPanel"
	preview_panel.custom_minimum_size = Vector2(PREVIEW_WIDTH, PREVIEW_HEIGHT)
	preview_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_column.add_child(preview_panel)
	_preview_panels.append(preview_panel)
	var preview_center: CenterContainer = CenterContainer.new()
	preview_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_panel.add_child(preview_center)
	var preview: TextureRect = TextureRect.new()
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.custom_minimum_size = Vector2(PREVIEW_WIDTH - 16.0, PREVIEW_HEIGHT - 12.0)
	preview.modulate = FormulaStore.DEFAULT_FOREGROUND
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_center.add_child(preview)
	_preview_rects.append(preview)
	var preview_status: Label = Label.new()
	preview_status.theme_type_variation = "CaptionLabel"
	preview_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	preview_status.visible = false
	preview_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_column.add_child(preview_status)
	_preview_status_labels.append(preview_status)
	_preview_cache_keys.append("")


func _process(delta: float) -> void:
	if not _spatial_mode or not visible or _scroll == null:
		return
	var mouse: Vector2 = get_viewport().get_mouse_position()
	var rect: Rect2 = _scroll.get_global_rect()
	if not rect.has_point(mouse):
		_spatial_scroll_navigation.sample(rect.get_center(), rect)
		return
	# Reuse the same center-deadzone motor primitive as spatial libraries/graphs.
	# The middle ~30% of the panel is calm; moving above/below it progressively
	# scrolls without forcing the pointer into an 80 px strip at the window edge.
	var displacement: Vector2 = _spatial_scroll_navigation.displacement(mouse, rect, delta)
	if not is_zero_approx(displacement.y):
		_scroll.scroll_vertical += int(round(displacement.y))


func _rebuild_filter() -> void:
	_visible_indices = PackedInt32Array()
	var query: String = _search.text.strip_edges().to_lower() if _search != null else ""
	for index: int in range(_entries.size()):
		var entry: LatexReferenceEntry = _entries[index]
		var haystack: String = "%s %s %s" % [entry.syntax, entry.preview_latex, NotLightL10n.text(entry.label_key)]
		var show: bool = query.is_empty() or haystack.to_lower().contains(query)
		_buttons[index].visible = show
		if show:
			_visible_indices.append(index)
	if _active_entry_index >= 0 and (_active_entry_index >= _buttons.size() or not _buttons[_active_entry_index].visible):
		_active_entry_index = -1
	_keyboard_visible_index = -1
	if _empty_label != null:
		_empty_label.visible = _visible_indices.is_empty()
	_update_selection_style()
	call_deferred("_refresh_previews")


func _select_relative(delta: int) -> void:
	if _visible_indices.is_empty():
		return
	if _keyboard_visible_index < 0:
		_select_visible(0 if delta >= 0 else _visible_indices.size() - 1)
		return
	_select_visible(_keyboard_visible_index + delta)


func _select_visible(index: int) -> void:
	if _visible_indices.is_empty():
		return
	_keyboard_visible_index = posmod(index, _visible_indices.size())
	_active_entry_index = int(_visible_indices[_keyboard_visible_index])
	_update_selection_style()
	if _scroll != null:
		_scroll.ensure_control_visible(_buttons[_active_entry_index])
	call_deferred("_refresh_previews")


func _on_entry_hovered(entry_index: int) -> void:
	if entry_index < 0 or entry_index >= _buttons.size() or not _buttons[entry_index].visible:
		return
	_active_entry_index = entry_index
	_keyboard_visible_index = _visible_position_for_entry(entry_index)
	_update_selection_style()


func _visible_position_for_entry(entry_index: int) -> int:
	for visible_index: int in range(_visible_indices.size()):
		if int(_visible_indices[visible_index]) == entry_index:
			return visible_index
	return -1


func _update_selection_style() -> void:
	for index: int in range(_buttons.size()):
		var selected: bool = index == _active_entry_index and _buttons[index].visible
		var title: Label = _title_labels[index]
		title.add_theme_color_override(
			"font_color",
			NotLightTheme.semantic_color("accent") if selected else NotLightTheme.semantic_color("text")
		)
		_buttons[index].self_modulate = Color(1.0, 1.0, 1.0, 1.0 if selected else 0.94)


func _request_entry(entry_id: StringName) -> void:
	entry_requested.emit(entry_id)


func _refresh_previews() -> void:
	if _service == null or not visible or _scroll == null:
		return
	for index: int in range(_entries.size()):
		if index >= _buttons.size() or not _buttons[index].visible:
			continue
		if not _is_card_near_viewport(_buttons[index]):
			continue
		_request_preview_for_index(index)


func _request_preview_for_index(index: int) -> void:
	if _service == null or index < 0 or index >= _entries.size() or index >= _preview_rects.size():
		return
	var entry: LatexReferenceEntry = _entries[index]
	var record: Dictionary = _preview_record(entry)
	var cache_key: String = _service.cache_key_for_record(record, PREVIEW_EXTENT)
	_preview_cache_keys[index] = cache_key
	var texture: Texture2D = _service.request_texture(record, PREVIEW_EXTENT)
	if texture != null:
		_set_preview_ready(index, texture)
		return
	_preview_rects[index].texture = null
	var status: Label = _preview_status_labels[index]
	status.visible = true
	status.tooltip_text = ""
	status.text = NotLightL10n.text("handwriting.preview_rendering") if _service.backend_available() else _service.backend_status_text()


func _preview_record(entry: LatexReferenceEntry) -> Dictionary:
	return {
		"source_latex": entry.preview_latex,
		"display_mode": FormulaStore.DISPLAY_BLOCK,
		"font_scale": 1.0,
		"foreground": FormulaStore.DEFAULT_FOREGROUND,
	}


func _is_card_near_viewport(button: Button) -> bool:
	if _scroll == null or button == null:
		return false
	var viewport_rect: Rect2 = _scroll.get_global_rect()
	if viewport_rect.size.x <= 1.0 or viewport_rect.size.y <= 1.0:
		return true
	return viewport_rect.grow(LAZY_PREVIEW_MARGIN).intersects(button.get_global_rect())


func _on_texture_ready(cache_key: String) -> void:
	if not visible or _service == null or cache_key.is_empty():
		return
	for index: int in range(_preview_cache_keys.size()):
		if _preview_cache_keys[index] != cache_key:
			continue
		var texture: Texture2D = _service.get_cached_texture(_preview_record(_entries[index]), PREVIEW_EXTENT)
		if texture != null:
			_set_preview_ready(index, texture)


func _on_render_failed(cache_key: String, message: String, detail: String) -> void:
	if not visible or cache_key.is_empty():
		return
	for index: int in range(_preview_cache_keys.size()):
		if _preview_cache_keys[index] != cache_key:
			continue
		_preview_rects[index].texture = null
		var status: Label = _preview_status_labels[index]
		status.visible = true
		status.text = message
		status.tooltip_text = detail.strip_edges()


func _on_backend_status_changed() -> void:
	if visible:
		call_deferred("_refresh_previews")


func _set_preview_ready(index: int, texture: Texture2D) -> void:
	if index < 0 or index >= _preview_rects.size() or texture == null:
		return
	_preview_rects[index].texture = texture
	var status: Label = _preview_status_labels[index]
	status.text = ""
	status.tooltip_text = ""
	status.visible = false


func _on_scroll_value_changed(_value: float) -> void:
	if visible:
		call_deferred("_refresh_previews")


func _on_panel_resized() -> void:
	pivot_offset = size * 0.5
	_apply_card_layout()
	if visible:
		call_deferred("_refresh_previews")


func _disconnect_service() -> void:
	if _service == null:
		return
	if _service.texture_ready.is_connected(_on_texture_ready):
		_service.texture_ready.disconnect(_on_texture_ready)
	if _service.render_failed.is_connected(_on_render_failed):
		_service.render_failed.disconnect(_on_render_failed)
	if _service.backend_status_changed.is_connected(_on_backend_status_changed):
		_service.backend_status_changed.disconnect(_on_backend_status_changed)


func _capture_and_release_incidental_focus() -> void:
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return
	var focused: Control = viewport.gui_get_focus_owner()
	_previous_focus = focused
	if focused != null and focused.is_inside_tree():
		focused.release_focus()


func _release_panel_focus() -> void:
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return
	var focused: Control = viewport.gui_get_focus_owner()
	if focused != null and focused.is_inside_tree() and is_ancestor_of(focused):
		focused.release_focus()


func _restore_previous_focus() -> void:
	if _previous_focus == null or not is_instance_valid(_previous_focus):
		_previous_focus = null
		return
	if _previous_focus.is_inside_tree() and _previous_focus.is_visible_in_tree():
		_previous_focus.grab_focus()
	_previous_focus = null
