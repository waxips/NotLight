# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightGeometryEditor
extends VBoxContainer

signal changed(state: Dictionary)
var state: Dictionary = {}
var _source: TextEdit
var _canvas: GeometryCanvas
var _mode: OptionButton
var _color_button: Button
var _color_popover: BoardColorPopover
var _color: Color = Color("237f52")
var _fill: CheckButton
var _dash: CheckButton
var _measure: CheckButton
var _right_only: CheckButton
var _grid: CheckButton
var _marks: SpinBox
var _parallel: SpinBox
var _width: SpinBox
var _elements: OptionButton
var _point_name: LineEdit
var _point_x: SpinBox
var _point_y: SpinBox
var _apply_point_button: Button
var _delete_point_button: Button
var _label: LineEdit
var _status: Label
var _tool_hint: Label
var _point_panel: VBoxContainer
var _build_panel: VBoxContainer
var _style_panel: VBoxContainer
var _source_panel: VBoxContainer
var _tabs: Array[Button] = []
var _finish_button: Button
var _cancel_button: Button
var _undo_button: Button
var _apply_style_button: Button
var _delete_element_button: Button
var _quick_tools: Array[Button] = []
var _selected: Array[String] = []
var _pending_points: Array[String] = []
var _history: Array[Dictionary] = []
var _tab: int = 0
var _source_valid: bool = true
var _syncing_source: bool = false
var _source_baseline: Dictionary = {}
var _creation_style_custom: bool = false
var _creation_style: Dictionary = {"color":"237f52ff","fill":"00000000","width":2.0,"measure":false,"right":true,"right_only":false,"marks":0,"parallel":0,"dashed":false,"label":""}
var _modes: Array[String] = ["select","point","segment","line","ray","polygon","circle","arc","sector","angle","midpoint","projection","intersection","bisector"]
const FREE_TOOLS: Array[String] = ["segment","line","ray","polygon","circle","arc","sector","angle"]
const COUNTS: Dictionary = {"segment":2,"line":2,"ray":2,"circle":2,"arc":3,"sector":3,"angle":3,"midpoint":2,"projection":3,"intersection":4,"bisector":3}
const QUICK_MODES: Array[String] = ["select","point","segment","polygon","circle","angle"]

class GeometryCanvas extends Control:
	var editor: NotLightGeometryEditor
	var points: Dictionary = {}
	var area: Rect2
	var drag_id: String = ""
	var drag_map: Dictionary = {}
	var drag_changed: bool = false
	var cursor: Vector2 = Vector2.ZERO
	var cursor_inside: bool = false
	func _ready() -> void:
		clip_contents = true
		resized.connect(queue_redraw)
		mouse_exited.connect(func() -> void: cursor_inside=false; queue_redraw())
	func update_geometry(fit: bool = false) -> void:
		points = NotLightGeometryModel.resolve(editor.state)
		if fit or not area.has_area():
			area = Rect2(-5,-4,10,8) if points.is_empty() else NotLightGeometryRenderer.bounds(editor.state,points)
		queue_redraw()
	func ensure_visible() -> void:
		var content: Rect2 = NotLightGeometryRenderer.bounds(editor.state,points)
		var map: Dictionary = NotLightGeometryRenderer.mapping(NotLightGeometryRenderer.content_rect(Rect2(Vector2.ZERO,size)),area)
		var a: Vector2 = NotLightGeometryRenderer.project(content.position,map)
		var b: Vector2 = NotLightGeometryRenderer.project(content.end,map)
		if not Rect2(Vector2(8,8),(size-Vector2(16,16)).max(Vector2.ONE)).encloses(Rect2(a,b-a).abs()):
			update_geometry(true)
	func _draw() -> void:
		NotLightGeometryRenderer.draw(self,Rect2(Vector2.ZERO,size),editor.state,points,area,editor._selected,editor.selected_element())
		if editor._tab == 0 and editor._selected.is_empty() and size.x >= 240 and size.y >= 140:
			var empty_canvas: bool = points.is_empty() and editor.state.get("elements",[]).is_empty()
			var guide_text: String = editor._tool_hint.text.strip_edges()
			if empty_canvas and not guide_text.is_empty():
				var card_size: Vector2 = Vector2(minf(size.x * 0.72, 430.0), 74.0)
				var card_rect: Rect2 = Rect2(Vector2((size.x - card_size.x) * 0.5, size.y - card_size.y - 14.0), card_size)
				NotLightVisualRenderer.rounded_card(self, card_rect, Color(NotLightTheme.semantic_color("surface"), 0.96), Color(NotLightTheme.semantic_color("border_strong"), 0.55), 18.0)
				var paragraph: TextParagraph = TextParagraph.new()
				paragraph.width = card_rect.size.x - 24.0
				paragraph.alignment = HORIZONTAL_ALIGNMENT_CENTER
				paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
				paragraph.add_string(guide_text, ThemeDB.fallback_font, 14)
				paragraph.draw(get_canvas_item(), card_rect.position + Vector2(12.0, card_rect.size.y * 0.5 - paragraph.get_size().y * 0.5), NotLightTheme.semantic_color("text_muted"))
		# Preview the next step only while the pointer is over the construction.
		if not cursor_inside or editor._tab != 0 or editor._selected.is_empty() or not (editor.mode() in NotLightGeometryEditor.FREE_TOOLS): return
		var map: Dictionary = NotLightGeometryRenderer.mapping(NotLightGeometryRenderer.content_rect(Rect2(Vector2.ZERO,size)),area)
		var last: Vector2 = NotLightGeometryRenderer.project(points.get(editor._selected[-1],Vector2.ZERO),map)
		var accent: Color = Color(NotLightTheme.semantic_color("accent"),0.7)
		if editor.mode() == "circle" and editor._selected.size()==1:
			if last.distance_to(cursor)>1: draw_arc(last,last.distance_to(cursor),0,TAU,48,accent,1.5,true)
		else:
			draw_dashed_line(last,cursor,accent,1.5,5.0)
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			editor.cancel_pending(); accept_event(); return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				var map: Dictionary = NotLightGeometryRenderer.mapping(NotLightGeometryRenderer.content_rect(Rect2(Vector2.ZERO,size)),area)
				var best: String = ""
				var distance: float = 14.0
				for id: String in points:
					var d: float = NotLightGeometryRenderer.project(points[id],map).distance_to(event.position)
					if d < distance: best=id; distance=d
				if editor._tab == 1:
					editor.select_element(NotLightGeometryRenderer.hit_element(editor.state,points,map,event.position,size))
				elif editor.mode() == "select":
					editor._selected.clear()
					if not best.is_empty():
						editor._selected.append(best)
						if editor.state["points"][best] is Array:
							drag_id=best; drag_map=map; drag_changed=false

					else:
						var element: int = NotLightGeometryRenderer.hit_element(editor.state,points,map,event.position,size)
						if element >= 0:
							editor.show_tab(1); editor.select_element(element)
				elif editor.mode() == "point":
					if best.is_empty(): editor.add_point(NotLightGeometryRenderer.unproject(event.position,map))
				elif not best.is_empty(): editor.pick(best)
				elif editor.mode() in NotLightGeometryEditor.FREE_TOOLS:
					editor.add_construction_point(NotLightGeometryRenderer.unproject(event.position,map))
				editor.refresh_point_fields()
				editor.refresh_hint()
				queue_redraw()
			elif not drag_id.is_empty():
				drag_id=""
				if drag_changed: editor.sync_source()
			accept_event()
		elif event is InputEventMouseMotion:
			cursor=event.position; cursor_inside=true
			if not drag_id.is_empty():
				if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
					drag_id=""; editor.sync_source(); return
				var p: Vector2 = NotLightGeometryRenderer.unproject(event.position,drag_map).clamp(Vector2(-100000,-100000),Vector2(100000,100000))
				if not drag_changed: editor.remember(); drag_changed=true
				editor.state["points"][drag_id]=[p.x,p.y]
				update_geometry()
				accept_event()
			elif not editor._selected.is_empty() and editor.mode() in NotLightGeometryEditor.FREE_TOOLS:
				queue_redraw()

func setup(value: Dictionary, overlay: Control) -> void:
	state=NotLightGeometryModel.normalize(value)
	if state.is_empty(): state=NotLightGeometryModel.empty()
	add_theme_constant_override("separation",10)
	var tabs: HBoxContainer = HBoxContainer.new()
	add_child(tabs)
	var group: ButtonGroup = ButtonGroup.new()
	for key: String in ["geometry.build_tab","geometry.style_tab","visual.source"]:
		var tab: Button = button(tabs,key,show_tab.bind(_tabs.size()))
		tab.toggle_mode=true; tab.button_group=group; tab.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		_tabs.append(tab)
	_tabs[0].set_pressed_no_signal(true)
	_build_panel=VBoxContainer.new(); add_child(_build_panel)
	var tools: HFlowContainer = HFlowContainer.new(); _build_panel.add_child(tools)
	label_for(tools,"geometry.tool")
	_mode=OptionButton.new(); configure_option(_mode); _mode.custom_minimum_size.x=168
	for key: String in _modes:
		var locale_key: String="geometry."+key
		_mode.add_item(NotLightL10n.text(locale_key))
	tools.add_child(_mode)
	_mode.item_selected.connect(_tool_changed)
	var quick_tools: HFlowContainer = HFlowContainer.new(); quick_tools.add_theme_constant_override("h_separation",6); _build_panel.add_child(quick_tools)
	for quick_mode: String in QUICK_MODES:
		var chip: Button = Button.new()
		chip.toggle_mode = true
		chip.theme_type_variation = &"ToolButton"
		var quick_locale_key: String = "geometry." + quick_mode
		chip.text = NotLightL10n.text(quick_locale_key)
		chip.custom_minimum_size = Vector2(96, 34)
		chip.pressed.connect(_select_mode.bind(quick_mode))
		quick_tools.add_child(chip)
		_quick_tools.append(chip)
	_finish_button=button(tools,"geometry.finish_polygon",finish_polygon)
	_finish_button.theme_type_variation=&"PrimaryButton"
	_cancel_button=button(tools,"geometry.cancel_step",cancel_pending)
	button(tools,"geometry.fit",fit_view)
	_tool_hint=Label.new(); _tool_hint.theme_type_variation=&"CaptionStrongLabel"; _tool_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; _build_panel.add_child(_tool_hint)
	_style_panel=VBoxContainer.new(); add_child(_style_panel)
	var edit_row: HFlowContainer = HFlowContainer.new(); _style_panel.add_child(edit_row)
	label_for(edit_row,"geometry.style_target")
	_elements=OptionButton.new(); configure_option(_elements); _elements.fit_to_longest_item=false; _elements.custom_minimum_size.x=200; edit_row.add_child(_elements)
	_elements.item_selected.connect(load_element_style)
	_apply_style_button=button(edit_row,"geometry.use_style",apply_element_style)
	_apply_style_button.theme_type_variation=&"PrimaryButton"
	_delete_element_button=button(edit_row,"geometry.delete_element",delete_element)
	var style: HFlowContainer = HFlowContainer.new(); _style_panel.add_child(style)
	_color_button=button(style,"drawing.color_label",open_color)
	_color_button.custom_minimum_size=Vector2(124,36)
	for role: String in ["icon_normal_color","icon_hover_color","icon_pressed_color","icon_focus_color"]: _color_button.add_theme_color_override(role,Color.WHITE)
	_fill=check(style,"visual.fill",false)
	_dash=check(style,"geometry.dashed",false)
	_measure=check(style,"geometry.measure",false)
	_right_only=check(style,"geometry.right_only",false)
	var numbers: HFlowContainer=HFlowContainer.new(); _style_panel.add_child(numbers)
	_marks=labeled_spin(numbers,"geometry.marks",0,3,1,0)
	_parallel=labeled_spin(numbers,"geometry.parallel",0,3,1,0)
	_width=labeled_spin(numbers,"geometry.line_width",0.5,8,0.5,2)
	var label_row: HBoxContainer=HBoxContainer.new(); _style_panel.add_child(label_row)
	label_for(label_row,"geometry.annotation")
	_label=LineEdit.new(); _label.custom_minimum_size.x=150; _label.max_length=40; _label.size_flags_horizontal=Control.SIZE_EXPAND_FILL; label_row.add_child(_label)
	var style_hint: Label=Label.new(); style_hint.theme_type_variation=&"CaptionLabel"; style_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; NotLightL10n.bind_text(style_hint,"geometry.style_hint"); _style_panel.add_child(style_hint)
	_canvas=GeometryCanvas.new(); _canvas.editor=self; _canvas.custom_minimum_size=Vector2(0,320); _canvas.size_flags_vertical=Control.SIZE_EXPAND_FILL; add_child(_canvas)
	_point_panel=VBoxContainer.new(); add_child(_point_panel)
	var point_row: HFlowContainer=HFlowContainer.new(); _point_panel.add_child(point_row)
	label_for(point_row,"geometry.point")
	_point_name=LineEdit.new(); _point_name.max_length=16; _point_name.custom_minimum_size.x=70; point_row.add_child(_point_name)
	_point_x=coordinate_field(point_row,"X"); _point_y=coordinate_field(point_row,"Y")
	_apply_point_button=button(point_row,"geometry.apply_point",apply_point)
	_delete_point_button=button(point_row,"geometry.delete",delete_selection)
	var footer: HFlowContainer=HFlowContainer.new(); _build_panel.add_child(footer)
	_grid=check(footer,"visual.grid",bool(state["grid"]))
	_grid.toggled.connect(func(on: bool) -> void: cancel_pending(); remember(); state["grid"]=on; sync_source())
	_undo_button=button(footer,"geometry.undo",undo_edit)
	button(footer,"geometry.clear",clear_all)
	button(footer,"geometry.example",reset_example)
	# Source occupies its own view instead of squeezing/cropping the drawing.
	_source_panel=VBoxContainer.new(); _source_panel.size_flags_vertical=Control.SIZE_EXPAND_FILL; add_child(_source_panel)
	var source_hint: Label=Label.new(); source_hint.theme_type_variation=&"CaptionLabel"; source_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; NotLightL10n.bind_text(source_hint,"geometry.source_hint"); _source_panel.add_child(source_hint)
	_source=CodeEdit.new(); _source.theme_type_variation=&"NoteCodeEdit"; _source.custom_minimum_size.y=380; _source.size_flags_vertical=Control.SIZE_EXPAND_FILL; _source.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY; _source_panel.add_child(_source)
	if _source is CodeEdit:
		(_source as CodeEdit).gutters_draw_line_numbers = false
		(_source as CodeEdit).gutters_draw_bookmarks = false
		(_source as CodeEdit).gutters_draw_breakpoints_gutter = false
	_source.text_changed.connect(_source_changed)
	button(_source_panel,"geometry.restore_source",sync_source)
	_status=Label.new(); _status.theme_type_variation=&"CaptionLabel"; _status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; add_child(_status)
	_color_popover=BoardColorPopover.new(); _color_popover.theme=overlay.theme; overlay.add_child(_color_popover)
	_color_popover.color_committed.connect(func(value_color: Color) -> void: _color=value_color; update_color_button())
	overlay.resized.connect(func() -> void: _color_popover.update_viewport(overlay.size))
	update_color_button()
	if state["points"].is_empty(): _mode.select(1)
	refresh_quick_tools()
	sync_source(); show_tab(0)

func cancel_modal_input() -> bool:
	if is_instance_valid(_color_popover) and _color_popover.visible:
		_color_popover.hide_without_commit(); return true
	if mode()!="select" and not _selected.is_empty():
		cancel_pending(); return true
	return false

func configure_option(option: OptionButton) -> void:
	option.theme_type_variation=&"SettingsOptionButton"
	option.get_popup().theme=theme
	option.get_popup().theme_type_variation=&"NoteContextMenu"

func button(parent: Control,key: String,cb: Callable) -> Button:
	var b: Button=Button.new(); NotLightL10n.bind_text(b,key); parent.add_child(b); b.pressed.connect(cb); return b
func check(parent: Control,key: String,value: bool) -> CheckButton:
	var b: CheckButton=CheckButton.new(); b.theme_type_variation=&"GeometryToggle"; NotLightL10n.bind_text(b,key); b.button_pressed=value; parent.add_child(b); return b
func label_for(parent: Control,key: String) -> void:
	var title: Label=Label.new(); title.theme_type_variation=&"CaptionStrongLabel"; NotLightL10n.bind_text(title,key); parent.add_child(title)
func labeled_spin(parent: Control,key: String,low: float,high: float,step_value: float,value: float) -> SpinBox:
	var column: VBoxContainer=VBoxContainer.new(); parent.add_child(column); label_for(column,key)
	var field: SpinBox=SpinBox.new(); field.min_value=low; field.max_value=high; field.step=step_value; field.value=value; field.custom_minimum_size.x=100; column.add_child(field); return field
func open_color() -> void:
	var overlay: Control=_color_popover.get_parent() as Control
	var anchor: Rect2=_color_button.get_global_rect(); anchor.position-=overlay.global_position
	_color_popover.show_for(anchor,overlay.size,_color,false,NotLightL10n.text("drawing.color_label"),DrawingToolPalette.quick_color_presets(),false)
func update_color_button() -> void:
	var image: Image=Image.create_empty(20,20,false,Image.FORMAT_RGBA8); image.fill(_color)
	_color_button.icon=ImageTexture.create_from_image(image)
	_color_button.text=NotLightL10n.text("drawing.color_label")+"  #"+_color.to_html(false).to_upper()
func show_tab(index: int) -> void:
	if not _source_valid and index!=2:
		for i: int in range(_tabs.size()): _tabs[i].set_pressed_no_signal(i==2)
		return
	if _tab==2 and index!=2 and _source_baseline!=state: remember(_source_baseline)
	if index==2 and _tab!=2: _source_baseline=state.duplicate(true)
	if _tab!=index:
		if is_instance_valid(_color_popover): _color_popover.hide_without_commit()
		cancel_pending()
		if index==1: _mode.select(0)
		if index==2: _source_baseline=state.duplicate(true)
	_tab=index
	for i: int in range(_tabs.size()): _tabs[i].set_pressed_no_signal(i==index)
	_build_panel.visible=index==0; _style_panel.visible=index==1; _source_panel.visible=index==2; _canvas.visible=index!=2
	if index==1: load_element_style(_elements.selected)
	refresh_point_fields(); refresh_hint(); _canvas.queue_redraw()
func mode() -> String: return _modes[maxi(0,_mode.selected)]
func _tool_changed(_index: int) -> void:
	cancel_pending(); refresh_hint(); refresh_quick_tools()

func _select_mode(kind: String) -> void:
	var index: int = _modes.find(kind)
	if index < 0:
		return
	if _mode.selected != index:
		_mode.select(index)
	_tool_changed(index)

func refresh_quick_tools() -> void:
	for index: int in range(_quick_tools.size()):
		var kind: String = QUICK_MODES[index]
		_quick_tools[index].set_pressed_no_signal(kind == mode())
func selected_element() -> int:
	return _elements.selected-1 if _tab==1 else -1
func select_element(index: int) -> void:
	_elements.select(clampi(index+1,0,_elements.item_count-1)); load_element_style(_elements.selected); _canvas.queue_redraw()
func remember(snapshot: Dictionary = {}) -> void:
	var previous: Dictionary=state.duplicate(true) if snapshot.is_empty() else snapshot.duplicate(true)
	for id: String in _pending_points: previous["points"].erase(id)
	if _history.is_empty() or _history[-1]!=previous:
		if _history.size()>=24: _history.pop_front()
		_history.append(previous)
	if _undo_button!=null: _undo_button.disabled=false
func undo_edit() -> void:
	if not _pending_points.is_empty() or (mode()!="select" and not _selected.is_empty()): cancel_pending(); return
	if _history.is_empty(): return
	state=_history.pop_back(); _selected.clear(); sync_source(); fit_view()
func cancel_pending() -> void:
	var had_pending: bool=not _pending_points.is_empty() or not _selected.is_empty()
	for id: String in _pending_points: state["points"].erase(id)
	_pending_points.clear(); _selected.clear()
	if _canvas!=null: _canvas.update_geometry(); refresh_point_fields(); refresh_hint()
	if had_pending and _source_valid: changed.emit(state.duplicate(true))
func refresh_hint() -> void:
	if _tool_hint==null or _canvas==null: return
	var kind: String=mode()
	var step: int=_selected.size()
	var key: String="geometry.help_"+kind
	var values: Dictionary={"step":step+1,"total":int(COUNTS.get(kind,0)),"count":step}
	if kind in ["circle","arc","sector","angle","projection","intersection","bisector"]:
		key+="_"+str(mini(step,int(COUNTS.get(kind,1))-1))
	_tool_hint.text=NotLightL10n.text(key,values)
	_finish_button.visible=kind=="polygon"; _finish_button.disabled=step<3
	_cancel_button.visible=kind!="select" and kind!="point"; _cancel_button.disabled=step==0
	_undo_button.disabled=_history.is_empty() and _pending_points.is_empty() and (kind=="select" or step==0)
	_canvas.mouse_default_cursor_shape=Control.CURSOR_ARROW if kind=="select" else Control.CURSOR_CROSS
	refresh_quick_tools()

func next_id() -> String:
	for i: int in range(NotLightGeometryModel.MAX_POINTS):
		var id: String = String.chr(65+i%26)+(str(floori(float(i)/26.0)) if i>=26 else "")
		if not state["points"].has(id): return id
	return ""
func add_point(p: Vector2) -> void:
	var id: String=next_id()
	if id.is_empty() or not NotLightGeometryModel.number(p.x) or not NotLightGeometryModel.number(p.y):
		_status.text=NotLightL10n.text("geometry.limit"); _status.show(); return
	remember(); state["points"][id]=[p.x,p.y]; sync_source()
func add_construction_point(p: Vector2) -> void:
	var id: String=next_id()
	if id.is_empty() or not NotLightGeometryModel.number(p.x) or not NotLightGeometryModel.number(p.y):
		_status.text=NotLightL10n.text("geometry.limit"); _status.show(); return
	if state["elements"].size()>=NotLightGeometryModel.MAX_ELEMENTS:
		_status.text=NotLightL10n.text("geometry.limit"); _status.show(); return
	state["points"][id]=[p.x,p.y]; _pending_points.append(id); pick(id)
	_canvas.update_geometry()
func pick(id: String) -> void:
	if _selected.has(id):
		if mode()=="polygon" and _selected[0]==id and _selected.size()>=3: finish("polygon")
		return
	_selected.append(id)
	var kind: String=mode()
	var count: int=int(COUNTS.get(kind,0))
	if count>0 and _selected.size()==count: finish(kind)
	elif not _selected.is_empty(): changed.emit({})
	refresh_hint()
func finish_polygon() -> void:
	if mode()=="polygon" and _selected.size()>=3: finish("polygon")
func finish(kind: String) -> void:
	if kind in ["midpoint","projection","intersection","bisector"]:
		var id: String=next_id()
		if id.is_empty(): cancel_pending(); _status.text=NotLightL10n.text("geometry.limit"); _status.show(); return
		remember(); state["points"][id]={"kind":kind,"refs":_selected.duplicate()}
	elif state["elements"].size()<NotLightGeometryModel.MAX_ELEMENTS:
		remember()
		var item: Dictionary = {"kind":kind,"refs":_selected.duplicate()}
		item.merge(_creation_style,true)
		if kind=="angle" and not _creation_style_custom: item["measure"]=true
		state["elements"].append(item)
	else:
		cancel_pending(); _status.text=NotLightL10n.text("geometry.limit"); _status.show(); return
	_pending_points.clear(); _selected.clear(); sync_source(); _canvas.ensure_visible()
	_elements.select(0); refresh_style_actions()
func delete_selection() -> void:
	if _selected.is_empty(): return
	remember()
	var removed: Array[String]=_selected.duplicate()
	for iteration: int in range(state["points"].size()):
		for id: String in state["points"]:
			var p: Variant=state["points"][id]
			if p is Dictionary and not removed.has(id):
				for ref: String in p["refs"]:
					if removed.has(ref): removed.append(id); break
	for id: String in removed: state["points"].erase(id)
	var kept: Array=[]
	for item: Dictionary in state["elements"]:
		if NotLightGeometryModel.valid_refs(item["refs"],state["points"],2,64): kept.append(item)
	state["elements"]=kept; _selected.clear(); sync_source()
func clear_all() -> void:
	cancel_pending(); remember(); state=NotLightGeometryModel.empty(); state["grid"]=_grid.button_pressed; sync_source(); fit_view(); _mode.select(1); refresh_hint()
func reset_example() -> void:
	cancel_pending(); remember(); state=NotLightGeometryModel.normalize(NotLightGeometryModel.example()); sync_source(); fit_view(); _mode.select(0); refresh_hint()
func sync_source() -> void:
	_syncing_source=true
	_source.text=JSON.stringify(state,"  ")
	_syncing_source=false
	_grid.set_pressed_no_signal(bool(state["grid"]))
	_canvas.update_geometry()
	refresh_elements()
	refresh_point_fields()
	_source_valid=true; _status.text=""; _status.hide()
	refresh_hint()
	changed.emit(state.duplicate(true))
func _source_changed() -> void:
	if _syncing_source: return
	var parsed: Variant=NotLightJsonInput.parse(_source.text) if _source.text.length()<=131072 else null
	var clean: Dictionary=NotLightGeometryModel.normalize(parsed) if parsed is Dictionary else {}
	if clean.is_empty():
		_source_valid=false; _status.text=NotLightL10n.text("geometry.invalid"); _status.show(); changed.emit({}); return
	_source_valid=true; state=clean; _selected.clear(); _grid.set_pressed_no_signal(bool(state["grid"])); _canvas.update_geometry(true); refresh_elements(); refresh_point_fields(); _status.hide(); changed.emit(state.duplicate(true))


func fit_view() -> void:
	_canvas.update_geometry(true)

func coordinate_field(parent: Control,axis: String) -> SpinBox:
	var f: SpinBox=SpinBox.new()
	f.min_value=-100000; f.max_value=100000; f.step=0.001; f.prefix=axis+": "; f.custom_minimum_size.x=110
	parent.add_child(f)
	return f

func refresh_point_fields() -> void:
	if _point_name == null: return
	var id: String = _selected[0] if _selected.size()==1 and mode()=="select" and _tab==0 else ""
	_point_panel.visible=mode()=="select" and _tab==0 and not id.is_empty()
	_point_name.text=id
	var free: bool = not id.is_empty() and state["points"].get(id) is Array
	_point_x.editable=free; _point_y.editable=free
	_point_name.editable=not id.is_empty()
	_apply_point_button.disabled=id.is_empty(); _delete_point_button.disabled=id.is_empty()
	var p: Vector2=_canvas.points.get(id,Vector2.ZERO)
	_point_x.set_value_no_signal(p.x)
	_point_y.set_value_no_signal(p.y)

func apply_point() -> void:
	if _selected.size()!=1: return
	var old: String=_selected[0]
	var id: String=_point_name.text.strip_edges()
	if not NotLightGeometryModel.valid_id(id) or (id!=old and state["points"].has(id)):
		_status.text=NotLightL10n.text("geometry.invalid"); _status.show(); return
	remember()
	var value: Variant=state["points"][old]
	if value is Array: value=[_point_x.value,_point_y.value]
	state["points"].erase(old); state["points"][id]=value
	if id!=old:
		for key: String in state["points"]:
			var p: Variant=state["points"][key]
			if p is Dictionary: rename_refs(p["refs"],old,id)
		for item: Dictionary in state["elements"]: rename_refs(item["refs"],old,id)
	_selected.assign([id]); sync_source(); fit_view()

func rename_refs(refs: Array,old: String,id: String) -> void:
	for i: int in range(refs.size()):
		if refs[i]==old: refs[i]=id

func current_style() -> Dictionary:
	var index: int=_elements.selected-1
	var old: Dictionary=state["elements"][index] if index>=0 and index<state["elements"].size() else _creation_style
	var old_color: Color=Color.from_string(str(old.get("color","237f52ff")),Color("237f52"))
	var old_fill: Color=Color.from_string(str(old.get("fill","00000000")),Color.TRANSPARENT)
	var fill: Color=Color.TRANSPARENT
	if _fill.button_pressed:
		if old_fill.a>0 and old_color.is_equal_approx(_color): fill=old_fill
		else: fill=Color(_color,old_fill.a if old_fill.a>0 else 0.15)
	return {"color":_color.to_html(true),"fill":fill.to_html(true),"dashed":_dash.button_pressed,"measure":_measure.button_pressed,"right":bool(old.get("right",true)),"right_only":_right_only.button_pressed,"marks":int(_marks.value),"parallel":int(_parallel.value),"width":_width.value,"label":_label.text}

func refresh_elements() -> void:
	var old: int=_elements.selected
	_elements.clear()
	_elements.add_item(NotLightL10n.text("geometry.new_elements"),0)
	for i: int in range(state["elements"].size()):
		var item: Dictionary=state["elements"][i]
		var key: String="geometry."+str(item["kind"])
		_elements.add_item(NotLightL10n.text(key)+" · "+", ".join(PackedStringArray(item["refs"])),i+1)
	_elements.select(clampi(old,0,_elements.item_count-1))
	refresh_style_actions()

func refresh_style_actions() -> void:
	var existing: bool=_elements.selected>0
	NotLightL10n.bind_text(_apply_style_button,"geometry.apply_style" if existing else "geometry.use_style")
	_delete_element_button.disabled=not existing

func load_element_style(index: int) -> void:
	var item: Dictionary=state["elements"][index-1] if index>0 and index<=state["elements"].size() else _creation_style
	_color=Color.from_string(str(item.get("color","237f52ff")),Color("237f52")); update_color_button()
	refresh_style_actions(); _canvas.queue_redraw()
	_fill.button_pressed=Color.from_string(str(item.get("fill","00000000")),Color.TRANSPARENT).a>0
	_dash.button_pressed=bool(item.get("dashed",false)); _measure.button_pressed=bool(item.get("measure",false))
	_right_only.set_pressed_no_signal(NotLightGeometryModel.angle_right_only(item))
	_marks.value=float(item.get("marks",0)); _parallel.value=float(item.get("parallel",0)); _width.value=float(item.get("width",2)); _label.text=str(item.get("label",""))
	var kind: String=str(item.get("kind",""))
	var linear: bool=kind in ["segment","line","ray"]
	_fill.disabled=not kind.is_empty() and not (kind in ["polygon","circle","sector"])
	_measure.disabled=not kind.is_empty() and not linear and kind!="angle"
	_right_only.visible=kind.is_empty() or kind=="angle"
	_marks.editable=kind.is_empty() or linear or kind=="angle"
	_parallel.editable=kind.is_empty() or linear
	_label.editable=kind!="polygon"

func apply_element_style() -> void:
	var index: int=_elements.selected-1
	if index<0:
		_creation_style=current_style(); _creation_style_custom=true
		_status.text=NotLightL10n.text("geometry.style_saved"); _status.show(); return
	if index>=state["elements"].size(): return
	remember()
	var item: Dictionary=state["elements"][index]
	item.merge(current_style(),true)
	sync_source()

func delete_element() -> void:
	var index: int=_elements.selected-1
	if index<0 or index>=state["elements"].size(): return
	remember(); state["elements"].remove_at(index); sync_source(); select_element(-1)
