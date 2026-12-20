# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree

var failures: int = 0
func _initialize() -> void: call_deferred("_run")
func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)

func _run() -> void:
	NotLightL10n.initialize()
	var state: Dictionary = NotLightChessModel.example()
	var clean: Dictionary = NotLightChessModel.normalize(state)
	check(clean == state,"Starting FEN")
	var squares: PackedStringArray = NotLightChessModel.squares(str(state.fen).split(" ")[0])
	check(squares.size()==64 and squares[3]=="q" and squares[59]=="Q","Queen on d file")
	for invalid: String in ["9/8/8/8/8/8/8/8 w - - 0 1","8/8/8/8/8/8/8/44 w - - 0 1","8/8/8/8/8/8/8/8 z - - 0 1","8/8/8/8/8/8/8/8 w KKK - 0 1","8/8/8/8/8/8/8/8 w - e4 0 1"]:
		check(NotLightChessModel.normalize({"fen":invalid}).is_empty(),"Reject malformed FEN")
	var object: Dictionary = NotLightVisualObjects.clipboard_object(NotLightChessModel.clipboard(state))
	check(object.get("module_id","")==NotLightVisualObjects.CHESS_ID,"Clipboard roundtrip")
	var runtime: BoardRuntime = BoardRuntime.new()
	var command: CreateModuleCommand = NotLightVisualObjects.make_create(NotLightVisualObjects.CHESS_ID,state,Vector2.ZERO,runtime)
	check(runtime.commands.execute(command,runtime),"Create chess object")
	var document: Dictionary = runtime.write_document(BoardDocumentSchema.make_empty())
	check(BoardDocumentSchema.collect_module_references(document).is_empty(),"No external dependencies")
	var loaded: BoardRuntime = BoardRuntime.new()
	loaded.load_document(document,runtime.export_stroke_payload())
	check(loaded.model.modules.get_state(command.created_entity_id)==state,"Serialization roundtrip")
	check(runtime.commands.undo(runtime) and runtime.commands.redo(runtime),"Undo/redo")
	var view: NativeBoardView=NativeBoardView.new()
	root.add_child(view)
	view.configure_runtime(runtime)
	var toolbar: NotLightVisualContextTools=NotLightVisualContextTools.new()
	root.add_child(toolbar)
	toolbar.configure(view)
	toolbar.set_target(command.created_entity_id,NotLightVisualObjects.CHESS_ID)
	check(toolbar._chess_flip.visible,"Chess quick flip button visible")
	toolbar._chess_flip.pressed.emit()
	var flipped: Dictionary=runtime.model.modules.get_state(command.created_entity_id)
	check(flipped.get("orientation")=="black" and flipped.get("fen")==state["fen"],"Quick flip preserves position")
	check(runtime.commands.undo(runtime) and runtime.model.modules.get_state(command.created_entity_id)==state,"Undo quick flip")
	check(runtime.commands.redo(runtime) and runtime.model.modules.get_state(command.created_entity_id)==flipped,"Redo quick flip")
	check(NotLightChessModel.flipped(flipped)==state,"Double flip identity")
	toolbar.set_target(0,"")
	check(not toolbar._chess_flip.visible,"Flip hidden for non-chess targets")
	toolbar.free()
	view.free()
	for extent: Vector2 in [Vector2(80,100),Vector2(400,420),Vector2(900,200),Vector2(200,900)]:
		var rect: Rect2=Rect2(Vector2(15,20),extent)
		var layout: Dictionary=NotLightChessRenderer.card_layout(rect,true)
		var board: Rect2=layout.get("board",Rect2())
		check(board.has_area() and rect.encloses(board) and is_equal_approx(board.size.x,board.size.y),"Square chess layout inside arbitrary card")
	var preview: NotLightVisualPreview = NotLightVisualPreview.new()
	preview.module_id = NotLightVisualObjects.CHESS_ID
	preview.state = state
	preview.size = Vector2(400,420)
	root.add_child(preview)
	preview.queue_redraw()
	await process_frame
	preview.free()
	if failures > 0: quit(1); return
	print("NotLight chess smoke test passed.")
	quit()
