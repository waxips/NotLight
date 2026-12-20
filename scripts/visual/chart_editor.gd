# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightChartEditor
extends VBoxContainer

signal changed(state: Dictionary)
var state: Dictionary = {}
var _rows: Array = []
var _tabs: Array[Button] = []
var _panels: Array[Control] = []
var _kind: OptionButton
var _canvas: ChartCanvas
var _grid: GridContainer
var _page_label: Label
var _prev: Button
var _next: Button
var _add_row: Button
var _remove_row: Button
var _add_series: Button
var _remove_series: Button
var _import: TextEdit
var _import_panel: VBoxContainer
var _source: CodeEdit
var _status: Label
var _hint: Label
var _series_styles: HFlowContainer
var _colors_label: Label
var _title: LineEdit
var _x_label: LineEdit
var _y_label: LineEdit
var _grid_toggle: CheckButton
var _legend_toggle: CheckButton
var _values_toggle: CheckButton
var _bins: SpinBox
var _bins_panel: HFlowContainer
var _page: int = 0
var _tab: int = 0
var _syncing: bool = false
var _valid: bool = true
const PAGE_SIZE: int = 8

class ChartCanvas extends Control:
	var state: Dictionary = {}
	func _ready() -> void:
		clip_contents=true
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _draw() -> void:
		NotLightChartRenderer.draw(self,Rect2(Vector2.ZERO,size),state)

func setup(value: Dictionary) -> void:
	state=NotLightChartModel.normalize(value)
	if state.is_empty(): state=NotLightChartModel.example()
	add_theme_constant_override("separation",8)
	var tabs: HBoxContainer=HBoxContainer.new(); add_child(tabs)
	var group: ButtonGroup=ButtonGroup.new()
	for key: String in ["chart.data","chart.appearance","visual.source"]:
		var tab: Button=_button(tabs,key,_show_tab.bind(_tabs.size()))
		tab.toggle_mode=true; tab.button_group=group; tab.size_flags_horizontal=Control.SIZE_EXPAND_FILL; _tabs.append(tab)
	var kind_row: HFlowContainer=HFlowContainer.new(); add_child(kind_row)
	_label(kind_row,"chart.kind")
	_kind=OptionButton.new(); _kind.theme_type_variation=&"SettingsOptionButton"; _kind.get_popup().theme=theme; _kind.get_popup().theme_type_variation=&"NoteContextMenu"
	_kind.custom_minimum_size.x=200
	for kind: String in NotLightChartModel.KINDS:
		var key: String = "chart.kind_"+kind
		_kind.add_item(NotLightL10n.text(key))
	kind_row.add_child(_kind); _kind.item_selected.connect(_kind_changed)
	var example_button: Button=_button(kind_row,"geometry.example",_example)
	NotLightL10n.bind_tooltip(example_button,"chart.example_hint")
	_hint=_label(self,"chart.hint_bar"); _hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_canvas=ChartCanvas.new(); _canvas.custom_minimum_size=Vector2(0,255); _canvas.size_flags_vertical=Control.SIZE_EXPAND_FILL; add_child(_canvas)
	var data: VBoxContainer=VBoxContainer.new(); add_child(data); _panels.append(data)
	var controls: HFlowContainer=HFlowContainer.new(); data.add_child(controls)
	_add_row=_button(controls,"chart.add_row",_change_rows.bind(1)); _remove_row=_button(controls,"chart.remove_row",_change_rows.bind(-1))
	_add_series=_button(controls,"chart.add_series",_change_series.bind(1)); _remove_series=_button(controls,"chart.remove_series",_change_series.bind(-1))
	_button(controls,"chart.paste_data",_toggle_import)
	var scroll: ScrollContainer=ScrollContainer.new(); scroll.custom_minimum_size.y=190; scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL; data.add_child(scroll)
	_grid=GridContainer.new(); _grid.add_theme_constant_override("h_separation",4); _grid.add_theme_constant_override("v_separation",3); _grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL; scroll.add_child(_grid)
	var pages: HBoxContainer=HBoxContainer.new(); data.add_child(pages)
	_prev=_button(pages,"chart.previous",_page_change.bind(-1)); _page_label=Label.new(); _page_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL; _page_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; pages.add_child(_page_label); _next=_button(pages,"chart.next",_page_change.bind(1))
	_import_panel=VBoxContainer.new(); data.add_child(_import_panel); _import_panel.hide()
	var hint: Label=_label(_import_panel,"chart.paste_hint"); hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_import=TextEdit.new(); _import.theme_type_variation=&"InspectorTextEdit"; _import.custom_minimum_size.y=110; _import_panel.add_child(_import)
	var import_actions: HFlowContainer=HFlowContainer.new(); _import_panel.add_child(import_actions)
	_button(import_actions,"chart.clipboard_data",func() -> void: _import.text=ClipboardService.read_text().left(65536))
	_button(import_actions,"chart.use_data",_apply_import).theme_type_variation=&"PrimaryButton"
	_button(import_actions,"chart.copy_data",func() -> void: ClipboardService.copy_text(NotLightChartModel.tsv(state)))
	var appearance: VBoxContainer=VBoxContainer.new(); add_child(appearance); _panels.append(appearance)
	_title=_field(appearance,"chart.heading","title")
	var axes: HFlowContainer=HFlowContainer.new(); appearance.add_child(axes)
	_x_label=_field(axes,"chart.x_label","x_label"); _y_label=_field(axes,"chart.y_label","y_label")
	var toggles: HFlowContainer=HFlowContainer.new(); appearance.add_child(toggles)
	_grid_toggle=_toggle(toggles,"visual.grid","grid"); _legend_toggle=_toggle(toggles,"chart.legend","legend"); _values_toggle=_toggle(toggles,"chart.values","values")
	_bins_panel=HFlowContainer.new(); appearance.add_child(_bins_panel); _label(_bins_panel,"chart.bins")
	_bins=SpinBox.new(); _bins.min_value=2; _bins.max_value=30; _bins.step=1; _bins.custom_minimum_size.x=100; _bins_panel.add_child(_bins); _bins.value_changed.connect(func(v: float) -> void: _setting("bins",int(v)))
	_colors_label=_label(appearance,"chart.colors")
	_series_styles=HFlowContainer.new(); appearance.add_child(_series_styles)
	var source_panel: VBoxContainer=VBoxContainer.new(); add_child(source_panel); _panels.append(source_panel)
	var source_hint: Label=_label(source_panel,"chart.source_hint"); source_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_source=CodeEdit.new(); _source.theme_type_variation=&"NoteCodeEdit"; _source.custom_minimum_size.y=340; _source.size_flags_vertical=Control.SIZE_EXPAND_FILL; _source.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY; source_panel.add_child(_source)
	_source.text_changed.connect(_source_changed)
	var source_actions: HFlowContainer=HFlowContainer.new(); source_panel.add_child(source_actions)
	_button(source_actions,"geometry.restore_source",_restore_source)
	_button(source_actions,"chart.copy_object",_copy_object)
	_status=_label(self,"chart.ready"); _status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_load_state(); _show_tab(0); _publish()

func _button(parent: Control,key: String,cb: Callable) -> Button:
	var b: Button=Button.new(); NotLightL10n.bind_text(b,key); parent.add_child(b); b.pressed.connect(cb); return b
func _label(parent: Control,key: String) -> Label:
	var l: Label=Label.new(); l.theme_type_variation=&"CaptionLabel"; NotLightL10n.bind_text(l,key); parent.add_child(l); return l
func _field(parent: Control,key: String,property: String) -> LineEdit:
	var col: VBoxContainer=VBoxContainer.new(); col.size_flags_horizontal=Control.SIZE_EXPAND_FILL; parent.add_child(col); _label(col,key)
	var f: LineEdit=LineEdit.new(); f.max_length=120 if property=="title" else 64; f.custom_minimum_size.x=150; col.add_child(f); f.text_changed.connect(func(v: String) -> void: _setting(property,v)); return f
func _toggle(parent: Control,key: String,property: String) -> CheckButton:
	var b: CheckButton=CheckButton.new(); b.theme_type_variation=&"GeometryToggle"; NotLightL10n.bind_text(b,key); parent.add_child(b); b.toggled.connect(func(v: bool) -> void: _setting(property,v)); return b
func _setting(key: String,value: Variant) -> void:
	if _syncing: return
	state[key]=value; _publish()
func _load_state() -> void:
	_syncing=true
	_rows=[]
	var header: Array=["X"]
	for item: Dictionary in state["series"]: header.append(item["name"])
	_rows.append(header)
	for i: int in range(state["labels"].size()):
		var row: Array=[state["labels"][i]]
		for item: Dictionary in state["series"]: row.append(str(item["values"][i]))
		_rows.append(row)
	_kind.select(NotLightChartModel.KINDS.find(state["kind"]))
	_title.text=state["title"]; _x_label.text=state["x_label"]; _y_label.text=state["y_label"]
	_grid_toggle.set_pressed_no_signal(state["grid"]); _legend_toggle.set_pressed_no_signal(state["legend"]); _values_toggle.set_pressed_no_signal(state["values"]); _bins.set_value_no_signal(state["bins"])
	_page=0; _rebuild_grid(); _rebuild_colors(); _syncing=false
func _clear_children(parent: Control) -> void:
	for child: Node in parent.get_children(): parent.remove_child(child); child.queue_free()
func _rebuild_grid() -> void:
	_clear_children(_grid); _grid.columns=_rows[0].size()
	var first: int=1+_page*PAGE_SIZE
	var last: int=mini(_rows.size(),first+PAGE_SIZE)
	for j: int in range(_rows[0].size()): _cell(0,j)
	for i: int in range(first,last):
		for j: int in range(_rows[0].size()): _cell(i,j)
	_page_label.text=NotLightL10n.text("chart.page",{"first":str(first),"last":str(last-1),"total":str(_rows.size()-1)})
	_prev.disabled=_page==0; _next.disabled=last>=_rows.size()
	_add_row.disabled=_rows.size()-1>=NotLightChartModel.MAX_ROWS; _remove_row.disabled=_rows.size()<=2
	_add_series.disabled=_rows[0].size()-1>=NotLightChartModel.MAX_SERIES; _remove_series.disabled=_rows[0].size()<=2
func _cell(i: int,j: int) -> void:
	var f: LineEdit=LineEdit.new(); f.custom_minimum_size.x=110 if j==0 else 86; f.size_flags_horizontal=Control.SIZE_EXPAND_FILL; f.max_length=64; f.text=_rows[i][j]; f.editable=i!=0 or j!=0
	if i==0: f.add_theme_color_override("font_color",NotLightTheme.semantic_color("accent"))
	f.text_changed.connect(_cell_changed.bind(i,j)); _grid.add_child(f)
func _cell_changed(v: String,i: int,j: int) -> void:
	if _syncing: return
	_rows[i][j]=v; _publish()
func _page_change(delta: int) -> void:
	_page=clampi(_page+delta,0,floori(float(_rows.size()-2)/PAGE_SIZE)); _rebuild_grid()
func _change_rows(delta: int) -> void:
	if delta>0 and _rows.size()-1<NotLightChartModel.MAX_ROWS:
		var row: Array=[str(_rows.size())]
		for j: int in range(1,_rows[0].size()): row.append("0")
		_rows.append(row); _page=floori(float(_rows.size()-2)/PAGE_SIZE)
	elif delta<0 and _rows.size()>2: _rows.pop_back(); _page=mini(_page,floori(float(_rows.size()-2)/PAGE_SIZE))
	_rebuild_grid(); _publish()
func _change_series(delta: int) -> void:
	if delta>0 and _rows[0].size()-1<NotLightChartModel.MAX_SERIES:
		_rows[0].append(str(_rows[0].size()))
		for i: int in range(1,_rows.size()): _rows[i].append("0")
	elif delta<0 and _rows[0].size()>2:
		for row: Array in _rows: row.pop_back()
	_rebuild_grid(); _publish(); _rebuild_colors()
func _rows_state() -> Dictionary:
	var next: Dictionary=state.duplicate(true); next["labels"]=[]; next["series"]=[]
	for j: int in range(1,_rows[0].size()):
		var c: String=state["series"][j-1]["color"] if j<=state["series"].size() else NotLightChartModel.PALETTE[j-1]
		next["series"].append({"name":_rows[0][j],"color":c,"values":[]})
	for i: int in range(1,_rows.size()):
		next["labels"].append(_rows[i][0])
		for j: int in range(1,_rows[i].size()):
			var v: String=str(_rows[i][j]).strip_edges().replace(",",".")
			if not v.is_valid_float(): return {}
			next["series"][j-1]["values"].append(v.to_float())
	return NotLightChartModel.normalize(next)
func _publish() -> void:
	if _syncing: return
	var clean: Dictionary=_rows_state()
	var error: String=NotLightChartModel.problem(clean)
	_valid=error.is_empty()
	if not clean.is_empty(): state=clean
	_status.text=NotLightL10n.text("chart.ready" if _valid else error)
	var hint_key: String = "chart.hint_"+str(state["kind"])
	_hint.text=NotLightL10n.text(hint_key)
	_bins_panel.visible=state["kind"]=="histogram"
	_legend_toggle.disabled=state["kind"] in ["heatmap","box","histogram"]
	_values_toggle.disabled=state["kind"] in ["radar","stack","box"]
	if _valid:
		_canvas.state=state.duplicate(true); _canvas.queue_redraw()
	changed.emit(state.duplicate(true) if _valid else {})
func _kind_changed(index: int) -> void:
	if _syncing: return
	state["kind"]=NotLightChartModel.KINDS[index]; _publish()
	if _tab==1: _rebuild_colors()
func _rebuild_colors() -> void:
	_clear_children(_series_styles)
	var radial: bool=state["kind"] in ["pie","donut"]
	_colors_label.text=NotLightL10n.text("chart.slice_colors" if radial else "chart.colors")
	if state["kind"]=="heatmap":
		_colors_label.hide(); return
	_colors_label.show()
	for i: int in range(mini(8,state["labels"].size()) if radial else state["series"].size()):
		var row: HBoxContainer=HBoxContainer.new(); _series_styles.add_child(row)
		var l: Label=Label.new(); l.text=str(state["labels"][i] if radial else state["series"][i]["name"]).left(18); row.add_child(l)
		var b: ColorPickerButton=ColorPickerButton.new(); b.color=NotLightChartModel.slice_color(state,i) if radial else Color(state["series"][i]["color"]); b.custom_minimum_size=Vector2(48,34); row.add_child(b)
		NotLightColorPickerStyle.configure_button_popup(b,600,true)
		b.color_changed.connect(func(c: Color) -> void:
			if radial: state["slice_colors"][i]=c.to_html(true)
			else: state["series"][i]["color"]=c.to_html(true)
			_publish())
func _example() -> void:
	var kind: String=state["kind"]; state=NotLightChartModel.example(); state["kind"]=kind
	if kind=="scatter": state["labels"]=["1","2.5","4","7","10"]
	_load_state(); _publish(); _restore_source()
func _toggle_import() -> void:
	_import_panel.visible=not _import_panel.visible
	if _import_panel.visible: _import.text=NotLightChartModel.tsv(state)
func _apply_import() -> void:
	var parsed: Dictionary=NotLightChartModel.parse_data(_import.text,state)
	if parsed.is_empty(): _status.text=NotLightL10n.text("chart.invalid"); return
	state=parsed; _load_state(); _publish(); _import_panel.hide()
func _show_tab(index: int) -> void:
	if index==2 and not _valid and _tab!=2:
		_tabs[_tab].set_pressed_no_signal(true); return
	if _tab==2 and index!=2 and not _valid:
		_tabs[2].set_pressed_no_signal(true); return
	_tab=index
	for i: int in range(_tabs.size()): _tabs[i].set_pressed_no_signal(i==index); _panels[i].visible=i==index
	_kind.disabled=index==2; _canvas.visible=index!=2
	if index==2: _restore_source()
	if index==1: _rebuild_colors()
func _restore_source() -> void:
	_syncing=true; _source.text=JSON.stringify(state,"  "); _syncing=false; _publish()
func _source_changed() -> void:
	if _syncing or _tab!=2: return
	var parsed: Variant=NotLightJsonInput.parse(_source.text) if _source.text.length()<=131072 else null
	var clean: Dictionary=NotLightChartModel.normalize(parsed) if parsed is Dictionary else {}
	if not NotLightChartModel.problem(clean).is_empty():
		_valid=false; _status.text=NotLightL10n.text("chart.invalid"); changed.emit({}); return
	state=clean; _load_state(); _publish()
func _copy_object() -> void:
	if _valid: ClipboardService.copy_text(JSON.stringify({"schema":"notlight.object","version":1,"module_id":"notlight.chart","state":state},"  "))
