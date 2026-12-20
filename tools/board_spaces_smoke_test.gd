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
	var runtime: BoardRuntime = BoardRuntime.new()
	var a: CreateTextBlockCommand = CreateTextBlockCommand.new(Rect2(10, 10, 150, 50), "A")
	var b: CreateTextBlockCommand = CreateTextBlockCommand.new(Rect2(250, 10, 150, 50), "B")
	check(runtime.commands.execute(a, runtime), "Create A")
	check(runtime.commands.execute(b, runtime), "Create B")
	var ids: PackedInt64Array = PackedInt64Array([a.created_entity_id, b.created_entity_id])
	check(runtime.commands.execute(ChangeBoardGroupCommand.new(ids, 0), runtime), "Group")
	var group: int = runtime.groups.selected_group(ids)
	check(group > 0, "Whole group selection")
	check(runtime.groups.expand(PackedInt64Array([ids[0]])).size() == 2, "Expand group")
	var link: int = runtime.create_connector(ids[0], ids[1], ConnectorGeometry.ANCHOR_RIGHT, ConnectorGeometry.ANCHOR_LEFT, ConnectorStore.DEFAULT_COLOR, 2.0, PackedVector2Array([Vector2(200, 80)]))
	check(link > 0, "Connector")
	var before: Array[Rect2] = [runtime.model.get_entity_bounds(ids[0]), runtime.model.get_entity_bounds(ids[1])]
	var after: Array[Rect2] = [Rect2(before[0].position + Vector2(30, 40), before[0].size), Rect2(before[1].position + Vector2(30, 40), before[1].size)]
	var move: TransformEntitiesCommand = TransformEntitiesCommand.new(ids, before, after)
	move.before_routes = BoardGroupStore.capture_routes(runtime, ids)
	move.after_routes = BoardGroupStore.translated_routes(move.before_routes, Vector2(30, 40))
	check(runtime.commands.execute(move, runtime), "Move group")
	check(runtime.model.connectors.get_router_points(link) == PackedVector2Array([Vector2(230, 120)]), "Router move")
	check(runtime.commands.undo(runtime), "Move undo")
	check(runtime.model.connectors.get_router_points(link) == PackedVector2Array([Vector2(200, 80)]), "Router undo")
	check(runtime.commands.execute(ChangeBoardGroupCommand.new(PackedInt64Array([ids[0]]), 2), runtime), "Detach")
	check(runtime.groups.group_of(ids[1]) == 0, "Singleton hidden")
	check(runtime.commands.undo(runtime), "Detach undo")
	check(runtime.groups.selected_group(ids) == group, "Membership restored")
	var saved: Dictionary = runtime.write_document(BoardDocumentSchema.make_empty())
	var restored: BoardRuntime = BoardRuntime.new()
	restored.load_document(saved)
	check(restored.groups.selected_group(ids) == group, "Membership roundtrip")
	var snapshots: Array[BoardEntitySnapshot] = [BoardEntitySnapshot.capture(restored, ids[0]), BoardEntitySnapshot.capture(restored, ids[1]), BoardEntitySnapshot.capture(restored, link)]
	var paste: PasteBoardObjectsCommand = PasteBoardObjectsCommand.new(snapshots, Vector2(0, 100))
	check(restored.commands.execute(paste, restored), "Group paste")
	var copied_group: int = restored.groups.selected_group(paste.created_selectable_ids)
	check(copied_group > 0 and copied_group != group, "Group ID remapped")
	check(restored.commands.undo(restored), "Paste undo")
	check(restored.commands.redo(restored), "Paste redo")
	var child: BoardRuntime = NotLightBoardSpaceContent.load_runtime(NotLightBoardSpaceContent.make_embedded())
	check(child != null and child.is_embedded, "Embedded runtime")
	if child != null:
		check(child.commands.execute(PasteBoardObjectsCommand.new(snapshots, Vector2.ZERO), child), "Cross scope paste")
		var state: Dictionary = NotLightBoardSpaceContent.write_state(child, {"zoom": 1.0, "camera_position": {"x": 0.0, "y": 0.0}}, NotLightBoardSpaceContent.make_embedded(), null)
		check(not state.is_empty(), "Embedded serialization")
		var reloaded: BoardRuntime = NotLightBoardSpaceContent.load_runtime(state)
		check(reloaded != null and reloaded.model.text_blocks.entity_ids.size() == 2, "Embedded roundtrip")
	_test_embedded_media_and_rich()
	_test_panel_geometry()
	_test_embedded_context_actions()
	_test_color_picker_popup()
	check(NotLightBoardSpaceContent.encode_bytes(PackedByteArray()).is_empty(), "Empty stroke encoding")
	check(NotLightBoardSpaceContent.decode_bytes([], 32).is_empty(), "Empty stroke decoding")
	check(NotLightBoardSpaceContent.decode_bytes(NotLightBoardSpaceContent.encode_bytes(PackedByteArray([0, 1, 255])), 32) == PackedByteArray([0, 1, 255]), "Stroke byte transport")
	if failures == 0:
		print("NotLight board spaces and groups smoke test passed.")
	quit(0 if failures == 0 else 1)


func _test_embedded_media_and_rich() -> void:
	var child: BoardRuntime = NotLightBoardSpaceContent.load_runtime(NotLightBoardSpaceContent.make_embedded())
	check(child != null, "Extended embedded runtime")
	if child == null:
		return
	var table: NotLightRichCommand = NotLightRichCommand.new("| x | y |\n| --- | --- |\n| 2 | $x^2$ |", Rect2(0, 0, 300, 180), 1, true)
	var doc: NotLightRichCommand = NotLightRichCommand.new("# Sample\n\nMath $x^2$", Rect2(320, 0, 300, 180), 2)
	var image: CreateImageCommand = CreateImageCommand.new(Rect2(0, 200, 200, 150), "embedded-image", Vector2i(640, 480), 3)
	var pdf: CreatePdfCommand = CreatePdfCommand.new(Rect2(210, 200, 150, 200), "embedded-pdf", 3, Vector2i(595, 842), 4)
	var video: CreateVideoCommand = CreateVideoCommand.new(Rect2(370, 200, 240, 160), "embedded-video", Vector2i(640, 480), 10.0, 5)
	var audio: CreateAudioCommand = CreateAudioCommand.new(Rect2(0, 420, 200, 80), "embedded-audio", 10.0, 6)
	for command: BoardCommand in [table, doc, image, pdf, video, audio]:
		check(child.commands.execute(command, child), "Create supported embedded object")
	var prohibited: CreateModuleCommand = CreateModuleCommand.new(Rect2(0, 0, 300, 180), NotLightBoardSpaceContent.EMBEDDED_ID, 1, NotLightBoardSpaceContent.make_embedded())
	check(not child.commands.execute(prohibited, child), "Reject nested embedded board")
	var reference: CreateModuleCommand = CreateModuleCommand.new(Rect2(0, 0, 300, 180), NotLightBoardSpaceContent.REFERENCE_ID, 1, {"board_id": "other"})
	check(not child.commands.execute(reference, child), "Reject nested reference")
	check(not NotLightBoardSpaceContent.allows_entity(BoardEntityTypes.MODULE, {"module_id": "third.party"}), "Reject executable module")
	check(not NotLightBoardSpaceContent.allows_entity(BoardEntityTypes.NOTE_PORTAL, {}), "Reject note portal")
	var state: Dictionary = NotLightBoardSpaceContent.write_state(child, {"zoom": 1.0, "camera_position": {"x": 0.0, "y": 0.0}}, NotLightBoardSpaceContent.make_embedded(), null)
	check(not state.is_empty(), "Save mixed child document")
	var restored: BoardRuntime = NotLightBoardSpaceContent.load_runtime(state)
	check(restored != null, "Restore mixed child document")
	if restored == null:
		return
	check(restored.model.modules.size() == 2, "Restore document and table")
	check(restored.model.images.size() == 1 and restored.model.pdfs.size() == 1 and restored.model.videos.size() == 1 and restored.model.audios.size() == 1, "Restore all four media stores")
	var parent: BoardRuntime = BoardRuntime.new()
	var child_doc: Dictionary = state.get("document", {}) as Dictionary
	var refs: PackedStringArray = BoardDocumentSchema.collect_asset_references(child_doc)
	check(refs.size() == 4, "Child asset closure")
	var space: CreateModuleCommand = CreateModuleCommand.new(Rect2(10, 10, 640, 420), NotLightBoardSpaceContent.EMBEDDED_ID, 1, state, "Mixed", refs)
	check(parent.commands.execute(space, parent), "Persist parent envelope")
	var saved: Dictionary = parent.write_document(BoardDocumentSchema.make_empty())
	check(BoardDocumentSchema.collect_asset_references(saved).size() == 4, "Parent asset closure")
	var remapped: Dictionary = BoardDocumentSchema.remap_asset_references(saved, {"embedded-image": "new-image"})
	check(BoardDocumentSchema.collect_asset_references(remapped).has("new-image") and not BoardDocumentSchema.collect_asset_references(remapped).has("embedded-image"), "Remap nested media references")
	var parent2: BoardRuntime = BoardRuntime.new()
	parent2.load_document(remapped)
	var remapped_child: BoardRuntime = NotLightBoardSpaceContent.load_runtime(parent2.model.modules.get_state(space.created_entity_id))
	check(remapped_child != null, "Remapped child loads")
	if remapped_child != null:
		check(remapped_child.model.images.get_asset_id(image.created_entity_id) == "new-image", "Nested image asset remapped")
	var bad_snapshot: BoardEntitySnapshot = BoardEntitySnapshot.capture(parent, space.created_entity_id)
	var bad_snapshots: Array[BoardEntitySnapshot] = [bad_snapshot]
	check(not restored.commands.execute(PasteBoardObjectsCommand.new(bad_snapshots, Vector2.ZERO), restored), "Reject nested board clipboard atomically")
	var rich_snapshot: BoardEntitySnapshot = BoardEntitySnapshot.capture(child, table.created_entity_id)
	var rich_snapshots: Array[BoardEntitySnapshot] = [rich_snapshot]
	check(restored.commands.execute(PasteBoardObjectsCommand.new(rich_snapshots, Vector2(50, 50)), restored), "Allow table clipboard")
	check(restored.commands.undo(restored), "Undo embedded table paste")
	var blocks: Array[String] = []
	for index: int in range(16):
		blocks.append("a".repeat(40000))
	var large: Dictionary = {"blocks": blocks}
	check(not bool(ModuleStore.normalize_state(large).get("ok", false)), "Third-party state cap unchanged")
	check(bool(ModuleStore.normalize_state(large, ModuleStore.state_budget(NotLightBoardSpaceContent.EMBEDDED_ID)).get("ok", false)), "Larger built-in state budget")

func _test_panel_geometry() -> void:
	var extent: Vector2 = Vector2(320, 200)
	var minimum: Vector2 = Vector2(600, 450)
	var factor: float = ControlLayoutWarmup.bounded_scale(extent, minimum)
	check(factor > 0.0 and factor < 1.0, "Scale a small panel")
	check((extent / factor * factor).is_equal_approx(extent), "Exact visual extent")
	check((extent / factor).x >= minimum.x - 0.01 and (extent / factor).y >= minimum.y - 0.01, "Respect layout minimum")
	var large: Vector2 = Vector2(2600, 1800)
	var bounded: float = ControlLayoutWarmup.bounded_scale(large, minimum, Vector2(1600, 1000))
	check(bounded > 1.0 and (large / bounded).x <= 1600.1 and (large / bounded).y <= 1000.1, "Bound large viewport")


func _test_embedded_context_actions() -> void:
	var child: BoardRuntime = NotLightBoardSpaceContent.load_runtime(NotLightBoardSpaceContent.make_embedded())
	check(child != null, "Context runtime")
	if child == null: return
	var text: CreateTextBlockCommand = CreateTextBlockCommand.new(Rect2(10, 10, 180, 60), "Local text")
	var stroke: CreateStrokeCommand = CreateStrokeCommand.new(PackedVector2Array([Vector2(10, 100), Vector2(70, 120)]), StrokeStore.STYLE_PEN, Color.PURPLE, 3.0)
	check(child.commands.execute(text, child), "Context text creation")
	check(child.commands.execute(stroke, child), "Context stroke creation")
	var view: NativeBoardView = NativeBoardView.new()
	view._runtime = child
	var toolbar: NotLightEmbeddedContextToolbar = NotLightEmbeddedContextToolbar.new()
	toolbar.theme = NotLightTheme.create_theme()
	var surface: Control = Control.new()
	root.add_child(surface)
	surface.size = Vector2(640, 420)
	surface.add_child(toolbar)
	toolbar.configure(child, view)
	child.selection.set_single(text.created_entity_id)
	toolbar.set_selection_anchor(Rect2(210, 80, 120, 40), true)
	toolbar._rebuild()
	check(toolbar.visible, "Local text context visible")
	var previous_position: Vector2 = toolbar.position
	toolbar.set_selection_anchor(Rect2(210, 130, 120, 40), true)
	check(toolbar.position.y > previous_position.y, "Context toolbar follows selection")
	toolbar.set_selection_anchor(Rect2(210, 380, 120, 40), true)
	check(toolbar.position.y + toolbar.size.y <= 380.0, "Context flips above bottom selection")
	toolbar.set_selection_anchor(Rect2(800, 50, 120, 40), true)
	check(not toolbar.visible, "Context hidden for offscreen selection")
	toolbar.set_selection_anchor(Rect2(210, 80, 120, 40), true)
	toolbar._change_text(text.created_entity_id, "font_size", 28)
	check(is_equal_approx(float(child.model.text_blocks.get_record(text.created_entity_id).get("font_size", 0)), 28.0), "Local text size command")
	check(child.commands.undo(child), "Local text property undo")
	child.selection.set_single(stroke.created_entity_id)
	toolbar._rebuild()
	toolbar._change_stroke(stroke.created_entity_id, "color", Color.GREEN)
	check(child.model.strokes.get_color(stroke.created_entity_id) == Color.GREEN, "Local stroke color command")
	var ids: PackedInt64Array = PackedInt64Array([text.created_entity_id, stroke.created_entity_id])
	child.selection.set_many(ids)
	toolbar._rebuild()
	toolbar._change_group(0)
	check(child.groups.selected_group(ids) > 0, "Local group through context")
	toolbar._rebuild()
	toolbar._change_group(1)
	check(child.groups.selected_group(ids) == 0, "Local ungroup through context")
	check(child.commands.undo(child), "Local ungroup undo")
	check(child.groups.selected_group(ids) > 0, "Local group restored")
	var state: Dictionary = NotLightBoardSpaceContent.write_state(child, {}, NotLightBoardSpaceContent.make_embedded(), null)
	var restored: BoardRuntime = NotLightBoardSpaceContent.load_runtime(state)
	check(restored != null and restored.groups.selected_group(ids) > 0, "Local group serialized")
	surface.free()
	view.free()


func _test_color_picker_popup() -> void:
	var surface: Control = Control.new()
	root.add_child(surface)
	var initial_theme: Theme = NotLightTheme.create_theme()
	surface.theme = initial_theme
	var button: ColorPickerButton = ColorPickerButton.new()
	surface.add_child(button)
	NotLightColorPickerStyle.configure_button_popup(button, 600.0, true)
	var popup: PopupPanel = button.get_popup()
	check(popup != null, "Color picker popup exists")
	if popup == null:
		surface.free()
		return
	check(popup.theme == initial_theme and button.get_picker().theme == initial_theme, "Color picker inherits theme")
	check(popup.max_size.y > 0 and popup.min_size.y > 0, "Color popup bounded")
	var connection_count: int = popup.about_to_popup.get_connections().size()
	NotLightColorPickerStyle.configure_button_popup(button, 600.0, true)
	check(popup.about_to_popup.get_connections().size() == connection_count, "No duplicate color popup callback")
	var changed_theme: Theme = Theme.new()
	surface.theme = changed_theme
	# Exercise the exact Window signal without opening a native window in CI.
	popup.about_to_popup.emit()
	check(popup.theme == changed_theme and button.get_picker().theme == changed_theme, "Color popup refreshes inherited theme")
	surface.free()
