# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree

var failures: int=0
func _initialize() -> void: call_deferred("_run")
func check(value: bool,message: String) -> void:
	if not value:
		failures+=1; push_error(message)

func _run() -> void:
	NotLightL10n.initialize()
	var state: Dictionary=NotLightStereometryModel.example()
	check(not state.is_empty(),"Cube preset")
	if state.is_empty(): quit(1); return
	for kind: String in NotLightStereometryModel.PRESETS:
		var sample: Dictionary=NotLightStereometryModel.append_preset(NotLightStereometryModel.empty(),kind,6)
		check(not sample.is_empty(),"Preset: "+kind)
		if sample.is_empty(): continue
		var token: String=NotLightStereometryModel.token(sample)
		check(NotLightVisualObjects.clipboard_object(token).get("module_id","")==NotLightVisualObjects.STEREOMETRY_ID,"Clipboard: "+kind)
		var sample_card: NotLightStereometryRetainedCard=NotLightStereometryRetainedCard.new(); root.add_child(sample_card)
		sample_card.update_stereo(sample,Rect2(0,0,560,400),Vector2(560,400),0.0,1.0,false,1)
		await process_frame
		sample_card.free()
	var multi: Dictionary=NotLightStereometryModel.append_preset(state,"pyramid",4)
	check(multi.get("points",{}).size()==13,"Two bodies in one scene")
	check(NotLightVisualObjects.STEREOMETRY_ID=="notlight.native.stereometry" and not NotLightVisualObjects.is_native("notlight.stereometry"),"External namespace reserved")
	var groups: Array[Dictionary]=NotLightStereometryModel.bodies(multi)
	check(groups.size()==2,"Two independent face components")
	if groups.size()==2:
		var before: Vector3=NotLightStereometryModel.point(multi,groups[1]["seed"])
		var transformed: Dictionary=NotLightStereometryModel.transform_body_axes(multi,groups[0],Vector3(10,20,30),Vector3(2,1,1),90)
		check(not transformed.is_empty(),"Independent body transform")
		if not transformed.is_empty(): check(NotLightStereometryModel.point(transformed,groups[1]["seed"]).is_equal_approx(before),"Other solid unchanged")
		var deleted: Dictionary=NotLightStereometryModel.delete_body(multi,groups[0])
		check(NotLightStereometryModel.bodies(deleted).size()==1,"Delete one solid")
	var cut: Dictionary=NotLightStereometryModel.cut(state,["A","B","D1"])
	check(not cut.is_empty(),"Cube diagonal section")
	if not cut.is_empty():
		var last: Dictionary=cut["elements"].back()
		check(last["refs"].size()==4 and is_equal_approx(NotLightStereometryModel.area(cut,last["refs"]),36.0*sqrt(2.0)),"Exact diagonal section area")
	check(NotLightStereometryModel.cut(state,["A","B","A"]).is_empty(),"Reject degenerate plane")
	var mid: Dictionary=state.duplicate(true); mid["points"]["P"]=[0,-3,0]; mid["points"]["Q"]=[0,3,0]; mid["points"]["R"]=[0,0,6]
	var middle: Dictionary=NotLightStereometryModel.cut(mid,["P","Q","R","A"])
	check(not middle.is_empty(),"Plane through arbitrary construction points, explicit seed")
	if not middle.is_empty():
		var last: Dictionary=middle["elements"].back()
		check(last["refs"].size()==4 and is_equal_approx(NotLightStereometryModel.area(middle,last["refs"]),36.0),"Midplane area")
	var bad: Dictionary=state.duplicate(true); bad["points"]["A"]=[INF,0,0]
	check(NotLightStereometryModel.normalize(bad).is_empty(),"Reject nonfinite input")
	bad=state.duplicate(true); bad["elements"][0]["refs"][0]="Missing"
	check(NotLightStereometryModel.normalize(bad).is_empty(),"Reject unknown refs")
	bad=state.duplicate(true); bad["elements"].pop_back()
	check(NotLightStereometryModel.cut(bad,["A","B","D1"]).is_empty(),"Reject open mesh section")
	for perspective: bool in [false,true]:
		var next: Dictionary=state.duplicate(true); next["perspective"]=perspective
		var projected: Dictionary=NotLightStereometryRenderer.project(next,Rect2(0,0,560,400))
		check(projected.size()==8,"All vertices projected")
		for p: Vector3 in projected.values(): check(p.is_finite(),"Finite projection")
	var runtime: BoardRuntime=BoardRuntime.new()
	var command: CreateModuleCommand=NotLightVisualObjects.make_create(NotLightVisualObjects.STEREOMETRY_ID,state,Vector2.ZERO,runtime)
	check(runtime.commands.execute(command,runtime),"Create native stereo")
	var document: Dictionary=runtime.write_document(BoardDocumentSchema.make_empty())
	check(BoardDocumentSchema.collect_module_references(document).is_empty(),"No external dependency")
	var loaded: BoardRuntime=BoardRuntime.new(); loaded.load_document(document,runtime.export_stroke_payload())
	check(loaded.model.modules.get_state(command.created_entity_id)==runtime.model.modules.get_state(command.created_entity_id),"Serialization roundtrip")
	check(runtime.commands.undo(runtime) and runtime.commands.redo(runtime),"Undo/redo")
	var card: NotLightStereometryRetainedCard=NotLightStereometryRetainedCard.new(); root.add_child(card)
	var extent: Vector2=Vector2(560,400)
	card.update_stereo(state,Rect2(Vector2.ZERO,extent),extent,0,1.0,false,1)
	for i: int in range(100):
		var z: float=1.0+float(i)/80.0
		card.update_stereo(state,Rect2(Vector2(i,i),extent*z),extent,0.2,z,true,i+2)
	check(card.redraw_requests==1,"Retains projection while board camera moves")
	card.update_stereo(state,Rect2(Vector2.ZERO,extent*2.5),extent,0,2.5,false,104)
	check(card.redraw_requests==2,"Settled zoom refreshes density")
	card.free()
	var host: Control=Control.new(); host.theme=NotLightTheme.create_theme(); host.size=Vector2(960,820); root.add_child(host)
	var editor: NotLightStereometryEditor=NotLightStereometryEditor.new(); host.add_child(editor); editor.setup(state,host)
	editor._orbit(Vector2(30,10)); check(is_equal_approx(float(editor.state["yaw"]),20.0),"Inverted editor orbit")
	check(is_equal_approx(float(editor.state["pitch"]),30.0),"Inverted editor pitch")
	editor._source.text="{invalid"; editor._source_changed(); editor._parse_source(); check(not editor._valid,"Invalid source disables apply")
	editor._restore(); check(editor._valid,"Restore source")
	editor._tabs.current_tab=0
	await process_frame
	editor._preset_action(true)
	check(editor._groups.size()==2,"Editor add solid")
	editor._duplicate_body()
	check(editor._groups.size()==3,"Editor duplicate solid")
	var names: Dictionary=NotLightStereometryModel.display_labels(editor.state)
	var seen_names: Dictionary={}
	for ref: String in names:
		if editor.state["hidden_labels"].has(ref): continue
		check(not seen_names.has(names[ref]),"Unique visible caption across duplicated solids")
		seen_names[names[ref]]=true
	editor._undo_edit()
	check(editor._groups.size()==2,"Local editor undo")
	var normal_preview: float=editor._canvas.custom_minimum_size.y
	editor._set_expanded(true)
	check(not editor._controls_scroll.visible and editor._canvas.custom_minimum_size.y>normal_preview,"Larger preview hides controls and grows canvas")
	editor._select_tab(4)
	check(not editor._canvas.visible and editor._controls_scroll.visible,"Source has its own area")
	editor._select_tab(0)
	check(editor._canvas.visible and editor._tab_buttons[0].button_pressed,"Bodies restores preview and tab state")
	host.free()
	var label_layout: NotLightDiagramLabelLayout=NotLightDiagramLabelLayout.new(Rect2(0,0,500,300),14)
	label_layout.reserve(Rect2(230,130,40,40))
	check(not label_layout._free(Rect2(240,140,20,20)),"Reserved right angle marker")
	check(label_layout._free(Rect2(10,10,20,20)),"Available label position")
	label_layout.reserve_segment(Vector2(30,40),Vector2(220,230),3.0)
	check(not label_layout._stroke_free(Rect2(100,110,20,20)),"Diagonal is a label obstacle")
	check(label_layout._stroke_free(Rect2(100,180,20,20)),"Diagonal bounding box is not an obstacle")
	# Generate all three clipboard transports from the same mixed records.
	var entries: Array[Dictionary] = []
	var stream: PackedStringArray = []
	for model: Dictionary in [state, multi, cut, middle]:
		var raw: Dictionary = NotLightJsonInput.parse(NotLightStereometryModel.token(model))
		entries.append(raw)
	entries.append({"schema":"notlight.object","version":1,"module_id":NotLightVisualObjects.SHAPE_ID,"state":NotLightVisualObjects.default_shape("triangle")})
	entries.append({"schema":"notlight.object","version":1,"type":"formula","state":{"source_latex":"x^{2}+1"}})
	for entry: Dictionary in entries:
		stream.append(JSON.stringify(entry))
	var bundle: String = JSON.stringify({"schema":"notlight.objects","version":1,"objects":entries})
	var objects: Array[Dictionary]=NotLightVisualObjects.clipboard_objects(bundle)
	check(objects.size()==6,"Six mixed JSON entries")
	var consecutive: String="\n".join(stream)
	check(NotLightVisualObjects.clipboard_objects(consecutive)==objects,"Consecutive JSON equals envelope")
	var array_source: String=JSON.stringify(entries.slice(0,2))
	check(NotLightVisualObjects.clipboard_objects(array_source)==objects.slice(0,2) and objects.size()==6,"JSON array")
	check(NotLightVisualObjects.clipboard_objects(consecutive+"{broken").is_empty(),"Reject malformed tail atomically")
	check(NotLightVisualObjects.clipboard_objects(array_source+array_source).is_empty(),"Reject two arrays")
	check(NotLightVisualObjects.clipboard_objects(NotLightStereometryModel.token(state).replace("notlight.native.stereometry","notlight.stereometry")).is_empty(),"Do not hijack external JSON")
	for embedded: bool in [false,true]:
		var batch_runtime: BoardRuntime=BoardRuntime.new(); batch_runtime.is_embedded=embedded
		var batch: NotLightPasteJsonObjectsCommand=NotLightPasteJsonObjectsCommand.new(objects,Vector2.ZERO,batch_runtime)
		check(batch_runtime.commands.execute(batch,batch_runtime),"Batch insertion")
		check(batch.created_ids.size()==6,"All entries created")
		for i: int in range(batch.created_ids.size()):
			for j: int in range(i):
				check(not batch_runtime.model.transforms.get_bounds(batch.created_ids[i]).intersects(batch_runtime.model.transforms.get_bounds(batch.created_ids[j])),"Batch layout does not overlap")
		check(batch_runtime.commands.undo(batch_runtime),"Undo batch")
		for id: int in batch.created_ids: check(not batch_runtime.model.contains(id),"Undo all members")
		check(batch_runtime.commands.redo(batch_runtime),"Redo batch")
		for id: int in batch.created_ids: check(batch_runtime.model.contains(id),"Redo all members")
	for model: Dictionary in [multi, cut, middle]:
		var pasted: Dictionary = NotLightVisualObjects.clipboard_object(NotLightStereometryModel.token(model))
		var restored: Dictionary = pasted.get("state", {})
		var expected_model: Dictionary = NotLightStereometryModel.normalize(model)
		# JSON may round non-integral coordinates. Compare geometry at
		# Vector3 precision, and keep topology and metadata exact.
		check(restored.get("points", {}).size() == expected_model["points"].size(), "Solid vertex count")
		for ref: String in expected_model["points"]:
			check(restored.get("points", {}).has(ref) and NotLightStereometryModel.point(restored, ref).is_equal_approx(NotLightStereometryModel.point(expected_model, ref)), "Solid vertex " + ref)
		restored.erase("points")
		expected_model.erase("points")
		check(restored == expected_model, "Constructed solid roundtrip")
	if failures==0: print("NotLight stereometry smoke test passed.")
	quit(0 if failures==0 else 1)
