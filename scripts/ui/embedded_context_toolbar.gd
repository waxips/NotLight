# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightEmbeddedContextToolbar
extends PanelContainer

# One transient selection surface, outside the local SubViewport. Commands
# always target the local runtime, never the owning board's selection.
signal edit_requested(id: int)
signal play_requested(id: int)
var _runtime: BoardRuntime
var _view: NativeBoardView
var _row: HBoxContainer
var _visual: NotLightVisualContextTools
var _queued: bool = false
var _built_ids: PackedInt64Array = PackedInt64Array()
var _selection_anchor: Rect2 = Rect2()
var _anchor_visible: bool = false
var _scroll: ScrollContainer

func configure(runtime: BoardRuntime, view: NativeBoardView) -> void:
	_runtime = runtime
	_view = view
	theme_type_variation = &"ContextToolbarPanel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	var scroll: ScrollContainer = ScrollContainer.new()
	_scroll = scroll
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = 48.0
	add_child(scroll)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 4)
	_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	scroll.add_child(_row)
	_visual = NotLightVisualContextTools.new()
	_row.add_child(_visual)
	_visual.configure(_view)
	_runtime.selection.selection_changed.connect(_selection_changed)
	hide()
	refresh()

func _selection_changed(_ids: PackedInt64Array, _primary: int) -> void:
	refresh()

func refresh() -> void:
	if _queued or not is_inside_tree():
		return
	_queued = true
	call_deferred("_rebuild")

func _rebuild() -> void:
	if not _queued:
		return
	_queued = false
	if not is_instance_valid(_view) or _runtime == null:
		return
	_visual.close_popup()
	_visual.set_target(0, "")
	for child: Node in _row.get_children():
		if child != _visual:
			_row.remove_child(child)
			child.queue_free()
	var ids: PackedInt64Array = _runtime.selection.get_selected_ids()
	_built_ids = ids.duplicate()
	if ids.is_empty() or _runtime.tools.active_tool_id != BoardToolController.TOOL_SELECT:
		hide()
		return
	var grouped: bool = _runtime.groups.selected_group(ids) > 0
	if ids.size() > 1:
		_caption(NotLightL10n.text("spaces.group_type" if grouped else "spaces.selection") + " · %d" % ids.size())
		_button("spaces.ungroup" if grouped else "spaces.group", _change_group.bind(1 if grouped else 0))
		if not grouped:
			var align_menu: MenuButton = MenuButton.new()
			align_menu.icon = preload("res://assets/icons/spatial_alignment.svg")
			align_menu.theme_type_variation = &"IconButton"
			NotLightL10n.bind_tooltip(align_menu, "alignment.menu")
			align_menu.get_popup().about_to_popup.connect(func() -> void: NotLightSpatialAlignmentMenu.populate_menu(align_menu, BoardSpatialAlignment.units(_runtime, _built_ids).size()))
			align_menu.get_popup().id_pressed.connect(_align_selected)
			_row.add_child(align_menu)
			NotLightSpatialAlignmentMenu.populate_menu(align_menu, 2)
			NotLightTheme.style_borderless_window(align_menu.get_popup())
	else:
		var id: int = ids[0]
		if not _runtime.model.contains(id):
			hide()
			return
		var kind: StringName = _runtime.model.get_entity_type(id)
		var locked: bool = _runtime.model.transforms.is_locked(id)
		match kind:
			BoardEntityTypes.TEXT:
				_caption(NotLightL10n.text("runtime.ui.text_context_toolbar.7dcceeb6cd"))
				if not locked:
					_text_controls(id)
			BoardEntityTypes.STROKE:
				var style: int = _runtime.model.strokes.get_style_id(id)
				_caption(NotLightL10n.text(["drawing.style.pen", "drawing.style.highlighter", "drawing.style.pencil", "drawing.style.spray"][clampi(style, 0, 3)]))
				if not locked:
					_stroke_controls(id, style)
			BoardEntityTypes.FORMULA:
				_caption(NotLightL10n.text("formula.context.title"))
				if not locked:
					_button("formula.context.edit", _request_edit.bind(id), preload("res://assets/icons/edit.svg"))
					_color("formula.editor.color", _runtime.model.formulas.get_foreground(id), _formula_color.bind(id))
				_button("formula.context.copy", _copy_formula.bind(id), preload("res://assets/icons/formula.svg"))
			BoardEntityTypes.MODULE:
				var module_id: String = _runtime.model.modules.get_module_id(id)
				var key: String = NotLightVisualObjects.title_key(module_id) if NotLightVisualObjects.is_visual(module_id) else ("rich.table" if module_id == NotLightRichContent.TABLE_ID else "rich.document")
				_caption(NotLightL10n.text(key))
				if not locked:
					if module_id != NotLightVisualObjects.SHAPE_ID:
						_button("rich.edit", _request_edit.bind(id), preload("res://assets/icons/edit.svg"))
					_visual.set_target(id, module_id)
			BoardEntityTypes.PDF:
				_caption(NotLightL10n.text("library.kind.pdf"))
				_button("spaces.pdf_previous", _step_pdf.bind(id, -1), preload("res://assets/icons/arrow_left.svg")).disabled = locked
				_caption("%d / %d" % [_runtime.model.pdfs.get_page_index(id) + 1, _runtime.model.pdfs.get_page_count(id)])
				_button("spaces.pdf_next", _step_pdf.bind(id, 1), preload("res://assets/icons/arrow_right.svg")).disabled = locked
			BoardEntityTypes.IMAGE:
				_caption(NotLightL10n.text("board.asset.image"))
			BoardEntityTypes.VIDEO, BoardEntityTypes.AUDIO:
				_caption(NotLightL10n.text("board.asset.video" if kind == BoardEntityTypes.VIDEO else "board.asset.audio"))
				_button("board.media.open_player", _request_play.bind(id), preload("res://assets/icons/feed_play.svg"))
			BoardEntityTypes.CONNECTOR:
				_caption(NotLightL10n.text("runtime.ui.connector_context_toolbar.78fc844e34"))
				if not locked:
					_connector_controls(id)
			_:
				_caption(NotLightL10n.text("spaces.selection"))
		if _runtime.groups.group_of(id) > 0:
			_button("spaces.detach", _change_group.bind(2))
	# Place shared visual controls after the title/edit action and before common actions.
	_row.move_child(_visual, _row.get_child_count() - 1)
	_button("common.duplicate", _duplicate, preload("res://assets/icons/copy.svg"))
	_button("common.delete", _delete, preload("res://assets/icons/trash.svg"))
	reposition()
	reposition.call_deferred()

func _caption(value: String) -> void:
	var label: Label = Label.new()
	label.theme_type_variation = &"CaptionStrongLabel"
	label.text = value
	_row.add_child(label)

func _button(key: String, callback: Callable, icon: Texture2D = null) -> Button:
	var button: Button = Button.new()
	button.focus_mode = Control.FOCUS_NONE
	if icon == null:
		NotLightL10n.bind_text(button, key)
	else:
		button.icon = icon
		button.theme_type_variation = &"IconButton"
		NotLightL10n.bind_tooltip(button, key)
	button.pressed.connect(callback)
	_row.add_child(button)
	return button

func _menu(key: String, value: String, labels: PackedStringArray, callback: Callable) -> void:
	var button: MenuButton = MenuButton.new()
	button.text = value
	button.focus_mode = Control.FOCUS_NONE
	NotLightL10n.bind_tooltip(button, key)
	_row.add_child(button)
	var popup: PopupMenu = button.get_popup()
	for index: int in range(labels.size()):
		popup.add_item(labels[index], index)
	popup.id_pressed.connect(callback)

func _color(key: String, initial: Color, callback: Callable, alpha: bool = false) -> void:
	var button: ColorPickerButton = ColorPickerButton.new()
	button.color = initial
	button.custom_minimum_size = Vector2(38, 34)
	button.focus_mode = Control.FOCUS_NONE
	var description: String = NotLightL10n.text(key)
	button.tooltip_text = description % initial.to_html(false).to_upper() if description.contains("%s") else description
	_row.add_child(button)
	NotLightColorPickerStyle.configure_button_popup(button, get_viewport_rect().size.y, alpha)
	NotLightTheme.style_borderless_window(button.get_popup())
	# Apply once on popup close; do not make a command per movement of the picker.
	button.popup_closed.connect(func() -> void:
		if is_instance_valid(button) and button.color != initial:
			callback.call(button.color))

func open_shape_label(id: int) -> void:
	if _queued:
		_rebuild()
	if _can_edit(id) and _runtime.model.modules.get_module_id(id) == NotLightVisualObjects.SHAPE_ID:
		_visual.set_target(id, NotLightVisualObjects.SHAPE_ID)
		_visual.open_shape_label()

func has_open_popup() -> bool:
	return _has_visible_window(self)

func _has_visible_window(node: Node) -> bool:
	for child: Node in node.get_children(true):
		if child is Window and (child as Window).visible:
			return true
		if _has_visible_window(child):
			return true
	return false

func _same_selection() -> bool:
	return _runtime.selection.get_selected_ids() == _built_ids

func _can_edit(id: int) -> bool:
	return _same_selection() and _built_ids.size() == 1 and _built_ids[0] == id and _runtime.model.contains(id) and not _runtime.model.transforms.is_locked(id)

func _request_edit(id: int) -> void:
	if _can_edit(id):
		edit_requested.emit(id)

func _request_play(id: int) -> void:
	if _same_selection() and _runtime.model.contains(id):
		play_requested.emit(id)

func _duplicate() -> void:
	if _same_selection():
		_view.duplicate_selection()
		refresh()

func _delete() -> void:
	if _same_selection():
		_view.delete_selection()
		refresh()

func _change_group(mode: int) -> void:
	if _same_selection():
		_view.commit_active_editor()
		_runtime.commands.execute(ChangeBoardGroupCommand.new(_built_ids, mode), _runtime)
		refresh()

func _step_pdf(id: int, delta: int) -> void:
	if _can_edit(id):
		_view.set_pdf_page(id, _runtime.model.pdfs.get_page_index(id) + delta)
		refresh()

func _copy_formula(id: int) -> void:
	if _same_selection() and _runtime.model.formulas.contains(id):
		DisplayServer.clipboard_set(_runtime.model.formulas.get_source(id))

func _formula_color(color: Color, id: int) -> void:
	if not _can_edit(id): return
	var before: Dictionary = _runtime.model.formulas.get_record(id)
	var after: Dictionary = before.duplicate(true)
	after["foreground"] = Color(color.r, color.g, color.b, 1.0).to_html(true)
	if before != after:
		_runtime.commands.execute(UpdateFormulaCommand.new(id, before, after), _runtime)
	refresh()

func _stroke_controls(id: int, style: int) -> void:
	var width: float = _runtime.model.strokes.get_effective_width(id, _runtime.model.get_entity_bounds(id))
	var choices: Array[float] = [1.0, 2.0, 3.0, 4.0, 6.0, 8.0, 12.0, 16.0, 24.0, 32.0, 40.0]
	var widths: Array[float] = []
	var labels: PackedStringArray = PackedStringArray()
	for item: float in choices:
		if item <= StrokeStore.editor_max_width_for_style(style):
			widths.append(item)
			labels.append(NotLightL10n.text("ui.format.width_px") % item)
	_menu("drawing.width", NotLightL10n.text("ui.format.width_px") % width, labels, func(index: int) -> void: _change_stroke(id, "width", widths[index]))
	_color("drawing.color_label", _runtime.model.strokes.get_color(id), func(value: Color) -> void: _change_stroke(id, "color", value))
	if style == StrokeStore.STYLE_SPRAY:
		var spreads: Array[float] = [StrokeStore.MIN_SPRAY_SPREAD, 0.75, 1.0, 1.25, 1.5, StrokeStore.MAX_SPRAY_SPREAD]
		var spread_labels: PackedStringArray = PackedStringArray()
		for item: float in spreads:
			spread_labels.append(NotLightL10n.text("ui.format.stroke_spread") % item)
		_menu("drawing.spray.spread", NotLightL10n.text("ui.format.stroke_spread") % _runtime.model.strokes.get_spray_spread(id), spread_labels, func(index: int) -> void: _change_stroke(id, "spread", spreads[index]))

func _change_stroke(id: int, property: String, value: Variant) -> void:
	if not _can_edit(id): return
	var width: float = _runtime.model.strokes.get_effective_width(id, _runtime.model.get_entity_bounds(id))
	var color: Color = _runtime.model.strokes.get_color(id)
	var spread: float = _runtime.model.strokes.get_spray_spread(id)
	var command: UpdateStrokeStyleCommand = UpdateStrokeStyleCommand.new(_runtime, id, _runtime.model.strokes.get_style_id(id), value as Color if property == "color" else color, float(value) if property == "width" else width, float(value) if property == "spread" else spread)
	_runtime.commands.execute(command, _runtime)
	refresh()

func _text_controls(id: int) -> void:
	var record: Dictionary = _runtime.model.text_blocks.get_record(id)
	_button("runtime.ui.text_context_toolbar.18dee16e21", _request_edit.bind(id), preload("res://assets/icons/edit.svg"))
	var sizes: Array[int] = TextContextToolbar.FONT_SIZE_OPTIONS
	var labels: PackedStringArray = PackedStringArray()
	for item: int in sizes:
		labels.append(str(item))
	_menu("runtime.ui.text_context_toolbar.03b49f21ad", str(roundi(float(record.get("font_size", TextBlockStore.DEFAULT_FONT_SIZE)))), labels, func(index: int) -> void: _change_text(id, "font_size", sizes[index]))
	var flags: int = int(record.get("base_style_flags", 0))
	for pair: Array in [["B", TextBlockStore.FONT_STYLE_BOLD, "runtime.ui.text_context_toolbar.903a2e24e9"], ["I", TextBlockStore.FONT_STYLE_ITALIC, "runtime.ui.text_context_toolbar.dd4fca0c5e"], ["U", TextBlockStore.FONT_STYLE_UNDERLINE, "runtime.ui.text_context_toolbar.e71a26473a"], ["S", TextBlockStore.FONT_STYLE_STRIKETHROUGH, "runtime.ui.text_context_toolbar.60cad45c36"]]:
		var flag: int = int(pair[1])
		var button: Button = Button.new()
		button.text = str(pair[0])
		NotLightL10n.bind_tooltip(button, str(pair[2]))
		button.toggle_mode = true
		button.button_pressed = (flags & flag) != 0
		button.focus_mode = Control.FOCUS_NONE
		button.toggled.connect(func(enabled: bool) -> void: _change_text(id, "style", Vector2i(flag, int(enabled))))
		_row.add_child(button)
	var alignments: PackedStringArray = PackedStringArray([NotLightL10n.text("runtime.ui.text_context_toolbar.f000fb2aeb"), NotLightL10n.text("runtime.ui.text_context_toolbar.fd17e2f9ce"), NotLightL10n.text("runtime.ui.text_context_toolbar.62c772a0cb")])
	_menu("runtime.ui.text_context_toolbar.fd17e2f9ce", alignments[clampi(int(record.get("alignment", 0)), 0, 2)], alignments, func(index: int) -> void: _change_text(id, "alignment", index))
	_color("runtime.ui.text_context_toolbar.03afb35ff2", Color.from_string(str(record.get("text_color", "243129ff")), TextBlockStore.COLOR_TEXT), func(color: Color) -> void: _change_text(id, "text_color", color))
	_color("runtime.ui.text_context_toolbar.80b8552d80", Color.from_string(str(record.get("background_color", "00000000")), Color.TRANSPARENT), func(color: Color) -> void: _change_text(id, "background_color", color), true)

func _change_text(id: int, property: String, value: Variant) -> void:
	if not _can_edit(id): return
	# The compact local toolbar edits the entire object. Commit any active
	# text session first so its own undo snapshot cannot overwrite the change.
	_view.commit_active_editor()
	var before: Dictionary = _runtime.model.text_blocks.get_record(id)
	var after: Dictionary = before.duplicate(true)
	if property == "style":
		var setting: Vector2i = value as Vector2i
		var flag: int = setting.x
		var flags: int = int(after.get("base_style_flags", 0))
		after["base_style_flags"] = (flags | flag) if setting.y != 0 else (flags & ~flag)
		for raw: Variant in after.get("style_runs", []):
			if raw is Dictionary:
				var run: Dictionary = raw as Dictionary
				var run_flags: int = int(run.get("flags", 0))
				run["flags"] = (run_flags | flag) if setting.y != 0 else (run_flags & ~flag)
	elif property == "text_color" or property == "background_color":
		after[property] = (value as Color).to_html(true)
		if property == "text_color":
			for raw: Variant in after.get("style_runs", []):
				if raw is Dictionary:
					(raw as Dictionary)["color"] = after[property]
	else:
		after[property] = value
	if before == after: return
	var old_bounds: Rect2 = _runtime.model.get_entity_bounds(id)
	var new_bounds: Rect2 = TextLayoutUtils.fit_record_bounds(old_bounds, after, TextLayoutUtils.DEFAULT_MINIMUM_SIZE) if property in ["font_size", "style", "background_color"] else old_bounds
	var old_records: Array[Dictionary] = [before]
	var new_records: Array[Dictionary] = [after]
	var old_rects: Array[Rect2] = [old_bounds]
	var new_rects: Array[Rect2] = [new_bounds]
	_runtime.commands.execute(UpdateTextPropertiesCommand.new(PackedInt64Array([id]), old_records, new_records, NotLightL10n.text("rich.edit"), old_rects, new_rects), _runtime)
	refresh()

func _connector_controls(id: int) -> void:
	var labels: PackedStringArray = PackedStringArray([NotLightL10n.text("runtime.ui.connector_context_toolbar.44dd6e6dcf"), NotLightL10n.text("runtime.ui.connector_context_toolbar.223d1d72ac"), NotLightL10n.text("runtime.ui.connector_context_toolbar.90a5ac0f9f"), NotLightL10n.text("runtime.ui.connector_context_toolbar.e0be6b9a42")])
	var directions: Array[int] = [ConnectorStore.DIRECTION_NONE, ConnectorStore.DIRECTION_FORWARD, ConnectorStore.DIRECTION_REVERSE, ConnectorStore.DIRECTION_BOTH]
	var index: int = maxi(0, directions.find(_runtime.model.connectors.get_direction(id)))
	_menu("runtime.ui.connector_context_toolbar.78fc844e34", labels[index], labels, func(value: int) -> void: _change_connector(id, "direction", directions[value]))
	_color("drawing.color_label", _runtime.model.connectors.get_color(id), func(value: Color) -> void: _change_connector(id, "color", value.to_html(true)))

func _change_connector(id: int, property: String, value: Variant) -> void:
	if not _can_edit(id): return
	var before: Dictionary = _runtime.model.connectors.get_record(id)
	var after: Dictionary = before.duplicate(true)
	after[property] = value
	if before != after:
		_runtime.commands.execute(UpdateConnectorCommand.new(id, before, after, NotLightL10n.text("rich.edit")), _runtime)
		_view.refresh_connector_visuals_now()
	refresh()


func set_selection_anchor(screen_rect: Rect2, should_show: bool) -> void:
	_selection_anchor = screen_rect
	_anchor_visible = should_show
	reposition()

func reposition() -> void:
	if not is_instance_valid(_view) or _runtime == null or _row == null or not (get_parent() is Control): return
	var area: Vector2 = (get_parent() as Control).size
	# The stretched SubViewport has the same logical coordinates as this surface.
	# Hide off-screen selections instead of pinning their toolbar to an edge.
	if not _anchor_visible or _built_ids.is_empty() or not _same_selection() or _runtime.tools.active_tool_id != BoardToolController.TOOL_SELECT or not Rect2(Vector2.ZERO, area).intersects(_selection_anchor, true) or area.x < 32.0 or area.y < 64.0:
		hide()
		return
	var panel_margin: Vector2 = get_theme_stylebox("panel").get_minimum_size()
	var row_min: Vector2 = _row.get_combined_minimum_size()
	var desired_width: float = minf(area.x - 8.0, row_min.x + panel_margin.x + 4.0)
	var bar_height: float = float(_scroll.get_h_scroll_bar().get_combined_minimum_size().y) if row_min.x + panel_margin.x > desired_width else 0.0
	var desired_height: float = maxf(48.0, row_min.y + bar_height) + panel_margin.y + 2.0
	if desired_height > area.y - 8.0:
		hide()
		return
	var desired: Vector2 = Vector2(desired_width, desired_height)
	var anchor: Rect2 = _selection_anchor.intersection(Rect2(Vector2.ZERO, area))
	var y: float = anchor.end.y + 8.0
	if y + desired.y > area.y - 4.0:
		y = anchor.position.y - desired.y - 8.0
	position = Vector2(clampf(anchor.get_center().x - desired.x * 0.5, 4.0, maxf(4.0, area.x - desired.x - 4.0)), clampf(y, 4.0, maxf(4.0, area.y - desired.y - 4.0)))
	size = desired
	show()

func _align_selected(mode: int) -> void:
	if _same_selection():
		_view.align_selection(mode)
		refresh()
