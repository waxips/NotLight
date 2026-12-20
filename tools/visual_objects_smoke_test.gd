# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree

var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _run() -> void:
	var graph: NotLightFunctionGraph = NotLightFunctionGraph.new()
	var expressions: Array[String] = ["x", "f(x)=x^3-3x", "y=\\frac{1}{x}", "sqrt(x)", "root(x;3)", "ln(x)", "log(8;2)", "sin(pi/2)", "abs(x)", "exp(x)"]
	var inputs: Array[float] = [2.0, 2.0, 2.0, 9.0, -8.0, 1.0, 0.0, 0.0, -4.0, 0.0]
	var outputs: Array[float] = [2.0, 2.0, 0.5, 3.0, -2.0, 0.0, 3.0, 1.0, 4.0, 1.0]
	for i: int in range(expressions.size()):
		check(graph.compile(expressions[i]), "Compile: " + expressions[i])
		check(is_equal_approx(graph.evaluate(inputs[i]), outputs[i]), "Evaluate: " + expressions[i])
	for source: String in ["x+y=4", "x+a", "f(2)=x", "root(x)", "sin(", "y=x>2"]:
		check(not graph.compile(source), "Reject: " + source)
	var state: Dictionary = NotLightVisualObjects.default_graph()
	state["expression"] = "1/x"
	check(graph.build(state), "Reciprocal graph")
	check(graph.curves.size() >= 2, "Two reciprocal branches")
	for curve: PackedVector2Array in graph.curves:
		check(curve[-1].x < 0.5 or curve[0].x > 0.5, "No line across reciprocal pole")
		for point: Vector2 in curve:
			check(point.is_finite() and point.y >= -0.00001 and point.y <= 1.00001, "Clipped finite geometry")
	state["expression"] = "tan(x)"
	check(graph.build(state) and graph.curves.size() >= 3, "Separated tangent branches")
	var offset_pole: Dictionary = NotLightVisualObjects.default_graph()
	offset_pole["expression"] = "1/x"
	offset_pole["x_min"] = -4.1
	offset_pole["x_max"] = 5.9
	offset_pole["y_min"] = -20.0
	offset_pole["y_max"] = 20.0
	check(graph.build(offset_pole) and graph.curves.size() >= 2, "Off-grid pole")
	for curve: PackedVector2Array in graph.curves:
		check(curve[-1].x < 0.41 or curve[0].x > 0.41, "No line across off-grid pole")
		for point: Vector2 in curve:
			check(absf(point.y - 0.5) > 0.00001, "Reciprocal has no zero")
	offset_pole["expression"] = "x"
	check(graph.build(offset_pole) and graph.curves.size() == 1, "Continuous root remains connected")
	var legacy: Dictionary = NotLightVisualObjects.default_graph()
	legacy.erase("show_formula")
	var legacy_encoded: String = JSON.stringify(legacy).to_utf8_buffer().hex_encode()
	check(bool(NotLightVisualObjects.graph_from_token(legacy_encoded).get("show_formula", false)), "Legacy graph title visible on board")
	check(not bool(NotLightVisualObjects.graph_from_token(legacy_encoded, true).get("show_formula", true)), "Legacy cell graph title hidden")
	var rect: Rect2 = Rect2(0, 0, 560, 400)
	var hidden: Dictionary = legacy.duplicate(true)
	hidden["show_formula"] = false
	check(NotLightVisualRenderer.graph_plot_rect(rect, hidden).size.y > NotLightVisualRenderer.graph_plot_rect(rect, legacy).size.y, "Hidden title frees plot space")
	var shape: Dictionary = NotLightVisualObjects.default_shape("polygon")
	shape["sides"] = 7
	check(NotLightVisualRenderer.shape_vertices(shape).size() == 7, "Seven vertices")
	var line: Dictionary = NotLightVisualObjects.default_shape("line")
	check(NotLightVisualRenderer.hit_shape(line, Vector2(100, 100), Vector2(50, 50), 2), "Hit line")
	check(not NotLightVisualRenderer.hit_shape(line, Vector2(100, 100), Vector2(8, 8), 2), "Reject empty corner")
	var circle: Dictionary = NotLightVisualObjects.default_shape("circle")
	circle["filled"] = false
	check(not NotLightVisualRenderer.hit_shape(circle, Vector2(100, 100), Vector2(50, 50), 2), "Empty circle interior")
	var drag: Rect2 = NotLightVisualObjects.shape_drag(Vector2(50, 80), Vector2(90, 100), shape, true, true)
	check(drag.get_center().is_equal_approx(Vector2(50, 80)) and is_equal_approx(drag.size.x, drag.size.y), "Centered proportional drag")
	line["line_span_y"] = 0.0
	var horizontal: PackedVector2Array = NotLightVisualRenderer.shape_vertices(line)
	check(is_equal_approx(horizontal[0].y, horizontal[1].y), "Horizontal line endpoints")
	var label_box: Rect2 = NotLightVisualRenderer.shape_label_rect(Rect2(20, 40, 260, 100), circle)
	check(label_box.get_center().is_equal_approx(Vector2(150, 90)), "Centered shape label")
	shape["label"] = "NotLight"
	state["x_min"] = -1.0
	state["x_max"] = 9.0
	var centered: Dictionary = NotLightVisualObjects.centered_graph(state)
	check(NotLightVisualObjects.graph_limits(centered).get_center().is_zero_approx(), "Center graph at origin")
	check(NotLightVisualObjects.graph_limits(centered).size.is_equal_approx(NotLightVisualObjects.graph_limits(state).size), "Center preserves zoom")
	var token: String = NotLightVisualObjects.graph_token(state)
	var parts: Array[Dictionary] = NotLightRichMarkup.segments(token)
	check(parts.size() == 1 and parts[0]["kind"] == &"graph", "Graph token recognition")
	if parts.size() == 1 and parts[0]["kind"] == &"graph":
		check(NotLightVisualObjects.graph_from_token(str(parts[0]["content"])) == NotLightVisualObjects.normalized(NotLightVisualObjects.GRAPH_ID, state), "Graph state transport")
	var rich: NotLightRichContent = NotLightRichContent.from_source("| Function | Plot |\n|---|---|\n| $x$ | " + token + " |")
	check(rich != null and rich.is_table(), "Graph inside native table")
	if rich != null:
		var layout: NotLightRichLayout = NotLightRichLayout.new()
		layout.build(rich)
		var graph_ops: int = 0
		for op: NotLightRichLayout.Op in layout.ops:
			if op.kind == &"graph": graph_ops += 1
		check(graph_ops == 1, "Graph layout operation")
		check(layout.prepare_math(null, 2) == 1, "Bounded embedded graph preparation")
		var initial_extent: float = layout._math_extent("x")
		layout.set_math_scale(8.0)
		check(layout._math_extent("x") > initial_extent, "Rich raster tier increases on zoom-in")
		layout.set_math_scale(0.25)
		check(layout._math_extent("x") <= initial_extent, "Rich raster tier decreases on zoom-out")
	var runtime: BoardRuntime = BoardRuntime.new()
	var a: CreateModuleCommand = NotLightVisualObjects.make_create(NotLightVisualObjects.SHAPE_ID, shape, Vector2(200, 200), runtime)
	var b: CreateModuleCommand = NotLightVisualObjects.make_create(NotLightVisualObjects.GRAPH_ID, state, Vector2(700, 200), runtime)
	check(runtime.commands.execute(a, runtime), "Shape creation")
	check(runtime.commands.execute(b, runtime), "Graph creation")
	var ids: PackedInt64Array = PackedInt64Array([a.created_entity_id, b.created_entity_id])
	check(runtime.commands.execute(ChangeBoardGroupCommand.new(ids, 0), runtime), "Group visual objects")
	var document: Dictionary = runtime.write_document(BoardDocumentSchema.make_empty())
	check(BoardDocumentSchema.collect_module_references(document).is_empty(), "No external module dependency")
	var loaded: BoardRuntime = BoardRuntime.new()
	loaded.load_document(document, runtime.export_stroke_payload())
	check(loaded.model.modules.get_state(ids[0]) == runtime.model.modules.get_state(ids[0]), "Shape state roundtrip")
	check(loaded.model.modules.get_state(ids[1]) == runtime.model.modules.get_state(ids[1]), "Graph state roundtrip")
	var plan: NotLightSpatialContentPlan = NotLightSpatialContentPlan.prepare(runtime, ids)
	check(plan.error_key.is_empty() and plan.place(runtime, false), "Visual group to embedded plan")
	if not plan.error_key.is_empty() or not plan.bounds.has_area():
		quit(1)
		return
	var command: NotLightSpatialContentCommand = NotLightSpatialContentCommand.new(plan, false)
	check(runtime.commands.execute(command, runtime), "Embedded creation")
	var child: BoardRuntime = NotLightBoardSpaceContent.load_runtime(runtime.model.modules.get_state(command.created_entity_id))
	check(child != null, "Read embedded visual objects")
	if child != null:
		check(child.model.modules.get_module_id(ids[0]) == NotLightVisualObjects.SHAPE_ID, "Embedded shape")
		check(child.model.modules.get_module_id(ids[1]) == NotLightVisualObjects.GRAPH_ID, "Embedded graph")
	check(runtime.commands.undo(runtime), "Undo transformation")
	check(runtime.commands.redo(runtime), "Redo transformation")
	var clip_state: Dictionary = NotLightGeometryModel.example()
	var clip_json: String = JSON.stringify({"schema":"notlight.object", "version":1, "module_id":NotLightVisualObjects.GEOMETRY_ID, "state":clip_state})
	check(NotLightVisualObjects.clipboard_object(clip_json).get("module_id", "") == NotLightVisualObjects.GEOMETRY_ID, "Geometry clipboard envelope")
	check(not NotLightVisualObjects.clipboard_object(NotLightGeometryModel.token(clip_state)).is_empty(), "Geometry token paste")
	check(not NotLightVisualObjects.clipboard_object(NotLightVisualObjects.graph_token(NotLightVisualObjects.default_graph())).is_empty(), "Graph token paste")
	check(NotLightVisualObjects.clipboard_object('{"schema":"notlight.object","version":1,"module_id":"external.script","state":{}}').is_empty(), "External clipboard module rejected")
	_test_geometry()
	_test_live_angles()
	_test_geometry_editor_and_retention()
	check(NotLightJsonInput.parse("{invalid") == null, "Invalid JSON is a validation result")
	check(NotLightJsonInput.parse("{\"ok\":true}") == {"ok":true}, "Valid JSON retained")
	if failures == 0: print("NotLight visual objects smoke test passed.")
	quit(0 if failures == 0 else 1)


func _test_geometry() -> void:
	var state: Dictionary = NotLightGeometryModel.normalize(NotLightGeometryModel.example())
	check(not state.is_empty(), "Geometry schema")
	if state.is_empty(): return
	var points: Dictionary = NotLightGeometryModel.resolve(state)
	check(points.get("M") == Vector2(3,0), "Midpoint resolution")
	state["points"]["C"] = [8.0,0.0]
	state["points"]["H"] = {"kind":"projection","refs":["B","A","C"]}
	state["points"]["D"] = {"kind":"bisector","refs":["A","B","C"]}
	state["points"]["Z"] = {"kind":"midpoint","refs":["Z","A"]}
	points = NotLightGeometryModel.resolve(state)
	check(points.get("M") == Vector2(4,0), "Dynamic midpoint")
	check(points.get("H") == Vector2(4,0), "Dynamic projection")
	check(points.get("D") == Vector2(4,0), "Angle bisector foot")
	check(not points.has("Z"), "Cyclic point safely unresolved")
	var token: String = NotLightGeometryModel.token(state)
	var parts: Array[Dictionary] = NotLightRichMarkup.segments(token)
	check(parts.size() == 1 and parts[0]["kind"] == &"geometry", "Geometry token recognition")
	if parts.size() != 1 or parts[0]["kind"] != &"geometry": return
	check(NotLightGeometryModel.from_token(str(parts[0]["content"])) == NotLightGeometryModel.normalize(state), "Geometry token roundtrip")
	var graph_token: String = NotLightVisualObjects.graph_token(NotLightVisualObjects.default_graph())
	for source: String in ["# Test\n\n"+token+"\n\n"+graph_token,"| Geometry | Plot |\n|---|---|\n| "+token+" | "+graph_token+" |"]:
		var doc: NotLightRichContent = NotLightRichContent.from_source(source)
		check(doc != null, "Mixed visual rich source")
		if doc == null: continue
		var layout: NotLightRichLayout = NotLightRichLayout.new()
		layout.build(doc)
		var kinds: Array[StringName] = []
		for op: NotLightRichLayout.Op in layout.ops: kinds.append(op.kind)
		check(kinds.has(&"geometry") and kinds.has(&"graph"), "Mixed visual rich layout")
	var runtime: BoardRuntime = BoardRuntime.new()
	var command: CreateModuleCommand = NotLightVisualObjects.make_create(NotLightVisualObjects.GEOMETRY_ID,state,Vector2(200,200),runtime)
	check(runtime.commands.execute(command,runtime), "Geometry creation")
	var document: Dictionary = runtime.write_document(BoardDocumentSchema.make_empty())
	check(BoardDocumentSchema.collect_module_references(document).is_empty(), "Geometry needs no external module")
	var loaded: BoardRuntime = BoardRuntime.new()
	loaded.load_document(document,runtime.export_stroke_payload())
	check(loaded.model.modules.get_state(command.created_entity_id) == runtime.model.modules.get_state(command.created_entity_id), "Geometry document roundtrip")
	check(runtime.commands.undo(runtime), "Undo geometry creation")
	check(runtime.commands.redo(runtime), "Redo geometry creation")


func _test_geometry_editor_and_retention() -> void:
	var state: Dictionary=NotLightGeometryModel.normalize(NotLightGeometryModel.example())
	var points: Dictionary=NotLightGeometryModel.resolve(state)
	var area: Rect2=NotLightGeometryRenderer.bounds(state,points)
	var card: NotLightGeometryRetainedCard=NotLightGeometryRetainedCard.new()
	root.add_child(card)
	var extent: Vector2=Vector2(560,400)
	card.update_card(state,points,area,Rect2(Vector2(50,60),extent),extent,0,1.0,false,1)
	check(card.redraw_requests==1,"Geometry initial retained draw")
	for i: int in range(120):
		var z: float=1.0+float(i)/80.0
		card.update_card(state,points,area,Rect2(Vector2(i*2,i),extent*z),extent,0.2,z,true,i+2)
	check(card.redraw_requests==1,"Geometry pan and zoom reuse retained draw")
	card.update_card(state,points,area,Rect2(Vector2.ZERO,extent*2.5),extent,0,2.5,false,123)
	check(card.redraw_requests==2,"Geometry settled zoom updates density once")
	var modified: Dictionary=state.duplicate(true)
	modified["points"]["A"]=[-1.0,0.0]
	var next_points: Dictionary=NotLightGeometryModel.resolve(modified)
	card.update_card(modified,next_points,NotLightGeometryRenderer.bounds(modified,next_points),Rect2(Vector2.ZERO,extent*2.5),extent,0,2.5,false,124)
	check(card.redraw_requests==3,"Geometry state change invalidates retained draw")
	card.free()
	var host: Control=Control.new()
	host.theme=NotLightTheme.create_theme()
	host.size=Vector2(960,720)
	root.add_child(host)
	var editor: NotLightGeometryEditor=NotLightGeometryEditor.new()
	editor.theme=host.theme
	host.add_child(editor)
	editor.setup(NotLightGeometryModel.empty(),host)
	editor._canvas.size=Vector2(640,420)
	check(editor.state["points"].is_empty() and editor.mode()=="point","New geometry starts with an empty editable canvas")
	editor._mode.select(editor._modes.find("circle"))
	editor._tool_changed(editor._mode.selected)
	editor.add_construction_point(Vector2(0,0))
	check(editor.state["points"].size()==1 and editor.state["elements"].is_empty(),"Circle first click creates center")
	editor.add_construction_point(Vector2(2,0))
	check(editor.state["points"].size()==2 and editor.state["elements"].size()==1,"Circle second click completes construction")
	if editor.state["elements"].size()==1:
		check(editor.state["elements"][0]["kind"]=="circle","Circle type created")
	editor.undo_edit()
	check(editor.state["points"].is_empty() and editor.state["elements"].is_empty(),"Undo removes circle and auto-created points together")
	editor.add_construction_point(Vector2(1,1))
	editor.cancel_pending()
	check(editor.state["points"].is_empty(),"Cancel incomplete construction removes temporary points")
	editor.show_tab(2)
	editor._source.text="{invalid"
	editor._source_changed()
	editor.show_tab(0)
	check(editor._tab==2 and not editor._source_valid,"Invalid source cannot silently leave the source tab")
	editor.sync_source()
	for i: int in range(4):
		editor._source.text="{invalid"
		editor._source_changed()
		editor.sync_source()
		check(editor._source_valid, "Repeated source replacement restores valid JSON")
	editor.show_tab(0)
	check(editor._tab==0 and editor._source_valid,"Restore valid source returns to canvas")
	host.free()


func _test_live_angles() -> void:
	var square: PackedVector2Array=PackedVector2Array([Vector2(0,-100),Vector2.ZERO,Vector2(100,0)])
	var oblique: PackedVector2Array=PackedVector2Array([Vector2(0,-100),Vector2.ZERO,Vector2(100,100)])
	var right: Dictionary={"right":true}
	var square_mark: Dictionary=NotLightGeometryRenderer.angle_geometry(square,right,1.0)
	check(not square_mark.is_empty() and bool(square_mark.get("right",false)),"Legacy perpendicular marker at 90 degrees")
	check(NotLightGeometryRenderer.angle_geometry(oblique,right,1.0).is_empty(),"Legacy perpendicular marker disappears after dragging")
	var live: Dictionary=NotLightGeometryRenderer.angle_geometry(oblique,{"right":true,"measure":true},1.0)
	check(not live.is_empty() and live.get("label")=="135.0°" and not bool(live.get("right",true)),"Measured angle remains live")
	check(not NotLightGeometryRenderer.angle_geometry(oblique,{"right":true,"right_only":false},1.0).is_empty(),"Explicit ordinary unlabeled arc")
	check(NotLightGeometryRenderer.angle_geometry(oblique,{"right_only":true,"measure":true},1.0).is_empty(),"Explicit conditional right angle")
	var degenerate: PackedVector2Array=PackedVector2Array([Vector2.ZERO,Vector2.ZERO,Vector2(100,0)])
	check(NotLightGeometryRenderer.angle_geometry(degenerate,{"measure":true},1.0).is_empty(),"No phantom arc for coincident points")
	var labels: NotLightDiagramLabelLayout=NotLightDiagramLabelLayout.new(Rect2(0,0,800,400),14,80.0)
	check(labels._max_leader<=56.0 and labels._max_leader<30.0,"Small construction limits leader length")
