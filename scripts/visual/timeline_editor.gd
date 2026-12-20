# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightTimelineEditor
extends VBoxContainer

signal changed(state: Dictionary)
var state: Dictionary={}
var _index: int=0
var _sync: bool=false
var _valid: bool=true
var _tab: int=0
var _tabs: Array[Button]=[]
var _panels: Array[Control]=[]
var _events: ItemList
var _event_fields: VBoxContainer
var _appearance: VBoxContainer
var _canvas: Preview
var _slider: HSlider
var _source: CodeEdit
var _status: Label
var _offset: float=0

class Preview extends Control:
	var state: Dictionary={}
	var offset: float=0
	var plan: Dictionary={}
	func _ready() -> void:
		clip_contents=true
		resized.connect(queue_redraw)
	func _draw() -> void:
		NotLightTimelineRenderer.draw(self,Rect2(Vector2.ZERO,size),state,offset,plan)

func setup(value: Dictionary) -> void:
	state=NotLightTimelineModel.normalize(value)
	if state.is_empty(): state=NotLightTimelineModel.example()
	var tabs: HBoxContainer=HBoxContainer.new(); add_child(tabs)
	var group: ButtonGroup=ButtonGroup.new()
	for key: String in ["timeline.events","chart.appearance","visual.source"]:
		var b: Button=_button(tabs,key,_show_tab.bind(_tabs.size())); b.toggle_mode=true; b.button_group=group; b.size_flags_horizontal=Control.SIZE_EXPAND_FILL; _tabs.append(b)
	_canvas=Preview.new(); _canvas.custom_minimum_size=Vector2(0,240); add_child(_canvas)
	_slider=HSlider.new(); _slider.step=1; _slider.value_changed.connect(_scroll); add_child(_slider)
	var data: VBoxContainer=VBoxContainer.new(); add_child(data); _panels.append(data)
	var row: HFlowContainer=HFlowContainer.new(); data.add_child(row)
	_button(row,"timeline.add",_add_event); _button(row,"timeline.duplicate",_duplicate); _button(row,"timeline.remove",_remove_event)
	_button(row,"timeline.up",_move.bind(-1)); _button(row,"timeline.down",_move.bind(1)); _button(row,"geometry.example",_example)
	_events=ItemList.new(); _events.theme_type_variation=&"NoteItemList"; _events.custom_minimum_size=Vector2(0,112); _events.item_selected.connect(_select); data.add_child(_events)
	_event_fields=VBoxContainer.new(); data.add_child(_event_fields)
	_appearance=VBoxContainer.new(); add_child(_appearance); _panels.append(_appearance)
	var source_panel: VBoxContainer=VBoxContainer.new(); add_child(source_panel); _panels.append(source_panel)
	_label(source_panel,"timeline.source_hint")
	_source=CodeEdit.new(); _source.theme_type_variation=&"NoteCodeEdit"; _source.custom_minimum_size.y=360; _source.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY; source_panel.add_child(_source); _source.text_changed.connect(_source_changed)
	var tools: HFlowContainer=HFlowContainer.new(); source_panel.add_child(tools)
	_button(tools,"timeline.restore",_restore_source); _button(tools,"timeline.copy",_copy)
	_status=_label(self,"timeline.hint"); _status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_rebuild(); _show_tab(0); _publish()

func _button(parent: Control,key: String,cb: Callable) -> Button:
	var b: Button=Button.new(); NotLightL10n.bind_text(b,key); b.pressed.connect(cb); parent.add_child(b); return b
func _label(parent: Control,key: String) -> Label:
	var l: Label=Label.new(); NotLightL10n.bind_text(l,key); l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; parent.add_child(l); return l
func _clear(parent: Control) -> void:
	for child: Node in parent.get_children(): parent.remove_child(child); child.queue_free()
func _field(parent: Control,key: String,value: String,cb: Callable,multiline: bool=false) -> void:
	_label(parent,key)
	if multiline:
		var edit: TextEdit=TextEdit.new(); edit.theme_type_variation=&"InspectorTextEdit"; edit.custom_minimum_size.y=86; edit.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY; edit.text=value; parent.add_child(edit); edit.text_changed.connect(func() -> void: cb.call(edit.text))
	else:
		var edit: LineEdit=LineEdit.new(); edit.text=value; parent.add_child(edit); edit.text_changed.connect(cb)
func _choice(parent: Control,key: String,options: Array[String],selected: int,cb: Callable) -> void:
	var row: HBoxContainer=HBoxContainer.new(); parent.add_child(row); _label(row,key)
	var field: OptionButton=OptionButton.new(); field.theme_type_variation=&"SettingsOptionButton"; field.get_popup().theme=theme; field.get_popup().theme_type_variation=&"NoteContextMenu"; field.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for option: String in options: field.add_item(NotLightL10n.text(option) if option.begins_with("timeline.") else option)
	field.select(clampi(selected,0,options.size()-1)); row.add_child(field); field.item_selected.connect(cb)
func _number(parent: Control,key: String,value: float,minimum: float,maximum: float,step: float,cb: Callable) -> void:
	var row: HBoxContainer=HBoxContainer.new(); parent.add_child(row); _label(row,key)
	var field: SpinBox=SpinBox.new(); field.min_value=minimum; field.max_value=maximum; field.step=step; field.value=value; field.size_flags_horizontal=Control.SIZE_EXPAND_FILL; row.add_child(field); field.value_changed.connect(cb)
func _toggle(parent: Control,key: String,field: String) -> void:
	var b: CheckButton=CheckButton.new(); NotLightL10n.bind_text(b,key); b.button_pressed=state[field]; parent.add_child(b); b.toggled.connect(func(v: bool) -> void: _setting(v,field))
func _color(parent: Control,key: String,value: String,cb: Callable) -> void:
	var row: HBoxContainer=HBoxContainer.new(); parent.add_child(row); _label(row,key)
	var b: ColorPickerButton=ColorPickerButton.new(); b.color=Color(value); b.custom_minimum_size=Vector2(100,34); row.add_child(b); b.color_changed.connect(func(v: Color) -> void: cb.call(v.to_html(true))); NotLightColorPickerStyle.configure_button_popup(b,720,true)

func _rebuild() -> void:
	_events.clear()
	for e: Dictionary in state["events"]: _events.add_item(str(e["date"])+"  ·  "+str(e["title"]))
	_index=clampi(_index,0,maxi(0,_events.item_count-1))
	if _events.item_count>0: _events.select(_index)
	_rebuild_event(); _rebuild_appearance()
func _track_options() -> Array[String]:
	var result: Array[String]=[]
	for name: String in state["tracks"]: result.append(name)
	return result
func _rebuild_event() -> void:
	_clear(_event_fields)
	if state["events"].is_empty(): _label(_event_fields,"timeline.empty"); return
	var e: Dictionary=state["events"][_index]
	_field(_event_fields,"timeline.date",e["date"],_event.bind("date"))
	_field(_event_fields,"timeline.heading",e["title"],_event.bind("title"))
	_field(_event_fields,"timeline.body",e["body"],_event.bind("body"),true)
	_number(_event_fields,"timeline.time",e["time"],-1e9,1e9,0.01,_event.bind("time"))
	_number(_event_fields,"timeline.end",e["end"],-1e9,1e9,0.01,_event.bind("end"))
	_choice(_event_fields,"timeline.track",_track_options(),e["track"],_event.bind("track"))
	_color(_event_fields,"chart.colors",e["color"],_event.bind("color"))
	var blocks: Array=e["blocks"]
	var info: Label=_label(_event_fields,"timeline.blocks_hint"); info.text+=" (%d/3)"%blocks.size()
	for i: int in range(blocks.size()):
		var row: HBoxContainer=HBoxContainer.new(); _event_fields.add_child(row)
		var l: Label=Label.new(); l.text=str(blocks[i]["kind"]); l.size_flags_horizontal=Control.SIZE_EXPAND_FILL; row.add_child(l)
		_button(row,"timeline.remove",_remove_block.bind(i))
	_button(_event_fields,"timeline.paste_block",_paste_block).disabled=blocks.size()>=3
func _rebuild_appearance() -> void:
	_clear(_appearance)
	_field(_appearance,"timeline.heading",state["title"],_setting.bind("title"))
	_choice(_appearance,"timeline.orientation",["timeline.horizontal","timeline.vertical"],0 if state["orientation"]=="horizontal" else 1,func(i: int) -> void: _setting("horizontal" if i==0 else "vertical","orientation"))
	_choice(_appearance,"timeline.mode",["timeline.scroll","timeline.fit"],0 if state["mode"]=="scroll" else 1,func(i: int) -> void: _setting("scroll" if i==0 else "fit","mode"))
	_choice(_appearance,"timeline.spacing",["timeline.even","timeline.chronological"],0 if state["spacing"]=="even" else 1,func(i: int) -> void: _setting("even" if i==0 else "chronological","spacing"))
	_field(_appearance,"timeline.tracks",", ".join(state["tracks"]),_tracks)
	_number(_appearance,"timeline.width",state["card_width"],180,520,10,_setting.bind("card_width"))
	_number(_appearance,"timeline.height",state["card_height"],130,460,10,_setting.bind("card_height"))
	_number(_appearance,"timeline.gap",state["gap"],12,100,2,_setting.bind("gap"))
	_number(_appearance,"timeline.scale",state["time_scale"],0.25,4,0.25,_setting.bind("time_scale"))
	_number(_appearance,"timeline.visible",state["visible_cards"],1,6,1,_setting.bind("visible_cards"))
	_number(_appearance,"timeline.viewport_length",state["viewport_length"],320,2600,20,_setting.bind("viewport_length"))
	_number(_appearance,"timeline.viewport_cross",state["viewport_cross"],240,1800,20,_setting.bind("viewport_cross"))
	_color(_appearance,"timeline.axis",state["axis_color"],_setting.bind("axis_color"))
	for f: String in ["show_dates","show_periods","show_tracks"]: _toggle(_appearance,"timeline."+f,f)
func _select(i: int) -> void:
	_index=i; _rebuild_event()
func _setting(value: Variant,key: String) -> void:
	state[key]=value; _publish()
func _event(value: Variant,key: String) -> void:
	if state["events"].is_empty(): return
	var e: Dictionary=state["events"][_index]; e[key]=value
	if key=="time" and e["end"]<value: e["end"]=value
	if key in ["title","date"]: _events.set_item_text(_index,str(e["date"])+"  ·  "+str(e["title"]))
	_publish()
func _tracks(value: String) -> void:
	var names: Array[String]=[]
	for entry: String in value.split(",",false):
		if not entry.strip_edges().is_empty() and names.size()<6: names.append(entry.strip_edges())
	if names.is_empty(): return
	state["tracks"]=names
	for e: Dictionary in state["events"]: e["track"]=mini(e["track"],names.size()-1)
	_rebuild_event(); _publish()
func _add_event() -> void:
	if state["events"].size()>=NotLightTimelineModel.MAX_EVENTS: return
	var t: float=0
	for e: Dictionary in state["events"]: t=maxf(t,e["time"]+1)
	state["events"].append({"time":t,"end":t,"track":0,"date":str(t),"title":NotLightL10n.text("timeline.new_event"),"body":"","color":"237f52ff","blocks":[]}); _index=state["events"].size()-1; _rebuild(); _publish()
func _duplicate() -> void:
	if state["events"].is_empty() or state["events"].size()>=NotLightTimelineModel.MAX_EVENTS: return
	state["events"].insert(_index+1,state["events"][_index].duplicate(true)); _index+=1; _rebuild(); _publish()
func _remove_event() -> void:
	if state["events"].is_empty(): return
	state["events"].remove_at(_index); _rebuild(); _publish()
func _move(delta: int) -> void:
	var next: int=_index+delta
	if next<0 or next>=state["events"].size(): return
	var e: Dictionary=state["events"].pop_at(_index); state["events"].insert(next,e); _index=next; _rebuild(); _publish()
func _remove_block(i: int) -> void:
	state["events"][_index]["blocks"].remove_at(i); _rebuild_event(); _publish()
func _paste_block() -> void:
	var raw: String=ClipboardService.read_text(); var obj: Dictionary=NotLightVisualObjects.clipboard_object(raw)
	var kinds: Dictionary={"notlight.chart":"chart","notlight.function_graph":"graph","notlight.geometry":"geometry","notlight.vector_shape":"shape"}
	var kind: String=kinds.get(obj.get("module_id",""),"")
	if state["events"][_index]["blocks"].size()>=3: return
	if kind.is_empty():
		var doc: NotLightRichContent=NotLightRichContent.from_source(raw) if raw.length()<=1600 and not raw.contains("notlight://") and not raw.strip_edges().begins_with("{") else null
		if doc==null: _status.text=NotLightL10n.text("timeline.invalid_block"); return
		state["events"][_index]["blocks"].append({"kind":"rich-table" if doc.is_table() else "rich-document","source":raw})
	else: state["events"][_index]["blocks"].append({"kind":kind,"state":obj["state"]})
	_rebuild_event(); _publish()
func _example() -> void:
	state=NotLightTimelineModel.example(); _index=0; _offset=0; _rebuild(); _publish()
func _scroll(value: float) -> void:
	_offset=value; _canvas.offset=value; _canvas.queue_redraw()
func _publish() -> void:
	var clean: Dictionary=NotLightTimelineModel.normalize(state)
	_valid=not clean.is_empty()
	if not _valid:
		_status.text=NotLightL10n.text("timeline.invalid"); changed.emit({}); return
	var plan: Dictionary=NotLightTimelineModel.layout(clean)
	_slider.max_value=maxf(0,float(plan["length"])-float(plan["window"])); _slider.visible=_tab!=2 and _slider.max_value>0
	_offset=clampf(_offset,0,_slider.max_value); _slider.set_value_no_signal(_offset)
	_canvas.state=clean; _canvas.plan=plan; _canvas.offset=_offset; _canvas.queue_redraw()
	_status.text=NotLightL10n.text("timeline.hint"); changed.emit(clean)
func _show_tab(index: int) -> void:
	if not _valid and _tab==2 and index!=2: _tabs[2].set_pressed_no_signal(true); return
	_tab=index
	for i: int in range(_tabs.size()): _tabs[i].set_pressed_no_signal(i==index); _panels[i].visible=i==index
	_canvas.visible=index!=2; _slider.visible=index!=2 and _slider.max_value>0
	if index==2: _restore_source()
	else: _rebuild()
func _restore_source() -> void:
	_sync=true; _source.text=JSON.stringify(state,"  "); _sync=false; _publish()
func _source_changed() -> void:
	if _sync: return
	var raw: Variant=NotLightJsonInput.parse(_source.text) if _source.text.length()<=131072 else null
	var clean: Dictionary=NotLightTimelineModel.normalize(raw) if raw is Dictionary else {}
	if clean.is_empty(): _valid=false; _status.text=NotLightL10n.text("timeline.invalid"); changed.emit({}); return
	state=clean; _publish()
func _copy() -> void:
	if _valid: ClipboardService.copy_text(JSON.stringify({"schema":"notlight.object","version":1,"module_id":"notlight.timeline","state":state},"  "))
