# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightVisualContextTools
extends HBoxContainer

# Shared compact controls for the main and embedded board. A popover edits a
# local snapshot; only explicit application produces one undoable command.
var _view: NativeBoardView
var _id: int = 0
var _kind: String = ""
var _shape_tools: HBoxContainer
var _graph_tools: HBoxContainer
var _geometry_copy: Button
var _chart_copy: Button
var _timeline_tools: HBoxContainer
var _stereo_tools: HBoxContainer
var _chess_flip: Button
var _timeline_previous: Button
var _timeline_next: Button
var _timeline_mode: Button
var _interactive: Button
var _formula_toggle: Button
var _label_button: Button
var _popup: PopupPanel
var _draft: Dictionary = {}
var _original: Dictionary = {}
var _popup_id: int = 0
var _panel: VBoxContainer

func configure(view: NativeBoardView) -> void:
	_view = view
	_view.visual_interaction_changed.connect(_refresh_interaction)
	add_theme_constant_override("separation", 3)
	_shape_tools = HBoxContainer.new()
	_shape_tools.add_theme_constant_override("separation", 3)
	add_child(_shape_tools)
	_button(_shape_tools, "visual.shapes", preload("res://assets/icons/shapes.svg"), _open_kind)
	_button(_shape_tools, "visual.fill", preload("res://assets/icons/shape_fill.svg"), _open_fill)
	_button(_shape_tools, "visual.stroke", preload("res://assets/icons/shape_outline.svg"), _open_stroke)
	_label_button = _button(_shape_tools, "visual.label", preload("res://assets/icons/text.svg"), _open_label)
	_graph_tools = HBoxContainer.new()
	_graph_tools.add_theme_constant_override("separation", 3)
	add_child(_graph_tools)
	_interactive = _button(_graph_tools, "visual.interactive", preload("res://assets/icons/hand.svg"), _toggle_graph)
	_interactive.toggle_mode = true
	_formula_toggle = _button(_graph_tools, "visual.show_formula", preload("res://assets/icons/formula.svg"), _toggle_formula)
	_formula_toggle.toggle_mode = true
	_button(_graph_tools, "visual.center_origin", preload("res://assets/icons/graph_center.svg"), _center_graph)
	_button(_graph_tools, "visual.copy_graph", preload("res://assets/icons/function_graph.svg"), _copy_graph)
	_geometry_copy = _button(self,"geometry.copy",preload("res://assets/icons/shape_triangle.svg"),_copy_geometry)
	_chart_copy = _button(self,"chart.copy_embed",preload("res://assets/icons/chart.svg"),_copy_chart)
	_timeline_tools=HBoxContainer.new(); add_child(_timeline_tools)
	_timeline_previous=_button(_timeline_tools,"timeline.previous",preload("res://assets/icons/arrow_left.svg"),func() -> void: _view.scroll_timeline(_id,-1))
	_timeline_next=_button(_timeline_tools,"timeline.next",preload("res://assets/icons/arrow_right.svg"),func() -> void: _view.scroll_timeline(_id,1))
	_timeline_mode=Button.new(); _timeline_mode.pressed.connect(func() -> void: _view.toggle_timeline_mode(_id)); _timeline_tools.add_child(_timeline_mode)
	_button(_timeline_tools,"timeline.copy",preload("res://assets/icons/timeline.svg"),_copy_timeline)
	_stereo_tools=HBoxContainer.new(); add_child(_stereo_tools)
	_button(_stereo_tools,"stereo.turn_left",preload("res://assets/icons/arrow_left.svg"),_stereo_rotate.bind(-15.0,0.0))
	_button(_stereo_tools,"stereo.turn_right",preload("res://assets/icons/arrow_right.svg"),_stereo_rotate.bind(15.0,0.0))
	_button(_stereo_tools,"stereo.perspective",preload("res://assets/icons/stereometry.svg"),_stereo_projection)
	_button(_stereo_tools,"stereo.copy",preload("res://assets/icons/pages.svg"),_copy_stereo)
	_chess_flip = _button(self,"chess.flip_board",preload("res://assets/icons/rotate.svg"),_flip_chess)
	set_target(0, "")

func set_target(id: int, kind: String) -> void:
	if _id != id or _kind != kind:
		close_popup()
	_id = id
	_kind = kind
	visible = id > 0 and NotLightVisualObjects.is_visual(kind)
	_shape_tools.visible = kind == NotLightVisualObjects.SHAPE_ID
	_graph_tools.visible = kind == NotLightVisualObjects.GRAPH_ID
	_geometry_copy.visible = kind == NotLightVisualObjects.GEOMETRY_ID
	_chart_copy.visible = kind == NotLightVisualObjects.CHART_ID
	_timeline_tools.visible = kind == NotLightVisualObjects.TIMELINE_ID
	_stereo_tools.visible = kind == NotLightVisualObjects.STEREOMETRY_ID
	_chess_flip.visible = kind == NotLightVisualObjects.CHESS_ID
	if _view != null:
		var timeline_scroll: bool=_view.visual_state(id).get("mode")=="scroll"
		_timeline_previous.visible=timeline_scroll
		_timeline_next.visible=timeline_scroll
		NotLightL10n.bind_text(_timeline_mode,"timeline.fit" if timeline_scroll else "timeline.scroll")
		_interactive.set_pressed_no_signal(_view.graph_is_interactive(id))
		_formula_toggle.set_pressed_no_signal(bool(_view.visual_state(id).get("show_formula", true)))
		_label_button.disabled = str(_view.visual_state(id).get("kind", "")) in ["line", "arrow"]

func _refresh_interaction() -> void:
	if is_instance_valid(_interactive) and is_instance_valid(_view):
		_interactive.set_pressed_no_signal(_view.graph_is_interactive(_id))

func _toggle_formula() -> void:
	if _view == null or _kind != NotLightVisualObjects.GRAPH_ID: return
	_view.commit_graph_interaction()
	var state: Dictionary = _view.visual_state(_id)
	if state.is_empty(): return
	state["show_formula"] = not bool(state.get("show_formula", true))
	_view.apply_visual_state(_id, state)
	_formula_toggle.set_pressed_no_signal(bool(_view.visual_state(_id).get("show_formula", true)))

func close_popup() -> void:
	if is_instance_valid(_popup):
		_popup.hide()
		_popup.queue_free()
	_popup = null

func open_shape_label() -> void:
	if _kind == NotLightVisualObjects.SHAPE_ID and not _label_button.disabled: _open_label()

func _button(parent: Control, key: String, texture: Texture2D, callback: Callable) -> Button:
	var button: Button = Button.new()
	button.theme_type_variation = &"IconButton"
	button.icon = texture
	button.custom_minimum_size = Vector2(34, 34)
	button.focus_mode = Control.FOCUS_NONE
	NotLightL10n.bind_tooltip(button, key)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _begin_popup(key: String) -> bool:
	close_popup()
	if _view == null: return false
	_draft = _view.visual_state(_id)
	if _draft.is_empty(): return false
	_original = _draft.duplicate(true)
	_popup_id = _id
	_popup = PopupPanel.new()
	_popup.theme = theme
	NotLightTheme.style_borderless_window(_popup)
	_popup.add_theme_stylebox_override("panel", get_theme_stylebox("panel", &"FloatingPanel"))
	add_child(_popup)
	_panel = VBoxContainer.new()
	_panel.add_theme_constant_override("separation", 6)
	_popup.add_child(_panel)
	var title: Label = Label.new()
	title.theme_type_variation = &"CaptionStrongLabel"
	NotLightL10n.bind_text(title, key)
	_panel.add_child(title)
	return true

func _show_popup() -> void:
	var desired: Vector2i = Vector2i(_panel.get_combined_minimum_size() + Vector2(32, 32)).max(Vector2i(210, 90))
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var anchor: Rect2 = get_global_rect()
	var position_value: Vector2 = Vector2(anchor.position.x, anchor.end.y + 6)
	if position_value.y + desired.y > viewport_size.y: position_value.y = anchor.position.y - desired.y - 6
	position_value = position_value.clamp(Vector2(8, 8), (viewport_size - Vector2(desired) - Vector2(8, 8)).max(Vector2(8, 8)))
	_popup.popup(Rect2i(Vector2i(position_value), desired))

func _apply() -> void:
	if _view != null and _id == _popup_id and _view.visual_state(_id) == _original:
		_view.apply_visual_state(_id, _draft)
	close_popup()
	if is_instance_valid(_view): _view.grab_focus()

func _footer() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	_panel.add_child(row)
	var cancel: Button = Button.new()
	NotLightL10n.bind_text(cancel, "common.cancel")
	cancel.pressed.connect(close_popup)
	row.add_child(cancel)
	var apply: Button = Button.new()
	apply.theme_type_variation = &"PrimaryButton"
	NotLightL10n.bind_text(apply, "rich.apply")
	apply.pressed.connect(_apply)
	row.add_child(apply)

func _open_kind() -> void:
	if not _begin_popup("visual.shapes"): return
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	_panel.add_child(grid)
	for kind: String in NotLightVisualObjects.SHAPES:
		var button: Button = Button.new()
		NotLightL10n.bind_text(button, NotLightVisualObjects.shape_key(kind))
		button.icon = NotLightVisualObjects.shape_icon(kind)
		button.pressed.connect(_choose_kind.bind(kind))
		grid.add_child(button)
	_show_popup()

func _choose_kind(kind: String) -> void:
	_draft["kind"] = kind
	_apply()

func _open_fill() -> void:
	if not _begin_popup("visual.fill"): return
	var filled: CheckButton = CheckButton.new()
	NotLightL10n.bind_text(filled, "visual.fill")
	filled.button_pressed = bool(_draft.get("filled", true))
	filled.toggled.connect(_set_bool.bind("filled"))
	_panel.add_child(filled)
	_color("fill")
	_spin("opacity", 0.05, 1.0, 0.05)
	_footer()
	_show_popup()

func _open_stroke() -> void:
	if not _begin_popup("visual.stroke"): return
	_color("stroke")
	_spin("width", 0.5, 40.0, 0.5)
	var kind: String = str(_draft.get("kind", ""))
	if kind in ["polygon", "star"]: _spin("sides", 3, 32, 1)
	if kind == "rounded": _spin("radius", 0, 0.5, 0.05)
	_footer()
	_show_popup()

func _color(key: String) -> void:
	# Compact swatches, including a custom HTML color and alpha value.
	var row: HBoxContainer = HBoxContainer.new()
	_panel.add_child(row)
	var field: ColorPickerButton = ColorPickerButton.new()
	field.color = Color.from_string(str(_draft[key]), Color.WHITE)
	field.custom_minimum_size = Vector2(100, 34)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.color_changed.connect(_set_color.bind(key))
	row.add_child(field)
	NotLightColorPickerStyle.configure_button_popup(field, get_viewport().get_visible_rect().size.y, true)

func _spin(key: String, minimum: float, maximum: float, step: float) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	_panel.add_child(row)
	var label: Label = Label.new()
	NotLightL10n.bind_text(label, NotLightVisualObjects.shape_key(key))
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var field: SpinBox = SpinBox.new()
	field.min_value = minimum
	field.max_value = maximum
	field.step = step
	field.value = float(_draft[key])
	field.value_changed.connect(_set_number.bind(key))
	row.add_child(field)

func _open_label() -> void:
	if not _begin_popup("visual.label"): return
	var field: LineEdit = LineEdit.new()
	field.custom_minimum_size.x = 240
	field.max_length = 240
	field.text = str(_draft.get("label", ""))
	field.text_changed.connect(_set_text)
	field.text_submitted.connect(_submit_label)
	_panel.add_child(field)
	_footer()
	_show_popup()
	field.grab_focus()

func _submit_label(_value: String) -> void: _apply()
func _set_text(value: String) -> void: _draft["label"] = value
func _set_color(value: Color, key: String) -> void: _draft[key] = value.to_html(true)
func _set_number(value: float, key: String) -> void: _draft[key] = value
func _set_bool(value: bool, key: String) -> void: _draft[key] = value
func _toggle_graph() -> void:
	_view.toggle_graph_interaction(_id)
	_interactive.set_pressed_no_signal(_view.graph_is_interactive(_id))
func _center_graph() -> void:
	_view.center_graph(_id)
func _copy_graph() -> void:
	_view.commit_active_editor()
	var token: String = NotLightVisualObjects.graph_token(_view.visual_state(_id))
	if not token.is_empty(): ClipboardService.copy_text(token)


func _copy_geometry() -> void:
	if _view == null or _kind != NotLightVisualObjects.GEOMETRY_ID: return
	var token: String = NotLightGeometryModel.token(_view.visual_state(_id))
	if not token.is_empty(): ClipboardService.copy_text(token)


func _copy_chart() -> void:
	if _view == null or _kind != NotLightVisualObjects.CHART_ID: return
	var token: String = NotLightChartModel.token(_view.visual_state(_id))
	if not token.is_empty(): ClipboardService.copy_text(token)

func _copy_timeline() -> void:
	if _view == null or _kind != NotLightVisualObjects.TIMELINE_ID: return
	ClipboardService.copy_text(JSON.stringify({"schema":"notlight.object","version":1,"module_id":"notlight.timeline","state":_view.visual_state(_id)},"  "))

func _stereo_rotate(yaw_delta: float,pitch_delta: float) -> void:
	if _view==null or _kind!=NotLightVisualObjects.STEREOMETRY_ID: return
	var state: Dictionary=_view.visual_state(_id)
	if state.is_empty(): return
	state["yaw"]=fposmod(float(state["yaw"])+yaw_delta,360.0)
	state["pitch"]=clampf(float(state["pitch"])+pitch_delta,-89,89)
	_view.apply_visual_state(_id,state)

func _stereo_projection() -> void:
	if _view==null or _kind!=NotLightVisualObjects.STEREOMETRY_ID: return
	var state: Dictionary=_view.visual_state(_id)
	if state.is_empty(): return
	state["perspective"]=not bool(state["perspective"])
	_view.apply_visual_state(_id,state)

func _copy_stereo() -> void:
	if _view==null or _kind!=NotLightVisualObjects.STEREOMETRY_ID: return
	var token: String=NotLightStereometryModel.token(_view.visual_state(_id))
	if not token.is_empty(): ClipboardService.copy_text(token)

func _flip_chess() -> void:
	if _view == null or _kind != NotLightVisualObjects.CHESS_ID or _id <= 0: return
	var state: Dictionary = NotLightChessModel.flipped(_view.visual_state(_id))
	if not state.is_empty(): _view.apply_visual_state(_id,state)
