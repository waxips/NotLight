# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightRichEditor
extends Control

signal source_accepted(source: String, dimensions: Dictionary)
var _visual_embed_editor: NotLightVisualEditor
var _source: TextEdit
var _preview: NotLightRichContentView
var _service: FormulaRenderService
var _library: AssetLibraryService
var _image_cache: ImageAssetCache
var _image_picker: HBoxContainer
var _image_query: LineEdit
var _image_options: OptionButton
var _image_job: String = ""
var _image_target: Vector2i
var _image_target_text: String
var _image_target_source: String
var _table: bool
var _status: Label
var _timer: Timer
var _row: SpinBox
var _column: SpinBox
var _cell: LineEdit
var _graph_cell_panel: HFlowContainer
var _graph_cell_expression: LineEdit
var _graph_cell_show_formula: CheckButton
var _table_controls: VBoxContainer
var _apply_button: Button
var _source_column: VBoxContainer
var _cell_dirty: bool = false
var _cell_guard: bool = false
var _active_cell: Vector2i = Vector2i.ZERO
var _widths: PackedFloat32Array = PackedFloat32Array()
var _heights: PackedFloat32Array = PackedFloat32Array()
var _width_input: SpinBox
var _height_input: SpinBox

var _shell: PanelContainer
var _warmup: ControlLayoutWarmup = ControlLayoutWarmup.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 900
	resized.connect(_fit_shell)
	hide()

func show_editor() -> void:
	modulate.a = 0.0
	show()
	_fit_shell()
	_warmup.schedule(self, _finish_show, ControlLayoutWarmup.DEFAULT_FRAME_COUNT, _stabilize_shell)

func _stabilize_shell() -> void:
	_fit_shell()
	ControlLayoutWarmup.refresh_layout_tree(_shell)
	_fit_shell()

func _finish_show() -> void:
	if visible:
		_fit_shell()
		modulate.a = 1.0
		if _table and is_instance_valid(_cell):
			_cell.grab_focus()
		elif is_instance_valid(_source):
			_source.grab_focus()

func _fit_shell() -> void:
	if _shell == null:
		return
	var target: Vector2 = Vector2(minf(1240.0, size.x * 0.94), minf(850.0, size.y * 0.94))
	_shell.size = target
	_shell.position = (size - _shell.size) * 0.5


func setup(value: String, table: bool, service: FormulaRenderService, state: Dictionary = {}, library: AssetLibraryService = null, cache: ImageAssetCache = null) -> void:
	_table = table
	_library = library
	_image_cache = cache
	if _library != null:
		_library.import_job_finished.connect(_on_image_imported)
		_library.import_job_failed.connect(_on_image_import_failed)
	var initial: NotLightRichContent = NotLightRichContent.from_source(value)
	if initial != null and table:
		initial.apply_dimensions(state)
		_widths = initial.column_widths
		_heights = initial.row_heights
	_service = service
	var title: String = NotLightL10n.text("rich.table" if table else "rich.document")
	_shell = PanelContainer.new()
	var shell: PanelContainer = _shell
	shell.theme_type_variation = &"SettingsModalPanel"
	# No embedded Window backdrop; only the themed rounded panel is drawn.
	add_child(shell)
	_fit_shell()
	var stack: VBoxContainer = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 9)
	shell.add_child(stack)
	var header: HBoxContainer = HBoxContainer.new()
	stack.add_child(header)
	var heading: Label = Label.new()
	heading.theme_type_variation = &"TitleLabel"
	heading.text = title
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header.add_child(heading)
	var close: Button = Button.new()
	close.theme_type_variation = &"IconButton"
	close.icon = preload("res://assets/icons/close.svg")
	NotLightL10n.bind_tooltip(close, "common.cancel")
	close.custom_minimum_size = Vector2(36, 36)
	close.pressed.connect(_dismiss)
	var body_scroll: ScrollContainer = ScrollContainer.new()
	body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(body_scroll)
	var body: VBoxContainer = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	body_scroll.add_child(body)
	var hint: Label = Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.theme_type_variation = &"CaptionLabel"
	hint.text = NotLightL10n.text("rich.table_hint" if table else "rich.editor_hint")
	body.add_child(hint)
	if table:
		_build_table_tools(body)
	else:
		var visual_tools: HFlowContainer = HFlowContainer.new()
		body.add_child(visual_tools)
		_button(visual_tools,"geometry.edit_graph",_edit_visual_embed.bind(NotLightVisualObjects.GRAPH_ID))
		_button(visual_tools,"geometry.edit_geometry",_edit_visual_embed.bind(NotLightVisualObjects.GEOMETRY_ID))
		_button(visual_tools,"timeline.edit",_edit_visual_embed.bind(NotLightVisualObjects.TIMELINE_ID))
		_button(visual_tools,"chart.edit",_edit_visual_embed.bind(NotLightVisualObjects.CHART_ID))
		_button(visual_tools,"geometry.paste_visual",_paste_visual_embed)
	var split: HSplitContainer = HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.custom_minimum_size.y = 160.0
	body.add_child(split)
	var left: VBoxContainer = VBoxContainer.new()
	_source_column = left
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(left)
	var source_label: Label = Label.new()
	source_label.text = NotLightL10n.text("rich.source")
	left.add_child(source_label)
	_source = TextEdit.new()
	_source.theme_type_variation = &"InspectorTextEdit"
	_source.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_source.custom_minimum_size = Vector2(120, 100)
	_source.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_source.text = value
	left.add_child(_source)
	var right: VBoxContainer = VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	var preview_label: Label = Label.new()
	preview_label.text = NotLightL10n.text("rich.preview")
	if table:
		preview_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right.add_child(preview_label)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(120, 100)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	right.add_child(scroll)
	_preview = NotLightRichContentView.new()
	_preview.configure_image_cache(_image_cache)
	_preview.interactive_cells = table
	if table:
		var center: CenterContainer = CenterContainer.new()
		center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		center.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.add_child(center)
		center.add_child(_preview)
	else:
		scroll.add_child(_preview)
	_preview.cell_selected.connect(_select_cell)
	_preview.dimension_requested.connect(_resize_from_preview)
	if table:
		left.hide()
		var toggle: Button = Button.new()
		NotLightL10n.bind_text(toggle, "rich.source")
		toggle.toggle_mode = true
		toggle.toggled.connect(func(on: bool) -> void:
			if not _cell_dirty or _set_cell():
				left.visible = on
			else:
				toggle.set_pressed_no_signal(false))
		header.add_child(toggle)
	header.add_child(close)
	var footer: HFlowContainer = HFlowContainer.new()
	stack.add_child(footer)
	_button(footer, "rich.copy_source", _copy_source)
	if table:
		_button(footer, "rich.import_csv", _import_csv)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.theme_type_variation = &"CaptionLabel"
	stack.add_child(_status)
	var actions: HBoxContainer = HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	stack.add_child(actions)
	_button(actions, "common.cancel", _dismiss)
	_apply_button = Button.new()
	_apply_button.theme_type_variation = &"PrimaryButton"
	NotLightL10n.bind_text(_apply_button, "rich.apply")
	_apply_button.pressed.connect(_accept)
	actions.add_child(_apply_button)
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.wait_time = 0.4
	add_child(_timer)
	_timer.timeout.connect(_refresh)
	_source.text_changed.connect(func() -> void:
		_apply_button.disabled = true
		_timer.start())
	_refresh()

func _button(parent: Control, key: String, callback: Callable) -> void:
	var button: Button = Button.new()
	NotLightL10n.bind_text(button, key)
	parent.add_child(button)
	button.pressed.connect(callback)

func _build_table_tools(parent: Control) -> void:
	_table_controls = VBoxContainer.new()
	parent.add_child(_table_controls)
	var row_tools: HFlowContainer = HFlowContainer.new()
	_table_controls.add_child(row_tools)
	var row_label: Label = Label.new()
	row_label.text = NotLightL10n.text("rich.row")
	row_tools.add_child(row_label)
	_row = SpinBox.new()
	_row.min_value = 1
	_row.max_value = 1
	row_tools.add_child(_row)
	var column_label: Label = Label.new()
	column_label.text = NotLightL10n.text("rich.column")
	row_tools.add_child(column_label)
	_column = SpinBox.new()
	_column.min_value = 1
	_column.max_value = 1
	row_tools.add_child(_column)
	_button(row_tools, "rich.add_row", _change_table.bind(true, true))
	_button(row_tools, "rich.add_column", _change_table.bind(false, true))
	_button(row_tools, "rich.remove_row", _change_table.bind(true, false))
	_button(row_tools, "rich.remove_column", _change_table.bind(false, false))
	var cell_tools: HFlowContainer = HFlowContainer.new()
	_table_controls.add_child(cell_tools)
	_cell = LineEdit.new()
	_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cell.placeholder_text = NotLightL10n.text("rich.cell")
	_cell.custom_minimum_size.x = 260.0
	cell_tools.add_child(_cell)
	_cell.gui_input.connect(_cell_key)
	_button(cell_tools, "rich.set_cell", _set_cell)
	_row.value_changed.connect(func(_value: float) -> void: _select_cell(int(_row.value) - 1, int(_column.value) - 1))
	_column.value_changed.connect(func(_value: float) -> void: _select_cell(int(_row.value) - 1, int(_column.value) - 1))
	_cell.text_changed.connect(func(_value: String) -> void: _cell_dirty = true)
	_cell.text_submitted.connect(func(_value: String) -> void: _set_cell())
	_button(cell_tools, "rich.as_math", _cell_math.bind(true))
	_button(cell_tools, "rich.as_text", _cell_math.bind(false))
	_button(cell_tools, "visual.cell_graph", _toggle_cell_graph)
	_button(cell_tools,"geometry.edit_geometry",_edit_visual_embed.bind(NotLightVisualObjects.GEOMETRY_ID))
	_button(cell_tools,"timeline.edit",_edit_visual_embed.bind(NotLightVisualObjects.TIMELINE_ID))
	_button(cell_tools,"timeline.remove",_remove_timeline_embed)
	_button(cell_tools,"chart.edit",_edit_visual_embed.bind(NotLightVisualObjects.CHART_ID))
	_button(cell_tools,"chart.remove",_remove_chart_embed)
	_button(cell_tools,"geometry.paste_visual",_paste_visual_embed)
	_button(cell_tools,"geometry.remove_geometry",_remove_geometry_embed)
	if _library != null:
		_button(cell_tools, "rich.image", _toggle_image_picker)
		_button(cell_tools, "rich.image_paste", _paste_cell_image)
		_button(cell_tools, "rich.image_remove", _remove_cell_images)
		_build_image_picker(_table_controls)
	_graph_cell_panel = HFlowContainer.new()
	_table_controls.add_child(_graph_cell_panel)
	_graph_cell_expression = LineEdit.new()
	_graph_cell_expression.custom_minimum_size.x = 240
	_graph_cell_expression.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_graph_cell_expression.max_length = 384
	_graph_cell_expression.placeholder_text = NotLightL10n.text("visual.graph_cell_hint")
	_graph_cell_panel.add_child(_graph_cell_expression)
	_graph_cell_expression.text_submitted.connect(_submit_cell_graph)
	_graph_cell_show_formula = CheckButton.new()
	NotLightL10n.bind_text(_graph_cell_show_formula, "visual.show_formula")
	_graph_cell_panel.add_child(_graph_cell_show_formula)
	_button(_graph_cell_panel, "visual.graph_cell_replace", _insert_cell_graph)
	_button(_graph_cell_panel, "visual.graph_cell_paste", _paste_cell_graph)
	_button(_graph_cell_panel, "visual.graph_cell_remove", _remove_cell_graph)
	_graph_cell_panel.hide()
	var sizes: HFlowContainer = HFlowContainer.new()
	_table_controls.add_child(sizes)
	_width_input = _dimension_control(sizes, "rich.column_width", true)
	_height_input = _dimension_control(sizes, "rich.row_height", false)

func _dimension_control(parent: Control, key: String, column: bool) -> SpinBox:
	var label: Label = Label.new()
	NotLightL10n.bind_text(label, key)
	parent.add_child(label)
	var spin: SpinBox = SpinBox.new()
	spin.min_value = 0
	spin.max_value = 1200
	spin.step = 10
	spin.custom_minimum_size.x = 100.0
	spin.suffix = "px"
	parent.add_child(spin)
	spin.value_changed.connect(func(value: float) -> void:
		if _cell_guard or _source == null:
			return
		if _cell_dirty and not _set_cell():
			return
		var index: int = _active_cell.x if column else _active_cell.y
		if column and index >= 0 and index < _widths.size():
			_widths[index] = maxf(40.0, value) if value > 0 else 0.0
		elif not column and index >= 0 and index < _heights.size():
			_heights[index] = maxf(40.0, value) if value > 0 else 0.0
		_refresh())
	return spin

func _resize_from_preview(row: int, column: int, value: float) -> void:
	if _cell_dirty and not _set_cell():
		return
	if column >= 0 and column < _widths.size():
		_widths[column] = clampf(value, 40.0, 1200.0)
	elif row >= 0 and row < _heights.size():
		_heights[row] = clampf(value, 40.0, 1200.0)
	_refresh()

func _current_table() -> NotLightRichContent.Block:
	if _source == null:
		return null
	var doc: NotLightRichContent = NotLightRichContent.from_source(_source.text)
	return doc.blocks[0] if doc != null and doc.is_table() else null

func _load_cell() -> void:
	var block: NotLightRichContent.Block = _current_table()
	if block == null:
		return
	var r: int = clampi(int(_row.value) - 1, 0, block.rows.size() - 1)
	var c: int = clampi(int(_column.value) - 1, 0, block.rows[0].size() - 1)
	if _graph_cell_panel != null: _graph_cell_panel.hide()
	_active_cell = Vector2i(c, r)
	_cell.text = block.rows[r][c]
	_cell_dirty = false
	_preview.select_cell(r, c)
	if _width_input != null and c < _widths.size():
		_width_input.set_value_no_signal(_widths[c])
	if _height_input != null and r < _heights.size():
		_height_input.set_value_no_signal(_heights[r])

func _select_cell(row: int, column: int) -> void:
	if _cell_guard or not _table or _source == null:
		return
	_cell_guard = true
	if _cell_dirty and not _set_cell():
		_row.set_value_no_signal(_active_cell.y + 1)
		_column.set_value_no_signal(_active_cell.x + 1)
		_cell_guard = false
		return
	_row.set_value_no_signal(row + 1)
	_column.set_value_no_signal(column + 1)
	_load_cell()
	_cell_guard = false
	_cell.grab_focus()
	_cell.select_all()

func _copy_source() -> void:
	if _table and _cell_dirty and not _set_cell():
		return
	ClipboardService.copy_text(_source.text)

func _cell_math(as_math: bool) -> void:
	var value: String = _cell.text.strip_edges()
	if value.is_empty() or not NotLightRichContent.asset_references(value).is_empty() or not _first_cell_graph(value).is_empty() or not _first_visual_piece(value,NotLightVisualObjects.GEOMETRY_ID).is_empty() or not _first_visual_piece(value,NotLightVisualObjects.CHART_ID).is_empty() or not _first_visual_piece(value,NotLightVisualObjects.TIMELINE_ID).is_empty():
		return
	if value.begins_with("`") and value.ends_with("`"):
		value = value.substr(1, value.length() - 2)
	elif value.begins_with("\\(") and value.ends_with("\\)"):
		value = value.substr(2, value.length() - 4)
	elif value.begins_with("$$") and value.ends_with("$$"):
		value = value.substr(2, value.length() - 4)
	elif value.begins_with("$") and value.ends_with("$"):
		value = value.trim_prefix("$").trim_suffix("$")
	_cell.text = "\\(" + value + "\\)" if as_math else "`" + value + "`"
	_cell_dirty = true
	_set_cell()

func _set_cell() -> bool:
	var block: NotLightRichContent.Block = _current_table()
	if block == null:
		return false
	var r: int = clampi(_active_cell.y, 0, block.rows.size() - 1)
	var c: int = clampi(_active_cell.x, 0, block.rows[0].size() - 1)
	var row: PackedStringArray = block.rows[r]
	row[c] = _cell.text
	block.rows[r] = row
	return _replace_table(block)

func _cell_key(event: InputEvent) -> void:
	if event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		if key.pressed and not key.echo and key.ctrl_pressed and key.keycode == KEY_V and _library != null and ClipboardService.has_image():
			_paste_cell_image()
			_cell.accept_event()
			return
		if key.pressed and not key.echo and key.keycode == KEY_TAB and not key.ctrl_pressed:
			var block: NotLightRichContent.Block = _current_table()
			if block != null:
				var columns: int = block.rows[0].size()
				var next: int = posmod(_active_cell.y * columns + _active_cell.x + (-1 if key.shift_pressed else 1), block.rows.size() * columns)
				_select_cell(floori(float(next) / columns), next % columns)
				_cell.accept_event()

func _change_table(row_axis: bool, add: bool) -> void:
	if _cell_dirty and not _set_cell():
		return
	var block: NotLightRichContent.Block = _current_table()
	if block == null:
		return
	var old_widths: PackedFloat32Array = _widths.duplicate()
	var old_heights: PackedFloat32Array = _heights.duplicate()
	if row_axis:
		if add:
			var row: PackedStringArray = PackedStringArray()
			row.resize(block.rows[0].size())
			var insertion: int = mini(int(_row.value), block.rows.size())
			block.rows.insert(insertion, row)
			_heights.insert(insertion, 0.0)
		elif block.rows.size() > 1:
			var removal: int = clampi(int(_row.value) - 1, 0, block.rows.size() - 1)
			block.rows.remove_at(removal)
			_heights.remove_at(removal)
	else:
		var col: int = clampi(int(_column.value) - 1, 0, block.rows[0].size() - 1)
		if not add and block.rows[0].size() <= 2:
			return
		for i: int in range(block.rows.size()):
			var row: PackedStringArray = block.rows[i]
			if add:
				row.insert(col + 1, "")
			else:
				row.remove_at(col)
			block.rows[i] = row
		if add:
			block.alignment.insert(col + 1, -1)
			_widths.insert(col + 1, 0.0)
		else:
			block.alignment.remove_at(col)
			_widths.remove_at(col)
	if not _replace_table(block):
		_widths = old_widths
		_heights = old_heights

func _replace_table(block: NotLightRichContent.Block) -> bool:
	var value: String = NotLightRichContent.markdown_table(block.rows, block.alignment)
	var parsed: NotLightRichContent = NotLightRichContent.from_source(value)
	if parsed == null or not parsed.is_table():
		_status.text = NotLightL10n.text("rich.invalid")
		return false
	_cell_dirty = false
	_source.text = value
	_refresh()
	return true

func _import_csv() -> void:
	if _cell_dirty and not _set_cell():
		return
	var value: String = NotLightRichClipboard._delimited(ClipboardService.read_text(), ",")
	if value.is_empty() or value.length() > NotLightRichContent.MAX_SOURCE:
		_status.text = NotLightL10n.text("rich.invalid")
		return
	_source.text = value
	_widths.clear()
	_heights.clear()
	_refresh()

func _refresh() -> void:
	var doc: NotLightRichContent = NotLightRichContent.from_source(_source.text)
	var valid: bool = doc != null and (not _table or doc.is_table()) and NotLightRichContent.asset_references(_source.text).size() <= ModuleStore.MAX_ASSET_REFS
	_apply_button.disabled = not valid or not _image_job.is_empty()
	_status.text = NotLightL10n.text("rich.ready" if valid else "rich.invalid")
	if not valid:
		return
	if _table:
		_widths = NotLightRichContent.dimensions(_widths, doc.blocks[0].rows[0].size(), 1200.0)
		_heights = NotLightRichContent.dimensions(_heights, doc.blocks[0].rows.size(), 1200.0)
		doc.column_widths = _widths
		doc.row_heights = _heights
	_preview.configure(doc, _service, _table)
	if _table:
		var previous_guard: bool = _cell_guard
		_cell_guard = true
		_row.max_value = doc.blocks[0].rows.size()
		_column.max_value = doc.blocks[0].rows[0].size()
		if not _cell_dirty:
			_load_cell()
		_cell_guard = previous_guard

func _accept() -> void:
	if not _image_job.is_empty():
		return
	if _table and _cell_dirty and not _set_cell():
		return
	var doc: NotLightRichContent = NotLightRichContent.from_source(_source.text)
	if doc == null or (_table and not doc.is_table()) or NotLightRichContent.asset_references(doc.source).size() > ModuleStore.MAX_ASSET_REFS:
		return
	source_accepted.emit(doc.source, NotLightRichContent.state_for(doc.source, _widths, _heights))
	_warmup.cancel()
	hide()
	queue_free()

func _dismiss() -> void:
	_warmup.cancel()
	hide()
	queue_free()

func _unhandled_key_input(event: InputEvent) -> void:
	if is_instance_valid(_visual_embed_editor): return
	if event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		if key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
			_dismiss()
			get_viewport().set_input_as_handled()


func _build_image_picker(parent: Control) -> void:
	_image_picker = HBoxContainer.new()
	parent.add_child(_image_picker)
	_image_query = LineEdit.new()
	_image_query.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_image_query.placeholder_text = NotLightL10n.text("rich.image_search")
	_image_query.clear_button_enabled = true
	_image_picker.add_child(_image_query)
	_image_options = OptionButton.new()
	_image_options.fit_to_longest_item = false
	_image_options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_image_options.custom_minimum_size.x = 130.0
	_image_picker.add_child(_image_options)
	_button(_image_picker, "rich.image_insert", _insert_selected_image)
	_image_query.text_changed.connect(_refresh_image_options)
	_image_picker.hide()

func _toggle_image_picker() -> void:
	if _image_picker == null:
		return
	_image_picker.visible = not _image_picker.visible
	if _image_picker.visible:
		_refresh_image_options(_image_query.text)
		_image_query.grab_focus()

func _refresh_image_options(query: String) -> void:
	if _library == null:
		return
	_image_options.clear()
	var page: Dictionary = _library.query_assets(query, AssetKinds.IMAGE, AssetLibraryService.FOLDER_ANY, AssetLibraryService.USAGE_ALL, 0, 60)
	var records: Array = page.get("records", []) as Array
	for raw: Variant in records:
		if raw is Dictionary:
			var record: Dictionary = raw as Dictionary
			_image_options.add_item(str(record.get("display_name", record.get("id", ""))))
			_image_options.set_item_metadata(_image_options.item_count - 1, str(record.get("id", "")))
	if _image_options.item_count > 0:
		_image_options.select(0)

func _insert_selected_image() -> void:
	if _image_options.selected < 0 or _image_options.item_count == 0:
		return
	_insert_cell_image(str(_image_options.get_item_metadata(_image_options.selected)))

func _insert_cell_image(id: String) -> void:
	if _library == null or int(_library.get_asset(id).get("kind", AssetKinds.OTHER)) != AssetKinds.IMAGE:
		return
	var token: String = NotLightRichContent.image_token(id)
	if token.is_empty():
		return
	# Images are mixed with existing text rather than replacing it implicitly.
	_cell.text = (_cell.text + " " + token).strip_edges()
	_cell_dirty = true
	_set_cell()

func _remove_cell_images() -> void:
	var value: String = ""
	for piece: Dictionary in NotLightRichMarkup.segments(_cell.text):
		if piece["kind"] != &"image":
			value += str(piece.get("raw", piece["content"]))
	_cell.text = value.strip_edges()
	_cell_dirty = true
	_set_cell()

func _paste_cell_image() -> void:
	if _library == null or not _image_job.is_empty():
		return
	var image: Image = ClipboardService.read_image()
	if image == null or image.is_empty():
		_status.text = NotLightL10n.text("rich.image_empty")
		return
	_image_target = _active_cell
	_image_target_text = _cell.text
	_image_target_source = _source.text
	_image_job = _library.import_image(image)
	if _image_job.is_empty():
		_status.text = NotLightL10n.text("rich.invalid")
		return
	_apply_button.disabled = true
	_status.text = NotLightL10n.text("spaces.media_pending")

func _on_image_imported(job: String, id: String, _duplicate: bool) -> void:
	if job != _image_job or job.is_empty():
		return
	_image_job = ""
	if _active_cell == _image_target and _cell.text == _image_target_text and _source.text == _image_target_source:
		_insert_cell_image(id)
		_refresh()
	else:
		_refresh()
		_status.text = NotLightL10n.text("rich.image_imported")

func _on_image_import_failed(job: String, _path: String, message: String) -> void:
	if job != _image_job or job.is_empty():
		return
	_image_job = ""
	_refresh()
	_status.text = message

func _first_cell_graph(value: String) -> Dictionary:
	for piece: Dictionary in NotLightRichMarkup.segments(value):
		if piece["kind"] == &"graph": return piece
	return {}

func _cell_expression(value: String) -> String:
	var pieces: Array[Dictionary] = NotLightRichMarkup.segments(value)
	if pieces.size() == 1 and pieces[0]["kind"] == &"formula": return str(pieces[0]["content"])
	return value.strip_edges()

func _toggle_cell_graph() -> void:
	if _graph_cell_panel.visible:
		_graph_cell_panel.hide()
		return
	var piece: Dictionary = _first_cell_graph(_cell.text)
	var state: Dictionary = NotLightVisualObjects.graph_from_token(str(piece.get("content", "")), true)
	var expression: String = str(state.get("expression", _cell_expression(_cell.text)))
	var graph: NotLightFunctionGraph = NotLightFunctionGraph.new()
	_graph_cell_expression.text = expression if graph.compile(expression) else ""
	_graph_cell_show_formula.button_pressed = bool(state.get("show_formula", false))
	_graph_cell_panel.show()
	_graph_cell_expression.grab_focus()
	_graph_cell_expression.select_all()

func _submit_cell_graph(_value: String) -> void:
	_insert_cell_graph()

func _insert_cell_graph() -> void:
	var expression: String = _cell_expression(_graph_cell_expression.text)
	var graph: NotLightFunctionGraph = NotLightFunctionGraph.new()
	if not graph.compile(expression):
		_status.text = NotLightL10n.text("visual.graph_invalid")
		return
	var piece: Dictionary = _first_cell_graph(_cell.text)
	var state: Dictionary = NotLightVisualObjects.graph_from_token(str(piece.get("content", "")), true)
	if state.is_empty(): state = NotLightVisualObjects.default_graph()
	state["expression"] = expression
	state["show_formula"] = _graph_cell_show_formula.button_pressed
	var token: String = NotLightVisualObjects.graph_token(state)
	if not token.is_empty(): _write_cell_graph(token, expression)

func _paste_cell_graph() -> void:
	var token: String = ClipboardService.read_text().strip_edges()
	var piece: Dictionary = _first_cell_graph(token)
	var state: Dictionary = NotLightVisualObjects.graph_from_token(str(piece.get("content", "")), true)
	var graph: NotLightFunctionGraph = NotLightFunctionGraph.new()
	if state.is_empty() or str(piece.get("raw", "")) != token or not graph.compile(str(state.get("expression", ""))):
		_status.text = NotLightL10n.text("visual.graph_invalid")
		return
	state["show_formula"] = _graph_cell_show_formula.button_pressed
	_write_cell_graph(NotLightVisualObjects.graph_token(state), str(state["expression"]))

func _remove_cell_graph() -> void:
	if not _first_cell_graph(_cell.text).is_empty(): _write_cell_graph("", "")

func _write_cell_graph(token: String, expression: String) -> void:
	var original: String = _cell.text
	var piece: Dictionary = _first_cell_graph(original)
	if not piece.is_empty():
		var raw: String = str(piece["raw"])
		var offset: int = original.find(raw)
		_cell.text = (original.substr(0, offset) + token + original.substr(offset + raw.length())).strip_edges()
	elif original.strip_edges().is_empty() or _cell_expression(original) == expression:
		_cell.text = token
	else:
		_cell.text = original.strip_edges() + " " + token
	_cell_dirty = true
	if not _set_cell():
		_cell.text = original
		_cell_dirty = true


# Self-contained embeds reuse the exact same native editor as board objects.
func _first_visual_piece(value: String, module_id: String) -> Dictionary:
	var kind: StringName = &"geometry" if module_id == NotLightVisualObjects.GEOMETRY_ID else (&"timeline" if module_id == NotLightVisualObjects.TIMELINE_ID else (&"chart" if module_id == NotLightVisualObjects.CHART_ID else &"graph"))
	for piece: Dictionary in NotLightRichMarkup.segments(value):
		if piece["kind"] == kind: return piece
	return {}

func _embed_state(piece: Dictionary, module_id: String) -> Dictionary:
	var hex: String = str(piece.get("content", ""))
	if module_id == NotLightVisualObjects.TIMELINE_ID: return NotLightTimelineModel.from_token(hex)
	if module_id == NotLightVisualObjects.CHART_ID: return NotLightChartModel.from_token(hex)
	return NotLightGeometryModel.from_token(hex) if module_id == NotLightVisualObjects.GEOMETRY_ID else NotLightVisualObjects.graph_from_token(hex,_table)

func _edit_visual_embed(module_id: String) -> void:
	if is_instance_valid(_visual_embed_editor): return
	if _table and _cell_dirty and not _set_cell(): return
	var value: String = _cell.text if _table else _source.get_selected_text()
	var caret: Vector2i = Vector2i(_source.get_caret_column(),_source.get_caret_line())
	var selection_start: Vector2i = Vector2i(_source.get_selection_from_column(0),_source.get_selection_from_line(0)) if _source.has_selection(0) else caret
	var selection_end: Vector2i = Vector2i(_source.get_selection_to_column(0),_source.get_selection_to_line(0)) if _source.has_selection(0) else caret
	var piece: Dictionary = _first_visual_piece(value,module_id)
	if not _table and str(piece.get("raw", "")) != value: piece = {}
	var state: Dictionary = _embed_state(piece,module_id)
	if state.is_empty():
		state = NotLightGeometryModel.empty() if module_id == NotLightVisualObjects.GEOMETRY_ID else (NotLightChartModel.example() if module_id == NotLightVisualObjects.CHART_ID else (NotLightTimelineModel.example() if module_id == NotLightVisualObjects.TIMELINE_ID else NotLightVisualObjects.default_graph()))
	_visual_embed_editor = NotLightVisualEditor.new()
	_visual_embed_editor.theme = theme
	add_child(_visual_embed_editor)
	_visual_embed_editor.setup(module_id,state,_service)
	_visual_embed_editor.accepted.connect(func(updated: Dictionary) -> void:
		var token: String = NotLightGeometryModel.token(updated) if module_id == NotLightVisualObjects.GEOMETRY_ID else (NotLightTimelineModel.token(updated) if module_id == NotLightVisualObjects.TIMELINE_ID else (NotLightChartModel.token(updated) if module_id == NotLightVisualObjects.CHART_ID else NotLightVisualObjects.graph_token(updated)))
		if token.is_empty():
			_status.text = NotLightL10n.text("rich.invalid")
			return
		if not _table:
			_source.set_caret_line(caret.y)
			_source.set_caret_column(caret.x)
			if selection_start != selection_end: _source.select(selection_start.y,selection_start.x,selection_end.y,selection_end.x)
		_write_visual_embed(token,module_id))
	_visual_embed_editor.tree_exited.connect(func() -> void:
		_visual_embed_editor = null
		if is_instance_valid(_shell): _shell.show())
	_shell.hide()
	_visual_embed_editor.show_editor()

func _paste_visual_embed() -> void:
	if _table and _cell_dirty and not _set_cell(): return
	var token: String = ClipboardService.read_text().strip_edges()
	var module_id: String = NotLightVisualObjects.GEOMETRY_ID if token.begins_with("![geometry]") else (NotLightVisualObjects.TIMELINE_ID if token.begins_with("![timeline]") else (NotLightVisualObjects.CHART_ID if token.begins_with("![chart]") else NotLightVisualObjects.GRAPH_ID))
	var native: Dictionary = NotLightVisualObjects.clipboard_object(token)
	if native.get("module_id", "") == NotLightVisualObjects.TIMELINE_ID:
		module_id=NotLightVisualObjects.TIMELINE_ID
		token=NotLightTimelineModel.token(native["state"])
	if native.get("module_id", "") == NotLightVisualObjects.CHART_ID:
		module_id = NotLightVisualObjects.CHART_ID
		token = NotLightChartModel.token(native["state"])
	var piece: Dictionary = _first_visual_piece(token,module_id)
	var state: Dictionary = _embed_state(piece,module_id)
	if str(piece.get("raw", "")) != token or state.is_empty():
		_status.text = NotLightL10n.text("geometry.invalid")
		return
	if module_id == NotLightVisualObjects.GRAPH_ID:
		var graph: NotLightFunctionGraph = NotLightFunctionGraph.new()
		if not graph.compile(str(state.get("expression", ""))):
			_status.text = NotLightL10n.text("visual.graph_invalid")
			return
	_write_visual_embed(token,module_id)

func _remove_timeline_embed() -> void:
	if not _first_visual_piece(_cell.text,NotLightVisualObjects.TIMELINE_ID).is_empty():
		_write_visual_embed("",NotLightVisualObjects.TIMELINE_ID)

func _remove_chart_embed() -> void:
	if not _first_visual_piece(_cell.text,NotLightVisualObjects.CHART_ID).is_empty():
		_write_visual_embed("",NotLightVisualObjects.CHART_ID)

func _remove_geometry_embed() -> void:
	if not _first_visual_piece(_cell.text,NotLightVisualObjects.GEOMETRY_ID).is_empty():
		_write_visual_embed("",NotLightVisualObjects.GEOMETRY_ID)

func _write_visual_embed(token: String,module_id: String) -> void:
	if _table:
		var original: String = _cell.text
		var piece: Dictionary = _first_visual_piece(original,module_id)
		var raw: String = str(piece.get("raw", ""))
		if not raw.is_empty():
			var offset: int = original.find(raw)
			_cell.text = (original.substr(0,offset)+token+original.substr(offset+raw.length())).strip_edges()
		else: _cell.text = (original+" "+token).strip_edges()
		_cell_dirty = true
		if not _set_cell():
			_cell.text = original
			_cell_dirty = true
	else:
		var selection: String = _source.get_selected_text()
		var replacing: bool = not selection.is_empty() and str(_first_visual_piece(selection,module_id).get("raw", "")) == selection
		var insertion: String = token if replacing else "\n\n"+token+"\n\n"
		var next_length: int = _source.text.length()+insertion.length()-(selection.length() if replacing else 0)
		if next_length > NotLightRichContent.MAX_SOURCE:
			_status.text = NotLightL10n.text("rich.invalid")
			return
		if not replacing: _source.deselect()
		_source.insert_text_at_caret(insertion)
		_refresh()
