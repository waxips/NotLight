# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightStereometryEditor
extends VBoxContainer

signal changed(state: Dictionary)
var state: Dictionary={}
var _canvas: StereoCanvas
var _source: CodeEdit
var _status: Label
var _preset: OptionButton
var _extent: SpinBox
var _yaw: HSlider
var _pitch: HSlider
var _zoom: HSlider
var _perspective: CheckButton
var _faces: CheckButton
var _labels: CheckButton
var _axes: CheckButton
var _hidden_edges: CheckButton
var _syncing: bool=false
var _valid: bool=true
var _timer: Timer
var _tabs: TabContainer
var _tab_buttons: Array[Button]=[]
var _view_controls: HFlowContainer
var _controls_scroll: ScrollContainer
var _hint: Label
var _overlay: Control
var _expanded: bool=false
var _expand_button: Button
var _color_popover: BoardColorPopover
var _color_target: StereoColorButton
var _body_select: OptionButton
var _groups: Array[Dictionary]=[]
var _body_fields: Array[SpinBox]=[]
var _scales: Array[SpinBox]=[]
var _rotation: SpinBox
var _body_name: LineEdit
var _body_color: StereoColorButton
var _body_opacity: SpinBox
var _point_select: OptionButton
var _xyz: Array[SpinBox]=[]
var _point_name: LineEdit
var _point_visible: CheckButton
var _construction_select: OptionButton
var _construction_type: OptionButton
var _construction_label: LineEdit
var _construction_measure: CheckButton
var _construction_color: StereoColorButton
var _construction_refs: Array[String]=[]
var _refs_status: Label
var _element_select: OptionButton
var _title_field: LineEdit
var _history: Array[Dictionary]=[]
var _undo: Button
var _body_actions: Array[Control]=[]

class StereoColorButton extends Button:
	var color: Color=Color.WHITE:
		set(value):
			color=value
			var image: Image=Image.create_empty(20,20,false,Image.FORMAT_RGBA8)
			image.fill(value)
			icon=ImageTexture.create_from_image(image)
			text="#"+value.to_html(false).to_upper()
	func _ready() -> void:
		color=color
		for role: String in ["icon_normal_color","icon_hover_color","icon_pressed_color","icon_focus_color"]: add_theme_color_override(role,Color.WHITE)

class StereoCanvas extends Control:
	signal orbit(delta: Vector2)
	signal pick(at: Vector2)
	signal zoom_by(factor: float)
	var state: Dictionary={}
	var selected: Array=[]
	var selected_faces: Array=[]
	var dragging: bool=false
	var moved: bool=false
	var start: Vector2
	func _ready() -> void:
		clip_contents=true
		mouse_filter=Control.MOUSE_FILTER_STOP
		resized.connect(queue_redraw)
		mouse_exited.connect(func() -> void: dragging=false)
	func _draw() -> void:
		NotLightStereometryRenderer.draw(self,Rect2(Vector2.ZERO,size),state,selected,selected_faces)
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
				zoom_by.emit(1.12 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.0/1.12); accept_event(); return
			if event.button_index==MOUSE_BUTTON_LEFT:
				if event.pressed:
					dragging=true; moved=false; start=event.position
				else:
					if dragging and not moved: pick.emit(event.position)
					dragging=false
				accept_event()
		elif event is InputEventMouseMotion and dragging:
			if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT): dragging=false; return
			if not moved and start.distance_to(event.position)>4.0: moved=true
			if moved: orbit.emit(event.relative)
			accept_event()
		elif event is InputEventMagnifyGesture:
			zoom_by.emit(event.factor); accept_event()

func setup(value: Dictionary, overlay: Control) -> void:
	_overlay=overlay
	state=NotLightStereometryModel.normalize(value)
	if state.is_empty(): state=NotLightStereometryModel.example()
	add_theme_constant_override("separation",8)
	var tab_strip: HFlowContainer=HFlowContainer.new(); add_child(tab_strip)
	var tab_group: ButtonGroup=ButtonGroup.new()
	for key: String in ["stereo.bodies","stereo.points","stereo.constructions","stereo.appearance","visual.source"]:
		var tab: Button=_button(tab_strip,key,_select_tab.bind(_tab_buttons.size()))
		tab.toggle_mode=true; tab.button_group=tab_group; tab.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		_tab_buttons.append(tab)
	_tab_buttons[0].set_pressed_no_signal(true)
	_controls_scroll=ScrollContainer.new(); _controls_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED; _controls_scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL; add_child(_controls_scroll)
	_tabs=TabContainer.new(); _tabs.tabs_visible=false; _tabs.use_hidden_tabs_for_min_size=false; _tabs.add_theme_stylebox_override("panel",StyleBoxEmpty.new()); _tabs.size_flags_horizontal=Control.SIZE_EXPAND_FILL; _tabs.size_flags_vertical=Control.SIZE_EXPAND_FILL; _controls_scroll.add_child(_tabs)
	_build_bodies(_tab("stereo.bodies"))
	_build_points(_tab("stereo.points"))
	_build_constructions(_tab("stereo.constructions"))
	_build_appearance(_tab("stereo.appearance"))
	var advanced: VBoxContainer=_tab("visual.source")
	var actions: HFlowContainer=HFlowContainer.new(); advanced.add_child(actions)
	_button(actions,"geometry.restore_source",_restore)
	_button(actions,"stereo.copy",_copy)
	_source=CodeEdit.new(); _source.theme_type_variation=&"NoteCodeEdit"; _source.custom_minimum_size.y=380; _source.size_flags_vertical=Control.SIZE_EXPAND_FILL; _source.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY; advanced.add_child(_source); _source.text_changed.connect(_source_changed)
	_view_controls=HFlowContainer.new(); add_child(_view_controls)
	_button(_view_controls,"stereo.reset_view",_reset_view); _button(_view_controls,"stereo.front",_camera_preset.bind(0.0,0.0)); _button(_view_controls,"stereo.side",_camera_preset.bind(90.0,0.0)); _button(_view_controls,"stereo.top",_camera_preset.bind(0.0,89.0))
	_perspective=_toggle(_view_controls,"stereo.perspective","perspective")
	_zoom=_slider(_view_controls,"stereo.zoom",0.35,3.0,"zoom",0.01)
	_undo=_button(_view_controls,"stereo.undo",_undo_edit)
	_button(_view_controls,"stereo.copy",_copy)
	_expand_button=_button(_view_controls,"stereo.expand_preview",_toggle_preview)
	_hint=_label(self,"stereo.hint"); _hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; _hint.theme_type_variation=&"CaptionLabel"
	_canvas=StereoCanvas.new(); _canvas.custom_minimum_size=Vector2(0,420); _canvas.size_flags_vertical=Control.SIZE_EXPAND_FILL; add_child(_canvas); _canvas.orbit.connect(_orbit); _canvas.pick.connect(_pick); _canvas.zoom_by.connect(_zoom_by)
	_status=_label(self,"stereo.ready"); _status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; _status.theme_type_variation=&"CaptionLabel"
	_color_popover=BoardColorPopover.new(); _color_popover.theme=overlay.theme; overlay.add_child(_color_popover)
	_color_popover.color_committed.connect(_commit_color)
	overlay.resized.connect(func() -> void: _color_popover.update_viewport(overlay.size); _fit_preview())
	_timer=Timer.new(); _timer.one_shot=true; _timer.wait_time=0.2; add_child(_timer); _timer.timeout.connect(_parse_source)
	_tabs.tab_changed.connect(_tab_changed)
	_fit_preview()
	_sync()

func _fit_preview() -> void:
	if not is_instance_valid(_overlay) or not is_instance_valid(_canvas): return
	var available: float=_overlay.size.y
	if available<100: available=820.0
	_canvas.custom_minimum_size.y=clampf(available*0.68,320.0,680.0) if _expanded else clampf(available*0.52,300.0,540.0)
	_controls_scroll.custom_minimum_size.y=clampf(available*0.57,300.0,560.0) if _tabs.current_tab==4 else clampf(available*0.19,140.0,220.0)

func _toggle_preview() -> void:
	_set_expanded(not _expanded)

func _set_expanded(value: bool) -> void:
	_expanded=value
	_controls_scroll.visible=not value
	_expand_button.text=NotLightL10n.text("stereo.show_controls" if value else "stereo.expand_preview")
	_fit_preview()

func _select_tab(index: int) -> void:
	if not _valid and index!=4:
		for i: int in range(_tab_buttons.size()): _tab_buttons[i].set_pressed_no_signal(i==4)
		return
	if _expanded: _set_expanded(false)
	_tabs.current_tab=index

func _open_color(target: StereoColorButton) -> void:
	_color_target=target
	var overlay: Control=_color_popover.get_parent() as Control
	var anchor: Rect2=target.get_global_rect(); anchor.position-=overlay.global_position
	_color_popover.show_for(anchor,overlay.size,target.color,true,NotLightL10n.text("drawing.color_label"),DrawingToolPalette.quick_color_presets(),false)

func _commit_color(value: Color) -> void:
	if is_instance_valid(_color_target): _color_target.color=value

func _setup_color(target: StereoColorButton) -> void:
	# Same board palette as Geometry, without an additional native popup.
	target.pressed.connect(_open_color.bind(target))

func _tab(key: String) -> VBoxContainer:
	var page: VBoxContainer=VBoxContainer.new(); page.add_theme_constant_override("separation",7); _tabs.add_child(page); _tabs.set_tab_title(_tabs.get_tab_count()-1,NotLightL10n.text(key)); return page

func _row(parent: Control) -> HFlowContainer:
	var row: HFlowContainer=HFlowContainer.new(); row.add_theme_constant_override("h_separation",7); row.add_theme_constant_override("v_separation",6); parent.add_child(row); return row

func _label(parent: Control,key: String) -> Label:
	var label: Label=Label.new(); label.theme_type_variation=&"CaptionStrongLabel"; NotLightL10n.bind_text(label,key); parent.add_child(label); return label

func _button(parent: Control,key: String,cb: Callable) -> Button:
	var button: Button=Button.new(); NotLightL10n.bind_text(button,key); parent.add_child(button); button.pressed.connect(cb); return button

func _spin(parent: Control,low: float,high: float,step: float,value: float=0.0) -> SpinBox:
	var field: SpinBox=SpinBox.new(); field.min_value=low; field.max_value=high; field.step=step; field.value=value; field.custom_minimum_size.x=92; parent.add_child(field); return field

func _slider(parent: Control,key: String,low: float,high: float,property: String,step: float=0.1) -> HSlider:
	_label(parent,key)
	var slider: HSlider=HSlider.new(); slider.min_value=low; slider.max_value=high; slider.step=step; slider.custom_minimum_size.x=120; parent.add_child(slider); slider.value_changed.connect(_set_view.bind(property)); return slider

func _toggle(parent: Control,key: String,property: String) -> CheckButton:
	var toggle: CheckButton=CheckButton.new(); toggle.theme_type_variation=&"GeometryToggle"; NotLightL10n.bind_text(toggle,key); parent.add_child(toggle); toggle.toggled.connect(_set_view.bind(property)); return toggle

func _configure_option(option: OptionButton) -> void:
	option.theme_type_variation=&"SettingsOptionButton"
	option.get_popup().theme=theme
	option.get_popup().theme_type_variation=&"NoteContextMenu"

func _preset_key(kind: String) -> String: return "stereo."+kind

func _build_bodies(page: VBoxContainer) -> void:
	var add: HFlowContainer=_row(page); _label(add,"stereo.new_body")
	_preset=OptionButton.new(); _configure_option(_preset); add.add_child(_preset)
	for kind: String in NotLightStereometryModel.PRESETS: _preset.add_item(NotLightL10n.text(_preset_key(kind)))
	_label(add,"stereo.size"); _extent=_spin(add,0.1,1000,0.1,6)
	var add_button: Button=_button(add,"stereo.append",_preset_action.bind(true)); add_button.theme_type_variation=&"PrimaryButton"
	_button(add,"stereo.replace",_preset_action.bind(false))
	var select: HFlowContainer=_row(page); _label(select,"stereo.selected_body")
	_body_select=OptionButton.new(); _configure_option(_body_select); _body_select.fit_to_longest_item=false; _body_select.custom_minimum_size.x=200; select.add_child(_body_select); _body_select.item_selected.connect(_body_selected)
	_body_name=LineEdit.new(); _body_name.max_length=64; _body_name.custom_minimum_size.x=125; NotLightL10n.bind_placeholder_text(_body_name,"stereo.body_name"); select.add_child(_body_name); _body_actions.append(_body_name); _body_name.text_submitted.connect(_rename_body)
	_body_actions.append(_button(select,"stereo.duplicate",_duplicate_body)); _body_actions.append(_button(select,"stereo.delete_body",_delete_body))
	var move: HFlowContainer=_row(page); _label(move,"stereo.center")
	for axis: String in ["X","Y","Z"]:
		var l: Label=Label.new(); l.text=axis; move.add_child(l)
		var field: SpinBox=_spin(move,-100000,100000,0.01); _body_fields.append(field); _body_actions.append(field)
	var transform: HFlowContainer=_row(page); _label(transform,"stereo.scale")
	for axis: String in ["X","Y","Z"]:
		var l: Label=Label.new(); l.text=axis; transform.add_child(l)
		var field: SpinBox=_spin(transform,0.01,100,0.01,1); _scales.append(field); _body_actions.append(field)
	_label(transform,"stereo.rotate_z"); _rotation=_spin(transform,-360,360,1,0); _body_actions.append(_rotation)
	_body_actions.append(_button(transform,"stereo.apply_transform",_apply_body))
	var style: HFlowContainer=_row(page); _label(style,"stereo.color")
	_body_color=StereoColorButton.new(); _body_color.custom_minimum_size.x=72; style.add_child(_body_color); _body_actions.append(_body_color); _setup_color(_body_color)
	_label(style,"stereo.opacity"); _body_opacity=_spin(style,0,1,0.05,0.15); _body_actions.append(_body_opacity)
	_body_actions.append(_button(style,"stereo.apply_style",_style_body))
	var hint: Label=_label(page,"stereo.body_hint"); hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; hint.theme_type_variation=&"CaptionLabel"

func _build_points(page: VBoxContainer) -> void:
	var row: HFlowContainer=_row(page); _label(row,"stereo.point")
	_point_select=OptionButton.new(); _configure_option(_point_select); _point_select.fit_to_longest_item=false; _point_select.custom_minimum_size.x=150; row.add_child(_point_select); _point_select.item_selected.connect(_point_selected)
	_point_name=LineEdit.new(); _point_name.max_length=32; _point_name.custom_minimum_size.x=100; NotLightL10n.bind_placeholder_text(_point_name,"stereo.display_name"); row.add_child(_point_name)
	_point_visible=CheckButton.new(); _point_visible.theme_type_variation=&"GeometryToggle"; NotLightL10n.bind_text(_point_visible,"stereo.show_point"); row.add_child(_point_visible)
	var xyz: HFlowContainer=_row(page)
	for axis: String in ["X","Y","Z"]:
		var l: Label=Label.new(); l.text=axis; xyz.add_child(l); _xyz.append(_spin(xyz,-100000,100000,0.001))
	_button(xyz,"stereo.apply_xyz",_apply_xyz); _button(xyz,"stereo.add_point",_add_point); _button(xyz,"stereo.delete_point",_delete_point)
	var hint: Label=_label(page,"stereo.point_hint"); hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; hint.theme_type_variation=&"CaptionLabel"

func _build_constructions(page: VBoxContainer) -> void:
	var tools: HFlowContainer=_row(page)
	_construction_type=OptionButton.new(); _configure_option(_construction_type); tools.add_child(_construction_type)
	for key: String in ["stereo.segment","stereo.dashed","stereo.vector","stereo.cut"]: _construction_type.add_item(NotLightL10n.text(key))
	_construction_type.item_selected.connect(func(_i: int) -> void: _clear_refs())
	_construction_select=OptionButton.new(); _configure_option(_construction_select); _construction_select.fit_to_longest_item=false; _construction_select.custom_minimum_size.x=120; tools.add_child(_construction_select)
	_button(tools,"stereo.add_ref",_add_selected_ref); _button(tools,"stereo.clear_refs",_clear_refs)
	_refs_status=_label(page,"stereo.construction_hint"); _refs_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var style: HFlowContainer=_row(page)
	_construction_label=LineEdit.new(); _construction_label.max_length=80; NotLightL10n.bind_placeholder_text(_construction_label,"stereo.display_name"); style.add_child(_construction_label)
	_construction_color=StereoColorButton.new(); _construction_color.color=Color("289f85"); _construction_color.custom_minimum_size.x=65; style.add_child(_construction_color); _setup_color(_construction_color)
	_construction_measure=CheckButton.new(); _construction_measure.theme_type_variation=&"GeometryToggle"; NotLightL10n.bind_text(_construction_measure,"stereo.measure"); _construction_measure.button_pressed=true; style.add_child(_construction_measure)
	var build: Button=_button(style,"stereo.create_construction",_create_construction); build.theme_type_variation=&"PrimaryButton"
	var existing: HFlowContainer=_row(page); _label(existing,"stereo.existing")
	_element_select=OptionButton.new(); _configure_option(_element_select); _element_select.fit_to_longest_item=false; _element_select.custom_minimum_size.x=190; existing.add_child(_element_select); _element_select.item_selected.connect(_element_selected)
	_button(existing,"stereo.apply_style",_style_element); _button(existing,"stereo.delete_construction",_delete_element)

func _build_appearance(page: VBoxContainer) -> void:
	_title_field=LineEdit.new(); _title_field.size_flags_horizontal=Control.SIZE_EXPAND_FILL; _title_field.custom_minimum_size.x=200; _title_field.max_length=120; NotLightL10n.bind_placeholder_text(_title_field,"stereo.scene_title"); page.add_child(_title_field); _title_field.text_submitted.connect(_set_title); _title_field.focus_exited.connect(func() -> void: _set_title(_title_field.text))
	var angles: HFlowContainer=_row(page)
	_yaw=_slider(angles,"stereo.yaw",0,359.9,"yaw"); _pitch=_slider(angles,"stereo.pitch",-89,89,"pitch")
	var options: HFlowContainer=_row(page)
	_faces=_toggle(options,"stereo.faces","faces"); _labels=_toggle(options,"stereo.labels","labels"); _axes=_toggle(options,"stereo.axes","axes"); _hidden_edges=_toggle(options,"stereo.hidden_edges","hidden_edges")

func _commit(next: Dictionary) -> bool:
	if not _valid: return false
	var clean: Dictionary=NotLightStereometryModel.normalize(next)
	if clean.is_empty(): _status.text=NotLightL10n.text("stereo.invalid"); return false
	_history.append(state.duplicate(true))
	if _history.size()>32: _history.pop_front()
	state=clean; _sync(); return true

func _undo_edit() -> void:
	if not _valid or _history.is_empty(): return
	state=_history.pop_back(); _construction_refs.clear(); _sync()

func _set_title(value: String) -> void:
	if _syncing or not _valid or value==state["title"]: return
	var next: Dictionary=state.duplicate(true); next["title"]=value; _commit(next)

func _preset_action(append: bool) -> void:
	if not _valid: return
	var base: Dictionary=state if append else NotLightStereometryModel.empty()
	var next: Dictionary=NotLightStereometryModel.append_preset(base,NotLightStereometryModel.PRESETS[_preset.selected],_extent.value)
	if next.is_empty(): _status.text=NotLightL10n.text("stereo.limit"); return
	if _commit(next): _body_select.select(_groups.size()-1); _body_selected(_body_select.selected)

func _set_view(value: Variant,key: String) -> void:
	if _syncing or not _valid: return
	state[key]=value; _sync(false)

func _orbit(delta: Vector2) -> void:
	if not _valid: return
	state["yaw"]=fposmod(float(state["yaw"])-delta.x*0.5,360.0)
	state["pitch"]=clampf(float(state["pitch"])+delta.y*0.5,-89,89)
	_sync(false)

func _zoom_by(factor: float) -> void:
	if not _valid: return
	state["zoom"]=clampf(float(state["zoom"])*factor,0.35,3.0); _sync(false)

func _camera_preset(yaw: float,pitch: float) -> void:
	if not _valid: return
	state["yaw"]=yaw; state["pitch"]=pitch; state["zoom"]=1.0; _sync(false)

func _reset_view() -> void: _camera_preset(35.0,25.0)

func _sync(update_source: bool=true) -> void:
	_syncing=true; _valid=true
	_yaw.set_value_no_signal(state["yaw"]); _pitch.set_value_no_signal(state["pitch"]); _zoom.set_value_no_signal(state["zoom"])
	_perspective.set_pressed_no_signal(state["perspective"]); _faces.set_pressed_no_signal(state["faces"]); _labels.set_pressed_no_signal(state["labels"]); _axes.set_pressed_no_signal(state["axes"]); _hidden_edges.set_pressed_no_signal(state["hidden_edges"])
	if update_source:
		_title_field.text=state["title"]; _source.text=JSON.stringify(state,"  "); _reload_lists()
	elif _tabs.current_tab==4: _source.text=JSON.stringify(state,"  ")
	_canvas.state=state; _refresh_selection()
	_status.text=NotLightL10n.text("stereo.ready")+" · "+str(state["points"].size())+" / "+str(state["elements"].size())
	_undo.disabled=_history.is_empty(); _syncing=false; changed.emit(state.duplicate(update_source))

func _tab_changed(index: int) -> void:
	if _expanded: _set_expanded(false)
	for i: int in range(_tab_buttons.size()): _tab_buttons[i].set_pressed_no_signal(i==index)
	_canvas.visible=index!=4; _view_controls.visible=index!=4; _hint.visible=index!=4
	_fit_preview()
	_controls_scroll.scroll_vertical=0
	if is_instance_valid(_color_popover): _color_popover.hide_without_commit()
	if _syncing: return
	if not _valid:
		if index!=4: _tabs.set_deferred("current_tab",4)
		return
	if index==4:
		_syncing=true; _source.text=JSON.stringify(state,"  "); _syncing=false
	_refresh_selection()

func _source_changed() -> void:
	if _syncing: return
	_valid=false; changed.emit({}); _timer.start()

func _parse_source() -> void:
	var raw: Variant=NotLightJsonInput.parse(_source.text) if _source.text.length()<=NotLightStereometryModel.MAX_SOURCE else null
	if raw is Dictionary and raw.get("schema","")=="notlight.object" and raw.get("module_id","")==NotLightStereometryModel.ID: raw=raw.get("state")
	var clean: Dictionary=NotLightStereometryModel.normalize(raw) if raw is Dictionary else {}
	if clean.is_empty(): _status.text=NotLightL10n.text("stereo.invalid"); return
	_valid=true
	if clean==state: _sync(false); return
	_commit(clean)

func _restore() -> void:
	_timer.stop(); _sync()

func _copy() -> void:
	if _valid:
		var token: String=NotLightStereometryModel.token(state)
		if not token.is_empty(): ClipboardService.copy_text(token)

func _reload_lists() -> void:
	var old_seed: String=""
	if _body_select.selected>=0 and _body_select.selected<_groups.size(): old_seed=_groups[_body_select.selected]["seed"]
	_groups=NotLightStereometryModel.bodies(state)
	_body_select.clear(); var body_index: int=0
	for i: int in range(_groups.size()):
		var group: Dictionary=_groups[i]
		var seed: String=group["seed"]
		var kind: String=state["body_types"].get(seed,"")
		var caption: String=state["body_names"].get(seed,NotLightL10n.text(_preset_key(kind)) if not kind.is_empty() else NotLightL10n.text("stereo.body"))
		_body_select.add_item(str(i+1)+" · "+caption+" · "+str(group["points"].size()))
		if group["seed"]==old_seed: body_index=i
	_body_select.select(body_index if not _groups.is_empty() else -1); _body_selected(_body_select.selected)
	var previous: String=_selected_ref(_point_select)
	_point_select.clear(); _construction_select.clear()
	var display_names: Dictionary=NotLightStereometryModel.display_labels(state)
	for key: String in state["points"]:
		var caption: String=str(display_names.get(key,key))
		var display: String=key if caption==key else caption+" · "+key
		for selector: OptionButton in [_point_select,_construction_select]:
			selector.add_item(display); selector.set_item_metadata(selector.item_count-1,key)
	_select_ref(_point_select,previous); _point_selected(_point_select.selected)
	var previous_element: int=_element_index()
	_element_select.clear()
	for i: int in range(state["elements"].size()):
		var item: Dictionary=state["elements"][i]
		if item["kind"]=="face": continue
		_element_select.add_item(NotLightL10n.text("stereo.cut" if item["kind"]=="section" else "stereo.segment")+" · "+" ".join(item["refs"])); _element_select.set_item_metadata(_element_select.item_count-1,i)
	for i: int in range(_element_select.item_count):
		if _element_select.get_item_metadata(i)==previous_element: _element_select.select(i); break
	for i: int in range(_construction_refs.size()-1,-1,-1):
		if not state["points"].has(_construction_refs[i]): _construction_refs.remove_at(i)
	_update_refs()

func _selected_ref(selector: OptionButton) -> String:
	return str(selector.get_item_metadata(selector.selected)) if selector.selected>=0 else ""

func _select_ref(selector: OptionButton,ref: String) -> void:
	for i: int in range(selector.item_count):
		if selector.get_item_metadata(i)==ref: selector.select(i); return
	if selector.item_count>0: selector.select(0)

func _group() -> Dictionary:
	return _groups[_body_select.selected] if _body_select.selected>=0 and _body_select.selected<_groups.size() else {}

func _body_selected(_index: int) -> void:
	var group: Dictionary=_group()
	for action: Control in _body_actions:
		if action is BaseButton: (action as BaseButton).disabled=group.is_empty()
		elif action is SpinBox: (action as SpinBox).editable=not group.is_empty()
		elif action is LineEdit: (action as LineEdit).editable=not group.is_empty()
	if group.is_empty(): _refresh_selection(); return
	var center: Vector3=NotLightStereometryModel.body_center(state,group)
	for i: int in range(3): _body_fields[i].set_value_no_signal(center[i])
	for field: SpinBox in _scales: field.set_value_no_signal(1.0)
	_rotation.set_value_no_signal(0.0)
	_body_name.text=state["body_names"].get(group["seed"],"")
	var face: Dictionary=state["elements"][group["faces"][0]]
	_body_color.color=Color.from_string(face["color"],Color("608ab8")); _body_opacity.set_value_no_signal(Color.from_string(face["fill"],Color.TRANSPARENT).a)
	_refresh_selection()

func _apply_body() -> void:
	var group: Dictionary=_group()
	if group.is_empty(): return
	var next: Dictionary=NotLightStereometryModel.transform_body_axes(state,group,Vector3(_body_fields[0].value,_body_fields[1].value,_body_fields[2].value),Vector3(_scales[0].value,_scales[1].value,_scales[2].value),_rotation.value)
	if not next.is_empty(): _set_body_name(next,group)
	_commit(next)

func _rename_body(_value: String) -> void:
	var group: Dictionary=_group()
	if group.is_empty(): return
	var next: Dictionary=state.duplicate(true); _set_body_name(next,group); _commit(next)

func _set_body_name(next: Dictionary,group: Dictionary) -> void:
	var name: String=_body_name.text.strip_edges()
	if name.is_empty(): next["body_names"].erase(group["seed"])
	else: next["body_names"][group["seed"]]=name

func _style_body() -> void:
	var group: Dictionary=_group()
	if group.is_empty(): return
	var next: Dictionary=state.duplicate(true)
	_set_body_name(next,group)
	for i: int in group["faces"]:
		next["elements"][i]["color"]=_body_color.color.to_html(true); next["elements"][i]["fill"]=Color(_body_color.color,_body_opacity.value).to_html(true)
	_commit(next)

func _delete_body() -> void:
	var group: Dictionary=_group()
	if not group.is_empty(): _commit(NotLightStereometryModel.delete_body(state,group))

func _duplicate_body() -> void:
	var group: Dictionary=_group()
	if group.is_empty(): return
	var next: Dictionary=state.duplicate(true); var right: float=-INF; var left: float=INF
	for ref: String in state["points"]: right=maxf(right,NotLightStereometryModel.point(state,ref).x)
	for ref: String in group["points"]: left=minf(left,NotLightStereometryModel.point(state,ref).x)
	var mapping: Dictionary={}; var offset: Vector3=Vector3(right-left+2,0,0)
	for ref: String in group["points"]:
		var id: String=_new_id(next,"P")
		if id.is_empty(): return
		mapping[ref]=id; next["points"][id]=NotLightStereometryModel.coords(NotLightStereometryModel.point(state,ref)+offset)
		next["point_names"][id]=state["point_names"].get(ref,ref)
		if state["hidden_labels"].has(ref): next["hidden_labels"].append(id)
	for i: int in group["faces"]:
		var face: Dictionary=state["elements"][i].duplicate(true)
		for j: int in range(face["refs"].size()): face["refs"][j]=mapping[face["refs"][j]]
		next["elements"].append(face)
	var new_seed: String=mapping[group["seed"]]
	if state["body_types"].has(group["seed"]): next["body_types"][new_seed]=state["body_types"][group["seed"]]
	if state["body_names"].has(group["seed"]): next["body_names"][new_seed]=state["body_names"][group["seed"]]
	if _commit(next): _body_select.select(_groups.size()-1); _body_selected(_body_select.selected)

func _new_id(next: Dictionary,prefix: String) -> String:
	for i: int in range(1,NotLightStereometryModel.MAX_POINTS+1):
		var key: String=prefix+str(i)
		if not next["points"].has(key): return key
	return ""

func _point_selected(_index: int) -> void:
	var ref: String=_selected_ref(_point_select)
	if ref.is_empty() or not state["points"].has(ref): return
	for i: int in range(3): _xyz[i].set_value_no_signal(state["points"][ref][i])
	_point_name.text=str(state["point_names"].get(ref,ref)); _point_visible.set_pressed_no_signal(not state["hidden_labels"].has(ref)); _refresh_selection()

func _apply_xyz() -> void:
	var ref: String=_selected_ref(_point_select)
	if ref.is_empty(): return
	var next: Dictionary=state.duplicate(true)
	next["points"][ref]=[_xyz[0].value,_xyz[1].value,_xyz[2].value]
	next["point_names"][ref]=_point_name.text.strip_edges() if not _point_name.text.strip_edges().is_empty() else ref
	next["hidden_labels"].erase(ref)
	if not _point_visible.button_pressed: next["hidden_labels"].append(ref)
	_commit(next)

func _add_point() -> void:
	var next: Dictionary=state.duplicate(true); var id: String=_new_id(next,"P")
	if id.is_empty(): return
	next["points"][id]=[_xyz[0].value,_xyz[1].value,_xyz[2].value]
	if _commit(next): _select_ref(_point_select,id); _point_selected(_point_select.selected)

func _delete_point() -> void:
	var ref: String=_selected_ref(_point_select)
	if ref.is_empty(): return
	for item: Dictionary in state["elements"]:
		if item["refs"].has(ref): _status.text=NotLightL10n.text("stereo.point_in_use"); return
	var next: Dictionary=state.duplicate(true); next["points"].erase(ref); next["point_names"].erase(ref); next["body_names"].erase(ref); next["body_types"].erase(ref); next["hidden_labels"].erase(ref); _commit(next)

func _pick(at: Vector2) -> void:
	if not _valid: return
	var ref: String=NotLightStereometryRenderer.pick(state,Rect2(Vector2.ZERO,_canvas.size),at)
	if _tabs.current_tab==0:
		for i: int in range(_groups.size()):
			if _groups[i]["points"].has(ref): _body_select.select(i); _body_selected(i); return
		var group_index: int=NotLightStereometryRenderer.pick_body(state,Rect2(Vector2.ZERO,_canvas.size),at,_groups)
		if group_index>=0: _body_select.select(group_index); _body_selected(group_index)
		return
	if ref.is_empty(): return
	if _tabs.current_tab==1: _select_ref(_point_select,ref); _point_selected(_point_select.selected)
	elif _tabs.current_tab==2: _add_ref(ref)

func _add_selected_ref() -> void: _add_ref(_selected_ref(_construction_select))

func _add_ref(ref: String) -> void:
	if not _valid or ref.is_empty(): return
	if _construction_refs.has(ref): _construction_refs.erase(ref)
	else:
		var count: int=4 if _construction_type.selected==3 else 2
		if _construction_refs.size()>=count: return
		_construction_refs.append(ref)
	_update_refs()

func _clear_refs() -> void:
	_construction_refs.clear(); _update_refs()

func _update_refs() -> void:
	if _refs_status==null: return
	_refs_status.text=NotLightL10n.text("stereo.construction_hint") if _construction_refs.is_empty() else " → ".join(_construction_refs)
	_refresh_selection()

func _create_construction() -> void:
	if not _valid: return
	var next: Dictionary=state.duplicate(true)
	if _construction_type.selected==3:
		# Optional fourth reference identifies the target solid.
		if _construction_refs.size()<3: _status.text=NotLightL10n.text("stereo.cut_invalid"); return
		next=NotLightStereometryModel.cut(state,_construction_refs)
		if next.is_empty(): _status.text=NotLightL10n.text("stereo.cut_invalid"); return
		var section: Dictionary=next["elements"].back(); section["label"]=_construction_label.text; section["measure"]=_construction_measure.button_pressed; section["color"]=_construction_color.color.to_html(true); section["fill"]=Color(_construction_color.color,0.22).to_html(true)
	else:
		if _construction_refs.size()!=2: _status.text=NotLightL10n.text("stereo.construction_hint"); return
		next["elements"].append({"kind":"segment","refs":Array(_construction_refs),"dashed":_construction_type.selected==1,"arrow":_construction_type.selected==2,"measure":_construction_measure.button_pressed,"color":_construction_color.color.to_html(true),"label":_construction_label.text})
	if _commit(next): _clear_refs()

func _element_index() -> int:
	return int(_element_select.get_item_metadata(_element_select.selected)) if _element_select.selected>=0 else -1

func _element_selected(_i: int) -> void:
	var index: int=_element_index()
	if index<0: return
	var item: Dictionary=state["elements"][index]
	_construction_color.color=Color.from_string(item["color"],Color("289f85")); _construction_label.text=item["label"]; _construction_measure.set_pressed_no_signal(item["measure"])

func _style_element() -> void:
	var index: int=_element_index()
	if index<0: return
	var next: Dictionary=state.duplicate(true); var item: Dictionary=next["elements"][index]
	item["label"]=_construction_label.text; item["measure"]=_construction_measure.button_pressed; item["color"]=_construction_color.color.to_html(true)
	if item["kind"]=="section": item["fill"]=Color(_construction_color.color,0.22).to_html(true)
	_commit(next)

func _delete_element() -> void:
	var index: int=_element_index()
	if index<0: return
	var next: Dictionary=state.duplicate(true); next["elements"].remove_at(index); _commit(next)

func _refresh_selection() -> void:
	if _canvas==null or _tabs==null or _point_select==null or _body_select==null: return
	var selected: Array=[]
	var selected_faces: Array=[]
	if _tabs.current_tab==0:
		var group: Dictionary=_group()
		selected_faces=group.get("faces",[])
		for ref: String in group.get("points",{}):
			if not state["hidden_labels"].has(ref): selected.append(ref)
	elif _tabs.current_tab==1:
		var ref: String=_selected_ref(_point_select)
		if not ref.is_empty(): selected.append(ref)
	elif _tabs.current_tab==2: selected=Array(_construction_refs)
	_canvas.selected=selected; _canvas.selected_faces=selected_faces; _canvas.queue_redraw()

func cancel_modal_input() -> bool:
	if is_instance_valid(_color_popover) and _color_popover.visible:
		_color_popover.hide_without_commit(); return true
	if _expanded:
		_set_expanded(false); return true
	if not _construction_refs.is_empty() and _tabs.current_tab==2:
		_clear_refs(); return true
	return false
