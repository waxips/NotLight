# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree

var failures: int=0
func _initialize() -> void: call_deferred("_run")
func check(value: bool,message: String) -> void:
	if not value:
		failures+=1; push_error(message)
func _run() -> void:
	NotLightL10n.initialize()
	var state: Dictionary=NotLightTimelineModel.example()
	check(not state.is_empty(),"Timeline example")
	if state.is_empty(): quit(1); return
	var fixed: Vector2=NotLightTimelineModel.extent(state)
	var duplicate: Dictionary=state["events"][0].duplicate(true)
	state["events"].append(duplicate)
	check(NotLightTimelineModel.extent(state)==fixed,"Fixed viewport does not resize")
	state["mode"]="fit"; state["spacing"]="chronological"
	var layout: Dictionary=NotLightTimelineModel.layout(state)
	var cards: Array=layout["placements"]
	for i: int in range(cards.size()):
		var a: Dictionary=cards[i]
		for j: int in range(i+1,cards.size()):
			var b: Dictionary=cards[j]
			var ra: Rect2=Rect2(a["main"],a["cross"],layout["main"],layout["cross"])
			var rb: Rect2=Rect2(b["main"],b["cross"],layout["main"],layout["cross"])
			check(not ra.intersects(rb),"Timeline cards do not overlap")
	check(is_equal_approx(layout["window"],layout["length"]),"Fit includes all events")
	var token: String=NotLightTimelineModel.token(state)
	check(NotLightVisualObjects.clipboard_object(token).get("module_id","")==NotLightVisualObjects.TIMELINE_ID,"Timeline token")
	var rich: NotLightRichContent=NotLightRichContent.from_source("# Timeline\n\n"+token)
	var rich_layout: NotLightRichLayout=NotLightRichLayout.new(); rich_layout.build(rich)
	var found: bool=false
	for op: NotLightRichLayout.Op in rich_layout.ops:
		if op.kind==&"timeline": found=true
	check(found,"Rich layout timeline")
	var invalid: Dictionary=state.duplicate(true); invalid["events"][0]["end"]=-10
	check(NotLightTimelineModel.normalize(invalid).is_empty(),"Reject reversed period")
	var runtime: BoardRuntime=BoardRuntime.new()
	var cmd: CreateModuleCommand=NotLightVisualObjects.make_create(NotLightVisualObjects.TIMELINE_ID,state,Vector2.ZERO,runtime)
	check(runtime.commands.execute(cmd,runtime),"Create timeline")
	var document: Dictionary=runtime.write_document(BoardDocumentSchema.make_empty())
	check(BoardDocumentSchema.collect_module_references(document).is_empty(),"No external dependency")
	var loaded: BoardRuntime=BoardRuntime.new(); loaded.load_document(document,runtime.export_stroke_payload())
	check(loaded.model.modules.get_state(cmd.created_entity_id)==runtime.model.modules.get_state(cmd.created_entity_id),"Timeline roundtrip")
	check(runtime.commands.undo(runtime) and runtime.commands.redo(runtime),"Timeline undo and redo")
	var card: NotLightTimelineRetainedCard=NotLightTimelineRetainedCard.new(); root.add_child(card)
	var extent: Vector2=NotLightTimelineModel.extent(state)
	card.update_timeline(state,Rect2(Vector2.ZERO,extent),extent,0,1.0,false,1)
	for i: int in range(10): card.update_timeline(state,Rect2(Vector2(i,i),extent*1.1),extent,0,1.1,true,i+2)
	check(card.redraw_requests==1,"Retained timeline on camera motion")
	var block: Dictionary = {"kind":"rich-table", "source":"| A | B |\n| --- | --- |\n| One | Two |"}
	var first: Dictionary = NotLightTimelineRenderer.prepare_block(card, block)
	var second: Dictionary = NotLightTimelineRenderer.prepare_block(card, block)
	check(first.has("rich") and first.get("rich") == second.get("rich"), "Nested rich layout retained")
	await process_frame
	card.free()
	var host: Control=Control.new(); host.theme=NotLightTheme.create_theme(); host.size=Vector2(960,820); root.add_child(host)
	var editor: NotLightTimelineEditor=NotLightTimelineEditor.new(); host.add_child(editor); editor.setup(state)
	editor._add_event(); check(editor._valid and editor.state["events"].size()==state["events"].size()+1,"Editor event addition")
	editor._show_tab(2); editor._source.text="{invalid"; editor._source_changed(); editor._show_tab(0)
	check(not editor._valid and editor._tab==2,"Invalid source blocks apply")
	editor._restore_source(); check(editor._valid,"Restore source")
	host.free()
	if failures==0: print("NotLight timeline smoke test passed.")
	quit(0 if failures==0 else 1)
