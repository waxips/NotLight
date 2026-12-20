# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightVisualEditor
extends Control

signal accepted(state: Dictionary)
var _module_id: String
var _state: Dictionary
var _shell: PanelContainer
var _preview: NotLightVisualPreview
var _source: LineEdit
var _status: Label
var _apply: Button
var _timer: Timer
var _warmup: ControlLayoutWarmup = ControlLayoutWarmup.new()
var _graph_fields: Dictionary = {}
var _grid: CheckButton
var _show_formula: CheckButton
var _graph_color: ColorPickerButton
var _graph_source_mode: bool = false
var _source_toggle: Button
var _latex_view: TextEdit
var _copy_source: Button
var _geometry: NotLightGeometryEditor
var _chart: NotLightChartEditor
var _timeline: NotLightTimelineEditor
var _stereo: NotLightStereometryEditor
var _chess_flip: CheckButton
var _chess_coords: CheckButton

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 900
	resized.connect(_fit)
	hide()

func setup(module_id: String, state: Dictionary, service: FormulaRenderService) -> void:
	_module_id = module_id
	_state = NotLightVisualObjects.normalized(module_id,state)
	if module_id == NotLightVisualObjects.GEOMETRY_ID and _state.is_empty():
		_state = NotLightGeometryModel.normalize(NotLightGeometryModel.empty())
	if module_id == NotLightVisualObjects.CHART_ID and _state.is_empty():
		_state = NotLightChartModel.example()
	if module_id == NotLightVisualObjects.TIMELINE_ID and _state.is_empty(): _state=NotLightTimelineModel.example()
	if module_id == NotLightVisualObjects.STEREOMETRY_ID and _state.is_empty(): _state=NotLightStereometryModel.example()
	if module_id == NotLightVisualObjects.CHESS_ID and _state.is_empty(): _state=NotLightChessModel.example()
	if _state.is_empty():
		_state = NotLightVisualObjects.default_graph() if module_id == NotLightVisualObjects.GRAPH_ID else NotLightVisualObjects.default_shape("rectangle")
	_shell = PanelContainer.new()
	_shell.theme_type_variation = &"SettingsModalPanel"
	add_child(_shell)
	var margin: MarginContainer = MarginContainer.new()
	for edge: String in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+edge,18)
	_shell.add_child(margin)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation",10)
	margin.add_child(column)
	var header: HBoxContainer = HBoxContainer.new()
	column.add_child(header)
	var title: Label = Label.new()
	title.theme_type_variation = &"SectionLabel"
	NotLightL10n.bind_text(title,NotLightVisualObjects.title_key(module_id))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	if module_id == NotLightVisualObjects.GRAPH_ID:
		_source_toggle = _button(header,"visual.source",_toggle_source)
	var close: Button = Button.new()
	close.theme_type_variation = &"IconButton"
	close.icon = preload("res://assets/icons/close.svg")
	NotLightL10n.bind_tooltip(close,"common.close")
	close.pressed.connect(dismiss)
	header.add_child(close)
	var body: ScrollContainer = ScrollContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(body)
	var contents: VBoxContainer = VBoxContainer.new()
	contents.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contents.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contents.add_theme_constant_override("separation",8)
	body.add_child(contents)
	if module_id == NotLightVisualObjects.CHESS_ID:
		_build_chess_fields(contents)
	elif module_id == NotLightVisualObjects.GEOMETRY_ID:
		_geometry = NotLightGeometryEditor.new()
		_geometry.size_flags_vertical = Control.SIZE_EXPAND_FILL
		contents.add_child(_geometry)
		_geometry.theme = theme
		_geometry.setup(_state,self)
		_geometry.changed.connect(_geometry_changed)
	elif module_id == NotLightVisualObjects.STEREOMETRY_ID:
		_stereo = NotLightStereometryEditor.new()
		_stereo.size_flags_vertical = Control.SIZE_EXPAND_FILL
		contents.add_child(_stereo)
		_stereo.theme = theme
		_stereo.setup(_state,self)
		_stereo.changed.connect(_geometry_changed)
	elif module_id == NotLightVisualObjects.CHART_ID:
		_chart = NotLightChartEditor.new()
		_chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
		contents.add_child(_chart)
		_chart.theme = theme
		_chart.setup(_state)
		_chart.changed.connect(_geometry_changed)
	elif module_id == NotLightVisualObjects.TIMELINE_ID:
		_timeline = NotLightTimelineEditor.new()
		_timeline.size_flags_vertical = Control.SIZE_EXPAND_FILL
		contents.add_child(_timeline)
		_timeline.theme = theme
		_timeline.setup(_state)
		_timeline.changed.connect(_geometry_changed)
	else:
		_build_graph_fields(contents)
		_preview = NotLightVisualPreview.new()
		_preview.module_id = module_id
		_preview.custom_minimum_size = Vector2(0,250 if module_id == NotLightVisualObjects.GRAPH_ID else 210)
		_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
		contents.add_child(_preview)
		_preview.configure_service(service)
		if module_id == NotLightVisualObjects.GRAPH_ID:
			_latex_view = TextEdit.new()
			_latex_view.editable = false
			_latex_view.custom_minimum_size.y = 220
			_latex_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
			_latex_view.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
			contents.add_child(_latex_view)
			_latex_view.hide()
	_status = Label.new()
	_status.theme_type_variation = &"CaptionLabel"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status)
	var footer: HBoxContainer = HBoxContainer.new()
	column.add_child(footer)
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)
	_button(footer,"common.cancel",dismiss)
	_apply = _button(footer,"rich.apply",_accept)
	_apply.theme_type_variation = &"PrimaryButton"
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.wait_time = 0.22
	_timer.timeout.connect(_refresh)
	add_child(_timer)
	_refresh()

func _build_graph_fields(parent: VBoxContainer) -> void:
	_source = LineEdit.new()
	_source.text = str(_state["expression"])
	NotLightL10n.bind_placeholder_text(_source,"visual.expression_hint")
	_source.max_length = 384
	_source.text_changed.connect(_changed_text)
	_source.text_submitted.connect(_submitted)
	parent.add_child(_source)
	var hint: Label = Label.new()
	hint.theme_type_variation = &"CaptionLabel"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	NotLightL10n.bind_text(hint,"visual.graph_hint")
	parent.add_child(hint)
	var settings: GridContainer = GridContainer.new()
	settings.columns = 4
	parent.add_child(settings)
	for key: String in ["x_min","x_max","y_min","y_max"]:
		var label: Label = Label.new()
		label.text = key.replace("_", " ")
		settings.add_child(label)
		var field: SpinBox = _spin(settings,float(_state[key]),-1000000,1000000,0.0001)
		_graph_fields[key] = field
	var row: HFlowContainer = HFlowContainer.new()
	parent.add_child(row)
	_grid = CheckButton.new()
	NotLightL10n.bind_text(_grid,"visual.grid")
	_grid.button_pressed = bool(_state["grid"])
	_grid.toggled.connect(_changed_bool)
	row.add_child(_grid)
	_show_formula = CheckButton.new()
	NotLightL10n.bind_text(_show_formula, "visual.show_formula")
	_show_formula.button_pressed = bool(_state.get("show_formula", true))
	_show_formula.toggled.connect(_changed_bool)
	row.add_child(_show_formula)
	_graph_color = _color(row,"visual.stroke",str(_state["color"]))
	_copy_source = _button(row,"rich.copy_source",_copy_expression)

func _spin(parent: Control, value: float, minimum: float, maximum: float, step: float) -> SpinBox:
	var field: SpinBox = SpinBox.new()
	field.min_value = minimum
	field.max_value = maximum
	field.step = step
	field.value = value
	field.custom_minimum_size.x = 98
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.value_changed.connect(_changed_number)
	parent.add_child(field)
	return field

func _color(parent: Control, key: String, value: String) -> ColorPickerButton:
	var label: Label = Label.new()
	NotLightL10n.bind_text(label,key)
	parent.add_child(label)
	var field: ColorPickerButton = ColorPickerButton.new()
	field.color = Color.from_string(value,Color.WHITE)
	field.custom_minimum_size = Vector2(44,34)
	field.color_changed.connect(_changed_color)
	parent.add_child(field)
	NotLightColorPickerStyle.configure_button_popup(field,size.y,true)
	return field

func _button(parent: Control,key: String,callback: Callable) -> Button:
	var button: Button = Button.new()
	NotLightL10n.bind_text(button,key)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _changed_text(_value: String) -> void: _schedule()
func _changed_number(_value: float) -> void: _schedule()
func _changed_bool(_value: bool) -> void: _schedule()
func _changed_color(_value: Color) -> void: _schedule()
func _submitted(_value: String) -> void: _refresh()
func _schedule() -> void:
	if _timer != null:
		_apply.disabled = true
		_timer.start()

func _geometry_changed(value: Dictionary) -> void:
	_state = value
	if _apply != null: _apply.disabled = value.is_empty()

func _refresh() -> void:
	if _preview == null: return
	if _timer != null: _timer.stop()
	if _module_id == NotLightVisualObjects.CHESS_ID:
		var next: Dictionary = NotLightChessModel.normalize({"fen":_source.text,"orientation":"black" if _chess_flip.button_pressed else "white","coordinates":_chess_coords.button_pressed})
		_apply.disabled = next.is_empty()
		_status.text = NotLightL10n.text("chess.invalid") if next.is_empty() else ""
		if not next.is_empty(): _state = next
	elif _module_id == NotLightVisualObjects.GRAPH_ID:
		_state["expression"] = _source.text
		for key: String in _graph_fields:
			var field: SpinBox = _graph_fields[key]
			_state[key] = field.value
		_state["grid"] = _grid.button_pressed
		_state["show_formula"] = _show_formula.button_pressed
		_state["color"] = _graph_color.color.to_html(true)
		var clean: Dictionary = NotLightVisualObjects.normalized(_module_id,_state)
		var graph: NotLightFunctionGraph = NotLightFunctionGraph.new()
		var valid: bool = not clean.is_empty() and graph.build(clean)
		if clean.is_empty(): graph.error = "visual.graph_range"
		_preview.graph = graph
		_latex_view.text = graph.latex if valid else _source.text
		_apply.disabled = not valid
		_status.text = NotLightL10n.text("visual.graph_ready" if valid else graph.error)

	_preview.state = _state.duplicate(true)
	_preview.queue_redraw()

func _copy_expression() -> void:
	ClipboardService.copy_text(_source.text)

func _toggle_source() -> void:
	_graph_source_mode = not _graph_source_mode
	_preview.visible = not _graph_source_mode
	_latex_view.visible = _graph_source_mode
	NotLightL10n.bind_text(_source_toggle,"visual.show_graph" if _graph_source_mode else "visual.source")
	_source.grab_focus()

func _accept() -> void:
	_refresh()
	if _apply.disabled: return
	var clean: Dictionary = NotLightVisualObjects.normalized(_module_id,_state)
	if clean.is_empty(): return
	accepted.emit(clean)
	dismiss()

func show_editor() -> void:
	modulate.a = 0.0
	show()
	_fit()
	_warmup.schedule(self,_finish_show,2,_stabilize)

func _stabilize() -> void:
	ControlLayoutWarmup.refresh_layout_tree(_shell)
	_fit()

func _finish_show() -> void:
	if visible:
		_fit()
		modulate.a = 1.0
		if _source != null: _source.grab_focus()

func _fit() -> void:
	if _shell == null: return
	_shell.size = Vector2(minf(1080 if _module_id == NotLightVisualObjects.STEREOMETRY_ID else 960 if _module_id in [NotLightVisualObjects.GEOMETRY_ID,NotLightVisualObjects.CHART_ID,NotLightVisualObjects.TIMELINE_ID,NotLightVisualObjects.STEREOMETRY_ID] else 800,size.x*0.94),minf(980 if _module_id == NotLightVisualObjects.STEREOMETRY_ID else 820 if _module_id in [NotLightVisualObjects.GEOMETRY_ID,NotLightVisualObjects.CHART_ID,NotLightVisualObjects.TIMELINE_ID,NotLightVisualObjects.STEREOMETRY_ID] else (740 if _module_id != NotLightVisualObjects.SHAPE_ID else 610),size.y*0.94))
	_shell.position = (size-_shell.size)*0.5

func dismiss() -> void:
	_warmup.cancel()
	hide()
	queue_free()

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if _geometry != null and _geometry.cancel_modal_input():
			get_viewport().set_input_as_handled(); return
		if _stereo != null and _stereo.cancel_modal_input():
			get_viewport().set_input_as_handled(); return
		dismiss()
		get_viewport().set_input_as_handled()


func _build_chess_fields(parent: VBoxContainer) -> void:
	var hint: Label = Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	NotLightL10n.bind_text(hint,"chess.hint")
	parent.add_child(hint)
	_source = LineEdit.new()
	_source.max_length = 160
	_source.text = str(_state.get("fen",NotLightChessModel.START_FEN))
	_source.text_changed.connect(_changed_text)
	_source.text_submitted.connect(_submitted)
	parent.add_child(_source)
	var row: HBoxContainer = HBoxContainer.new()
	parent.add_child(row)
	_chess_flip = CheckButton.new()
	_chess_flip.theme_type_variation = &"GeometryToggle"
	NotLightL10n.bind_text(_chess_flip,"chess.flip")
	_chess_flip.button_pressed = _state.get("orientation") == "black"
	_chess_flip.toggled.connect(_changed_bool)
	row.add_child(_chess_flip)
	_chess_coords = CheckButton.new()
	_chess_coords.theme_type_variation = &"GeometryToggle"
	NotLightL10n.bind_text(_chess_coords,"chess.coordinates")
	_chess_coords.button_pressed = bool(_state.get("coordinates",true))
	_chess_coords.toggled.connect(_changed_bool)
	row.add_child(_chess_coords)
	_preview = NotLightVisualPreview.new()
	_preview.module_id = NotLightVisualObjects.CHESS_ID
	_preview.custom_minimum_size = Vector2(0,360)
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(_preview)
