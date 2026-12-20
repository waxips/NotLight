# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree

var failures: int=0
func _initialize() -> void: call_deferred("_run")
func check(value: bool,message: String) -> void:
	if not value:
		failures+=1; push_error(message)

func _run() -> void:
	NotLightL10n.initialize()
	var state: Dictionary=NotLightChartModel.normalize(NotLightChartModel.example())
	check(not state.is_empty(),"Normalize chart")
	if state.is_empty(): quit(1); return
	for kind: String in NotLightChartModel.KINDS:
		var sample: Dictionary=state.duplicate(true); sample["kind"]=kind
		if kind=="scatter": sample["labels"]=["1","2.5","4","7","10"]
		check(NotLightChartModel.problem(sample).is_empty(),"Valid chart: "+kind)
		var token: String=NotLightChartModel.token(sample)
		check(not token.is_empty() and NotLightVisualObjects.clipboard_object(token).get("module_id","")==NotLightVisualObjects.CHART_ID,"Token: "+kind)
		var card: NotLightChartRetainedCard=NotLightChartRetainedCard.new(); root.add_child(card)
		card.update_chart(sample,Rect2(0,0,560,400),Vector2(560,400),0.0,1.0,false,1)
		await process_frame
		card.free()
	var bad: Dictionary=state.duplicate(true); bad["series"][0]["values"]=[1]
	check(NotLightChartModel.normalize(bad).is_empty(),"Reject mismatched data")
	bad=state.duplicate(true); bad["kind"]="pie"; bad["series"][0]["values"][0]=-1
	check(NotLightVisualObjects.normalized(NotLightVisualObjects.CHART_ID,bad).is_empty(),"Reject negative pie")
	var parsed: Dictionary=NotLightChartModel.parse_data("X\tSeries\n1\t-2.5\n2\t4",state)
	check(not parsed.is_empty() and parsed["series"][0]["values"]==[-2.5,4.0],"TSV import")
	check(not NotLightChartModel.parse_data("X,Series\n\"A,B\",2",state).is_empty(),"Quoted CSV import")
	check(not NotLightChartModel.parse_data("| X | Y |\n| --- | --- |\n| A | 2 |",state).is_empty(),"Markdown table import")
	var hist: Dictionary=NotLightChartModel.histogram([0.0,1.0,2.0,3.0,4.0],2)
	check(hist["values"]==[2.0,3.0],"Histogram includes right endpoint")
	check(is_equal_approx(NotLightChartModel.quantile([1,2,3,4],0.25),1.75),"Interpolated quartile")
	var token: String=NotLightChartModel.token(state)
	for source: String in ["# Test\n\n"+token,"| Chart | Value |\n| --- | --- |\n| "+token+" | Test |"]:
		var doc: NotLightRichContent=NotLightRichContent.from_source(source)
		check(doc!=null,"Chart rich content")
		if doc==null: continue
		var layout: NotLightRichLayout=NotLightRichLayout.new(); layout.build(doc)
		var found: bool=false
		for op: NotLightRichLayout.Op in layout.ops:
			if op.kind==&"chart": found=true
		check(found,"Chart layout op")
	var runtime: BoardRuntime=BoardRuntime.new()
	var command: CreateModuleCommand=NotLightVisualObjects.make_create(NotLightVisualObjects.CHART_ID,state,Vector2.ZERO,runtime)
	check(runtime.commands.execute(command,runtime),"Create chart")
	var document: Dictionary=runtime.write_document(BoardDocumentSchema.make_empty())
	check(BoardDocumentSchema.collect_module_references(document).is_empty(),"No external chart module")
	var loaded: BoardRuntime=BoardRuntime.new(); loaded.load_document(document,runtime.export_stroke_payload())
	check(loaded.model.modules.get_state(command.created_entity_id)==runtime.model.modules.get_state(command.created_entity_id),"Chart roundtrip")
	check(runtime.commands.undo(runtime) and runtime.commands.redo(runtime),"Chart undo redo")
	var card: NotLightChartRetainedCard=NotLightChartRetainedCard.new(); root.add_child(card)
	var extent: Vector2=Vector2(560,400)
	card.update_chart(state,Rect2(Vector2.ZERO,extent),extent,0,1.0,false,1)
	for i: int in range(100):
		var z: float=1.0+float(i)/80.0
		card.update_chart(state,Rect2(Vector2(i,i),extent*z),extent,0.2,z,true,i+2)
	check(card.redraw_requests==1,"Chart retains drawing during camera motion")
	card.update_chart(state,Rect2(Vector2.ZERO,extent*2.5),extent,0,2.5,false,104)
	check(card.redraw_requests==2,"Settled zoom updates chart density")
	card.free()
	var host: Control=Control.new(); host.theme=NotLightTheme.create_theme(); host.size=Vector2(960,820); root.add_child(host)
	var editor: NotLightChartEditor=NotLightChartEditor.new(); host.add_child(editor); editor.setup(state)
	editor._cell_changed("-12",1,1)
	check(editor._valid and editor.state["series"][0]["values"][0]==-12.0,"Live data edit")
	editor._cell_changed("oops",1,1); check(not editor._valid,"Invalid cell blocks apply")
	editor._cell_changed("24",1,1); editor._show_tab(2)
	editor._source.text="{invalid"; editor._source_changed(); editor._show_tab(0)
	check(not editor._valid and editor._tab==2,"Invalid source blocks tab change")
	editor._restore_source(); editor._show_tab(0)
	check(editor._valid and editor._tab==0,"Restore source")
	host.free()
	if failures==0: print("NotLight chart smoke test passed.")
	quit(0 if failures==0 else 1)
