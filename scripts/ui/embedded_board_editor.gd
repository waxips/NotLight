# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightEmbeddedBoardEditor
extends PanelContainer

signal finish_requested
signal cancel_requested
var runtime: BoardRuntime
var board_view: NativeBoardView
var entity_id: int = 0
var original_record: Dictionary = {}
var owner_board_id: String
var _viewport: SubViewport
var _container: SubViewportContainer
var _surface: Control
var _context_toolbar: NotLightEmbeddedContextToolbar
var _formula: LineEdit
var _formula_row: HBoxContainer
var _formula_id: int = 0
var _formula_at: Vector2
var _status: Label
var _dirty: bool = false
var _resize: OptionButton
var _brush_color: ColorPickerButton
var _brush_width: SpinBox
var _brush_style: OptionButton
var _eraser: CheckButton
var _tool_buttons: Array[Button] = []
var _tool_ids: Array[StringName] = []
var _source_state: Dictionary
var _stack: VBoxContainer
var _brush_toolbar: HFlowContainer
var _layout_warmup: ControlLayoutWarmup = ControlLayoutWarmup.new()
var _layout_callback: Callable
var _layout_pending: bool = false
var _formula_service: FormulaRenderService
var _rich_editor: NotLightRichEditor
var _visual_editor: NotLightVisualEditor
var _native_menu: PopupMenu
var _library: AssetLibraryService
var _image_cache: ImageAssetCache
var _pdf_media: PdfMediaService
var _video_media: VideoMediaService
var _audio_media: AudioMediaService
var _video_pool: VideoPlayerPool
var _audio_pool: AudioPlayerPool
var _asset_panel: VBoxContainer
var _asset_query: LineEdit
var _asset_kind: OptionButton
var _asset_list: VBoxContainer
var _asset_count: Label
var _pending_media: Dictionary = {}
var _media_deadlines: Dictionary = {}
var _media_timer: Timer
var _pending_imports: Dictionary = {}
var _closing: bool = false

func configure(id: int, parent_id: String, record: Dictionary, service: FormulaRenderService, snapshot: Dictionary) -> bool:
	entity_id = id
	owner_board_id = parent_id
	original_record = record.duplicate(true)
	_source_state = record.get("instance_state", {}) as Dictionary
	runtime = NotLightBoardSpaceContent.load_runtime(_source_state)
	if runtime == null:
		return false
	_build(service, snapshot)
	runtime.runtime_changed.connect(_mark_dirty)
	return true

func _build(service: FormulaRenderService, snapshot: Dictionary) -> void:
	theme_type_variation = &"LibraryDrawerPanel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	z_index = 550
	_formula_service = service
	var stack: VBoxContainer = VBoxContainer.new()
	_stack = stack
	stack.add_theme_constant_override("separation", 6)
	add_child(stack)
	var header: HBoxContainer = HBoxContainer.new()
	stack.add_child(header)
	var title: Label = Label.new()
	title.theme_type_variation = &"SectionLabel"
	title.text = str(original_record.get("instance_title", NotLightL10n.text("spaces.embedded")))
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var done: Button = _button(header, "common.done", func() -> void: finish_requested.emit())
	done.theme_type_variation = &"PrimaryButton"
	_button(header, "common.cancel", func() -> void: cancel_requested.emit(), preload("res://assets/icons/close.svg"))
	var toolbar: HFlowContainer = HFlowContainer.new()
	stack.add_child(toolbar)
	for tool_id: StringName in [BoardToolController.TOOL_SELECT, BoardToolController.TOOL_HAND, BoardToolController.TOOL_TEXT, BoardToolController.TOOL_DRAW, BoardToolController.TOOL_FORMULA]:
		var icons: Dictionary = {&"select": preload("res://assets/icons/cursor.svg"), &"hand": preload("res://assets/icons/hand.svg"), &"text": preload("res://assets/icons/text.svg"), &"draw": preload("res://assets/icons/edit.svg"), &"formula": preload("res://assets/icons/formula.svg")}
		var tool_button: Button = Button.new()
		tool_button.theme_type_variation = &"IconButton"
		tool_button.icon = icons[tool_id] as Texture2D
		tool_button.toggle_mode = true
		tool_button.tooltip_text = runtime.tools.get_tool(tool_id).display_name
		tool_button.pressed.connect(_set_tool.bind(tool_id))
		toolbar.add_child(tool_button)
		_tool_ids.append(tool_id)
		_tool_buttons.append(tool_button)
	_button(toolbar, "spaces.undo", _undo, preload("res://assets/icons/undo.svg"))
	_button(toolbar, "spaces.redo", _redo, preload("res://assets/icons/redo.svg"))
	var native: MenuButton = MenuButton.new()
	native.icon = preload("res://assets/icons/plus.svg")
	native.theme_type_variation = &"IconButton"
	NotLightL10n.bind_tooltip(native, "visual.native_create")
	toolbar.add_child(native)
	_native_menu = native.get_popup()
	_native_menu.add_item(NotLightL10n.text("rich.create_document"), 0)
	_native_menu.add_item(NotLightL10n.text("rich.create_table"), 1)
	_native_menu.add_item(NotLightL10n.text("visual.graph"), 2)
	_native_menu.add_item(NotLightL10n.text("geometry.title"), 3)
	_native_menu.add_icon_item(preload("res://assets/icons/chart.svg"),NotLightL10n.text("chart.title"),4)
	_native_menu.add_icon_item(preload("res://assets/icons/timeline.svg"),NotLightL10n.text("timeline.title"),5)
	_native_menu.add_icon_item(preload("res://assets/icons/stereometry.svg"),NotLightL10n.text("stereo.title"),6)
	_native_menu.add_icon_item(preload("res://assets/icons/chess.svg"),NotLightL10n.text("chess.title"),7)
	_native_menu.add_separator(NotLightL10n.text("visual.shapes"))
	for index: int in range(NotLightVisualObjects.SHAPES.size()):
		var kind: String = NotLightVisualObjects.SHAPES[index]
		_native_menu.add_icon_item(NotLightVisualObjects.shape_icon(kind), NotLightL10n.text(NotLightVisualObjects.shape_key(kind)), index + 10)
	_native_menu.id_pressed.connect(_on_native_selected)
	_button(toolbar, "spaces.add_media", _toggle_asset_picker, preload("res://assets/icons/image.svg"))
	_brush_toolbar = HFlowContainer.new()
	stack.add_child(_brush_toolbar)
	_brush_style = OptionButton.new()
	for key: String in ["spaces.pen", "spaces.marker", "spaces.pencil", "spaces.spray"]:
		_brush_style.add_item(NotLightL10n.text(key))
	_brush_toolbar.add_child(_brush_style)
	_brush_style.item_selected.connect(_brush_changed_index)
	_brush_width = SpinBox.new()
	_brush_width.min_value = 1.0
	_brush_width.max_value = 40.0
	_brush_width.value = 4.0
	_brush_width.suffix = "px"
	_brush_width.custom_minimum_size.x = 80.0
	_brush_toolbar.add_child(_brush_width)
	_brush_width.value_changed.connect(_brush_changed_value)
	_brush_color = ColorPickerButton.new()
	_brush_color.color = NotLightTheme.semantic_color("accent")
	_brush_color.custom_minimum_size = Vector2(32, 30)
	_brush_toolbar.add_child(_brush_color)
	_brush_color.color_changed.connect(_brush_changed_color)
	_eraser = CheckButton.new()
	NotLightL10n.bind_text(_eraser, "spaces.eraser")
	_brush_toolbar.add_child(_eraser)
	_eraser.toggled.connect(_brush_changed_toggle)
	_formula_row = HBoxContainer.new()
	stack.add_child(_formula_row)
	_formula = LineEdit.new()
	_formula.placeholder_text = "LaTeX"
	_formula.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_formula_row.add_child(_formula)
	_formula.text_submitted.connect(_apply_formula_text)
	_button(_formula_row, "rich.apply", _apply_formula)
	_button(_formula_row, "common.cancel", _cancel_formula)
	_formula_row.hide()
	_container = SubViewportContainer.new()
	_container.stretch = true
	_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_container.custom_minimum_size = Vector2(240, 150)
	_container.clip_contents = true
	# Context tools overlay the local canvas, following selection geometry
	# without changing its size or camera.
	_surface = Control.new()
	_surface.custom_minimum_size = Vector2(240, 150)
	_surface.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_surface.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_surface.clip_contents = true
	stack.add_child(_surface)
	_surface.add_child(_container)
	_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(640, 420)
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_viewport.handle_input_locally = true
	_container.add_child(_viewport)
	board_view = NativeBoardView.new()
	board_view.theme = theme
	_viewport.add_child(board_view)
	board_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board_view.configure_runtime(runtime)
	board_view.configure_formula_render(service)
	board_view.apply_settings(snapshot)
	board_view.set_view_state((_source_state.get("document", {}) as Dictionary).get("view", {}) as Dictionary)
	board_view.formula_create_requested.connect(_create_formula)
	board_view.formula_edit_requested.connect(_edit_formula)
	board_view.module_open_requested.connect(_open_rich_object)
	runtime.tools.active_tool_changed.connect(_sync_tool)
	var footer: HBoxContainer = HBoxContainer.new()
	stack.add_child(footer)
	_status = Label.new()
	_status.theme_type_variation = &"CaptionLabel"
	_status.text = NotLightL10n.text("spaces.active_hint")
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_status)
	_context_toolbar = NotLightEmbeddedContextToolbar.new()
	_surface.add_child(_context_toolbar)
	_context_toolbar.configure(runtime, board_view)
	_context_toolbar.edit_requested.connect(_edit_context_object)
	_context_toolbar.play_requested.connect(_play_context_object)
	_context_toolbar.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	board_view.context_anchor_changed.connect(_context_toolbar.set_selection_anchor)
	_surface.resized.connect(_context_toolbar.reposition)
	_resize = OptionButton.new()
	for key: String in ["spaces.fit", "spaces.window", "spaces.ratio"]:
		_resize.add_item(NotLightL10n.text(key))
	_resize.select(maxi(0, ["fit", "window", "ratio"].find(str(_source_state.get("resize_mode", "fit")))))
	footer.add_child(_resize)
	_resize.item_selected.connect(_mark_resize)
	_set_tool(BoardToolController.TOOL_SELECT)
	_update_brush()

func _button(parent: Control, key: String, callback: Callable, texture: Texture2D = null) -> Button:
	var button: Button = Button.new()
	if texture != null:
		button.icon = texture
		button.theme_type_variation = &"IconButton"
		NotLightL10n.bind_tooltip(button, key)
	else:
		NotLightL10n.bind_text(button, key)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _set_tool(tool_id: StringName) -> void:
	board_view.commit_active_editor()
	runtime.tools.set_active_tool(tool_id)
	_sync_tool(tool_id)
	board_view.grab_focus()

func _sync_tool(tool_id: StringName) -> void:
	board_view.set_active_tool(tool_id)
	if _brush_toolbar != null:
		_brush_toolbar.visible = tool_id == BoardToolController.TOOL_DRAW
	if is_instance_valid(_context_toolbar):
		_context_toolbar.refresh()
	for index: int in range(_tool_ids.size()):
		_tool_buttons[index].set_pressed_no_signal(_tool_ids[index] == tool_id)

func _brush_changed_index(_index: int) -> void:
	_update_brush()
func _brush_changed_value(_value: float) -> void:
	_update_brush()
func _brush_changed_color(_color: Color) -> void:
	_update_brush()
func _brush_changed_toggle(_value: bool) -> void:
	_update_brush()
func _update_brush() -> void:
	board_view.set_drawing_brush(_brush_style.selected, _brush_color.color, _brush_width.value, 1.0, _eraser.button_pressed, 18.0)

func _mark_resize(_index: int) -> void:
	_dirty = true
func _mark_dirty() -> void:
	_dirty = true

func _undo() -> void:
	board_view.commit_active_editor()
	runtime.commands.undo(runtime)
	_context_toolbar.refresh()
func _redo() -> void:
	board_view.commit_active_editor()
	runtime.commands.redo(runtime)
	_context_toolbar.refresh()

func _create_formula(world_position: Vector2) -> void:
	_formula_id = 0
	_formula_at = world_position
	_formula.clear()
	_formula_row.show()
	_formula.grab_focus()
func _edit_formula(id: int) -> void:
	_formula_id = id
	_formula.text = runtime.model.formulas.get_source(id)
	_formula_row.show()
	_formula.grab_focus()
func _apply_formula_text(_value: String) -> void:
	_apply_formula()
func _apply_formula() -> void:
	var source: String = _formula.text.strip_edges()
	if source.is_empty():
		return
	if _formula_id > 0 and runtime.model.formulas.contains(_formula_id):
		var previous: Dictionary = runtime.model.formulas.get_record(_formula_id)
		var next: Dictionary = previous.duplicate(true)
		next["source_latex"] = source
		next.erase("math")
		runtime.commands.execute(UpdateFormulaCommand.new(_formula_id, previous, next), runtime)
	else:
		var command: CreateFormulaCommand = CreateFormulaCommand.new(Rect2(_formula_at, Vector2(280, 100)), source, FormulaStore.DEFAULT_DISPLAY_MODE, FormulaStore.DEFAULT_FONT_SCALE, FormulaStore.DEFAULT_FOREGROUND, runtime.model.get_max_z_order() + 1)
		if runtime.commands.execute(command, runtime):
			runtime.selection.set_single(command.created_entity_id)
	_cancel_formula()
func _cancel_formula() -> void:
	_formula_row.hide()
	_formula_id = 0
	_set_tool(BoardToolController.TOOL_SELECT)

func handle_key(event: InputEventKey) -> bool:
	if not event.pressed or event.echo:
		return false
	if has_open_rich_editor():
		if event.keycode == KEY_ESCAPE:
			close_rich_editor()
			return true
		return false
	if is_instance_valid(_asset_panel) and _asset_panel.visible:
		if event.keycode == KEY_ESCAPE:
			_toggle_asset_picker()
			return true
		return false
	if is_instance_valid(_context_toolbar) and _context_toolbar.has_open_popup():
		return false
	var focus: Control = get_viewport().gui_get_focus_owner()
	var child_focus: Control = _viewport.gui_get_focus_owner()
	if child_focus is LineEdit or child_focus is TextEdit:
		focus = child_focus
	if event.keycode == KEY_ESCAPE:
		if board_view.cancel_visual_interaction():
			_context_toolbar.refresh()
			return true
		if _formula_row.visible:
			_cancel_formula()
		else:
			finish_requested.emit()
		return true
	if focus is LineEdit or focus is TextEdit or board_view.is_text_editor_active():
		return false
	var command: bool = event.ctrl_pressed or event.meta_pressed
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if command:
		match key:
			KEY_Z:
				if event.shift_pressed:
					_redo()
				else:
					_undo()
			KEY_Y: _redo()
			KEY_C: board_view.copy_selection()
			KEY_V: _paste()
			KEY_D: board_view.duplicate_selection()
			KEY_G:
				board_view.commit_active_editor()
				runtime.commands.execute(ChangeBoardGroupCommand.new(runtime.selection.get_selected_ids(), 1 if event.shift_pressed else 0), runtime)
				_context_toolbar.refresh()
			_: return false
		return true
	match key:
		KEY_V, KEY_1: _set_tool(BoardToolController.TOOL_SELECT)
		KEY_H, KEY_2: _set_tool(BoardToolController.TOOL_HAND)
		KEY_T, KEY_3: _set_tool(BoardToolController.TOOL_TEXT)
		KEY_B, KEY_4: _set_tool(BoardToolController.TOOL_DRAW)
		KEY_M, KEY_5: _set_tool(BoardToolController.TOOL_FORMULA)
		KEY_DELETE, KEY_BACKSPACE: board_view.delete_selection()
		_: return false
	return true

func make_record() -> Dictionary:
	if not _pending_media.is_empty() or not _pending_imports.is_empty():
		show_status(NotLightL10n.text("spaces.media_pending"))
		return {}
	if _formula_row.visible and not _formula.text.strip_edges().is_empty():
		_apply_formula()
	board_view.commit_active_editor()
	var previous_view: Dictionary = (_source_state.get("document", {}) as Dictionary).get("view", {}) as Dictionary
	var view: Dictionary = board_view.get_view_state()
	if not _dirty and previous_view == view:
		return original_record.duplicate(true)
	var state: Dictionary = _source_state.duplicate(true)
	state["resize_mode"] = ["fit", "window", "ratio"][_resize.selected]
	var image: Image = null
	if DisplayServer.get_name() != "headless":
		image = _viewport.get_texture().get_image()
	var updated: Dictionary = NotLightBoardSpaceContent.write_state(runtime, view, state, image)
	if updated.is_empty():
		_status.text = NotLightL10n.text("spaces.limit")
		return {}
	var record: Dictionary = original_record.duplicate(true)
	record["instance_state"] = updated
	record["asset_ids"] = Array(BoardDocumentSchema.collect_asset_references(updated.get("document", {}) as Dictionary))
	return record


func prepare_layout(callback: Callable) -> void:
	_layout_callback = callback
	minimum_size_changed.connect(_queue_layout)
	_layout_warmup.schedule(self, _finish_layout, 3, _stabilize_layout)

func _queue_layout() -> void:
	if _layout_pending or _closing:
		return
	_layout_pending = true
	call_deferred("_flush_layout")

func _flush_layout() -> void:
	_layout_pending = false
	if not _closing and _layout_callback.is_valid():
		_layout_callback.call()

func _stabilize_layout() -> void:
	ControlLayoutWarmup.refresh_layout_tree(self)
	_flush_layout()

func _finish_layout() -> void:
	if _closing:
		return
	_flush_layout()
	modulate.a = 1.0

func configure_resources(library: AssetLibraryService, cache: ImageAssetCache, pdf: PdfMediaService, video: VideoMediaService, audio: AudioMediaService, extract_service: VideoExtractService, settings: AppSettingsStore) -> void:
	_library = library
	_image_cache = cache
	_pdf_media = pdf
	_video_media = video
	_audio_media = audio
	if settings != null:
		settings.apply_render_policy(runtime.render_policy)
	if cache != null:
		board_view.configure_image_cache(cache)
		cache.texture_ready.connect(_on_image_ready)
		cache.texture_failed.connect(_on_media_failed)
	if pdf != null:
		board_view.configure_pdf_media(pdf)
		pdf.document_ready.connect(_on_pdf_ready)
		pdf.preparation_failed.connect(_on_media_failed)
	if video != null:
		board_view.configure_video_media(video)
		_video_pool = VideoPlayerPool.new()
		_viewport.add_child(_video_pool)
		_video_pool.configure(board_view, video, library, extract_service, 2)
		_video_pool.message_requested.connect(show_status)
		board_view.video_open_requested.connect(_open_video)
	if audio != null:
		board_view.configure_audio_media(audio)
		_audio_pool = AudioPlayerPool.new()
		_viewport.add_child(_audio_pool)
		_audio_pool.configure(board_view, audio, library, 2)
		_audio_pool.message_requested.connect(show_status)
		board_view.audio_open_requested.connect(_open_audio)
	if library != null:
		library.import_job_finished.connect(_on_import_finished)
		library.import_job_failed.connect(_on_import_failed)

func show_status(message: String) -> void:
	if is_instance_valid(_status):
		_status.text = message
		_status.tooltip_text = message

func _paste() -> void:
	ClipboardService.capture_current()
	var text: String = ClipboardService.read_text()
	if text == NativeBoardView.INTERNAL_CLIPBOARD_MARKER:
		if not board_view.paste_clipboard():
			show_status(NotLightL10n.text("spaces.paste_rejected"))
		return
	var at: Vector2 = board_view.get_pointer_world_position()
	if ClipboardService.has_image() and _library != null:
		var image: Image = ClipboardService.read_image()
		if image != null and not image.is_empty():
			var job: String = _library.import_image(image)
			if not job.is_empty():
				_pending_imports[job] = at
				show_status(NotLightL10n.text("spaces.media_pending"))
				return
	if NotLightVisualObjects.looks_like_object_batch(text):
		var objects: Array[Dictionary]=NotLightVisualObjects.clipboard_objects(text)
		if objects.is_empty():
			show_status(NotLightL10n.text("clipboard.objects_invalid")); return
		board_view.commit_active_editor()
		var batch: NotLightPasteJsonObjectsCommand=NotLightPasteJsonObjectsCommand.new(objects,at,runtime)
		if runtime.commands.execute(batch,runtime):
			runtime.selection.set_many(batch.created_ids); _set_tool(BoardToolController.TOOL_SELECT)
		else: show_status(NotLightL10n.text("transform.failed"))
		return
	var visual: Dictionary = NotLightVisualObjects.clipboard_object(text)
	if not visual.is_empty():
		var command: CreateModuleCommand = NotLightVisualObjects.make_create(visual["module_id"],visual["state"],at,runtime)
		if runtime.commands.execute(command,runtime):
			runtime.selection.set_single(command.created_entity_id)
			_set_tool(BoardToolController.TOOL_SELECT)
		else: show_status(NotLightL10n.text("transform.failed"))
		return
	var source: String = NotLightRichClipboard.detect(text)
	if not source.is_empty() and _create_rich(source, at, {}):
		return
	if not text.is_empty():
		board_view.paste_external_text(text, at)

func _new_rich(table: bool) -> void:
	var source: String = "| " + NotLightL10n.text("rich.column") + " 1 | " + NotLightL10n.text("rich.column") + " 2 |\n| --- | --- |\n|  |  |" if table else "# " + NotLightL10n.text("rich.document") + "\n\n" + NotLightL10n.text("rich.start_text")
	_open_rich(0, source, table)

func _open_rich_object(id: int) -> void:
	if not runtime.model.modules.contains(id):
		return
	var module_id: String = runtime.model.modules.get_module_id(id)
	if NotLightVisualObjects.is_visual(module_id):
		_open_visual(id, module_id)
		return
	if NotLightRichContent.is_builtin(module_id):
		_open_rich(id, NotLightRichContent.source_from_state(runtime.model.modules.get_state(id)), module_id == NotLightRichContent.TABLE_ID)

func _open_rich(id: int, source: String, table: bool) -> void:
	if is_instance_valid(_rich_editor) or _closing:
		return
	if is_instance_valid(_asset_panel) and _asset_panel.visible:
		_toggle_asset_picker()
	board_view.commit_active_editor()
	var old: Dictionary = runtime.model.modules.get_record(id) if id > 0 else {}
	_rich_editor = NotLightRichEditor.new()
	_rich_editor.theme = theme
	# The nested board stays in its own card. The existing document editor is a secondary modal,
	# so narrow cards need not force a full rich editor into an unreadable viewport.
	get_parent().add_child(_rich_editor)
	_rich_editor.setup(source, table, _formula_service, old.get("instance_state", {}), _library, _image_cache)
	_rich_editor.source_accepted.connect(_accept_rich.bind(id, old))
	_rich_editor.tree_exited.connect(_on_rich_closed)
	board_view.set_external_keyboard_input_owned(true)
	board_view.set_spatial_input_suspended(true)
	_rich_editor.show_editor()

func _on_native_selected(index: int) -> void:
	if index == 0 or index == 1:
		_new_rich(index == 1)
	elif index == 2:
		_open_visual(0, NotLightVisualObjects.GRAPH_ID)
	elif index == 3:
		_open_visual(0, NotLightVisualObjects.GEOMETRY_ID)
	elif index == 4:
		_open_visual(0, NotLightVisualObjects.CHART_ID)
	elif index == 5:
		_open_visual(0, NotLightVisualObjects.TIMELINE_ID)
	elif index == 6:
		_open_visual(0, NotLightVisualObjects.STEREOMETRY_ID)
	elif index == 7:
		_open_visual(0, NotLightVisualObjects.CHESS_ID)
	elif index >= 10 and index - 10 < NotLightVisualObjects.SHAPES.size():
		_set_tool(BoardToolController.TOOL_SELECT)
		board_view.begin_shape_placement(NotLightVisualObjects.SHAPES[index - 10])

func _create_visual(module_id: String, state: Dictionary) -> void:
	board_view.commit_active_editor()
	var command: CreateModuleCommand = NotLightVisualObjects.make_create(module_id, state, board_view.get_view_center_world_position(), runtime)
	if runtime.commands.execute(command, runtime):
		runtime.selection.set_single(command.created_entity_id)
		_set_tool(BoardToolController.TOOL_SELECT)
	else: show_status(NotLightL10n.text("transform.failed"))

func _open_visual(id: int, module_id: String) -> void:
	if module_id == NotLightVisualObjects.SHAPE_ID:
		if is_instance_valid(_context_toolbar): _context_toolbar.open_shape_label(id)
		return
	if _closing or is_instance_valid(_visual_editor) or is_instance_valid(_rich_editor): return
	if id > 0 and runtime.model.transforms.is_locked(id): return
	board_view.commit_active_editor()
	var old: Dictionary = runtime.model.modules.get_record(id) if id > 0 else {}
	_visual_editor = NotLightVisualEditor.new()
	_visual_editor.theme = theme
	get_parent().add_child(_visual_editor)
	_visual_editor.setup(module_id, old.get("instance_state", NotLightGeometryModel.empty() if module_id == NotLightVisualObjects.GEOMETRY_ID else (NotLightChartModel.example() if module_id == NotLightVisualObjects.CHART_ID else (NotLightTimelineModel.example() if module_id == NotLightVisualObjects.TIMELINE_ID else NotLightVisualObjects.default_graph()))), _formula_service)
	_visual_editor.accepted.connect(_accept_visual.bind(id, module_id, old))
	_visual_editor.tree_exited.connect(_on_visual_closed)
	board_view.set_external_keyboard_input_owned(true)
	board_view.set_spatial_input_suspended(true)
	_visual_editor.show_editor()

func _accept_visual(state: Dictionary, id: int, module_id: String, old: Dictionary) -> void:
	if _closing: return
	if id <= 0:
		_create_visual(module_id, state)
		return
	if not runtime.model.modules.contains(id) or runtime.model.modules.get_record(id) != old or runtime.model.transforms.is_locked(id):
		show_status(NotLightL10n.text("rich.conflict"))
		return
	var updated: Dictionary = old.duplicate(true)
	updated["instance_state"] = state
	var bounds: Rect2 = runtime.model.get_entity_bounds(id)
	var next_bounds: Rect2=bounds
	if module_id == NotLightVisualObjects.TIMELINE_ID and NotLightTimelineModel.extent(state)!=NotLightTimelineModel.extent(old.get("instance_state",{})): next_bounds.size=NotLightTimelineModel.extent(state)
	var command: NotLightRichEditCommand = NotLightRichEditCommand.new(id, old, updated, bounds, next_bounds, runtime.model.transforms.get_rotation(id))
	if not runtime.commands.execute(command, runtime): show_status(NotLightL10n.text("transform.failed"))

func _on_visual_closed() -> void:
	_visual_editor = null
	_on_rich_closed()

func has_open_rich_editor() -> bool:
	return (is_instance_valid(_rich_editor) and _rich_editor.visible) or (is_instance_valid(_visual_editor) and _visual_editor.visible)

func close_rich_editor() -> void:
	if is_instance_valid(_visual_editor):
		_visual_editor.dismiss()
	if is_instance_valid(_rich_editor):
		_rich_editor._dismiss()

func _on_rich_closed() -> void:
	_rich_editor = null
	if not _closing and is_instance_valid(board_view):
		board_view.set_external_keyboard_input_owned(false)
		board_view.set_spatial_input_suspended(false)
		board_view.grab_focus()

func _accept_rich(value: String, dimensions: Dictionary, id: int, old: Dictionary) -> void:
	if _closing:
		return
	if id <= 0:
		if not _create_rich(value, board_view.get_view_center_world_position(), dimensions):
			show_status(NotLightL10n.text("rich.invalid"))
		return
	if not runtime.model.modules.contains(id) or runtime.model.modules.get_record(id) != old:
		show_status(NotLightL10n.text("rich.conflict"))
		return
	var doc: NotLightRichContent = NotLightRichContent.from_source(value)
	if doc == null:
		return
	doc.apply_dimensions(dimensions)
	var layout: NotLightRichLayout = NotLightRichLayout.new()
	layout.build(doc)
	var previous_doc: NotLightRichContent = NotLightRichContent.from_source(NotLightRichContent.source_from_state(old.get("instance_state", {}) as Dictionary))
	var previous_layout: NotLightRichLayout = NotLightRichLayout.new()
	if previous_doc != null:
		previous_doc.apply_dimensions(old.get("instance_state", {}) as Dictionary)
		previous_layout.build(previous_doc)
	var bounds: Rect2 = runtime.model.get_entity_bounds(id)
	var factor: float = bounds.size.x / maxf(1.0, previous_layout.extent.x)
	var updated: Dictionary = old.duplicate(true)
	updated["instance_state"] = dimensions
	updated["asset_ids"] = Array(NotLightRichContent.asset_references(value))
	var command: NotLightRichEditCommand = NotLightRichEditCommand.new(id, old, updated, bounds, Rect2(bounds.position, layout.extent * factor), runtime.model.transforms.get_rotation(id))
	if not runtime.commands.execute(command, runtime):
		show_status(NotLightL10n.text("rich.invalid"))

func _create_rich(source: String, at: Vector2, dimensions: Dictionary) -> bool:
	var doc: NotLightRichContent = NotLightRichContent.from_source(source)
	if doc == null:
		return false
	doc.apply_dimensions(dimensions)
	var layout: NotLightRichLayout = NotLightRichLayout.new()
	layout.build(doc)
	var command: NotLightRichCommand = NotLightRichCommand.new(source, Rect2(at, layout.extent), runtime.model.get_max_z_order() + 1, doc.is_table(), dimensions)
	if not runtime.commands.execute(command, runtime):
		return false
	runtime.selection.set_single(command.created_entity_id)
	return true

func _edit_context_object(id: int) -> void:
	if runtime.model.text_blocks.contains(id):
		board_view.edit_primary_text(false)
	elif runtime.model.formulas.contains(id):
		_edit_formula(id)
	elif runtime.model.modules.contains(id):
		_open_rich_object(id)

func _play_context_object(id: int) -> void:
	if runtime.model.videos.contains(id):
		_open_video(runtime.model.videos.get_asset_id(id), id)
	elif runtime.model.audios.contains(id):
		_open_audio(runtime.model.audios.get_asset_id(id), id)

func _open_video(asset_id: String, id: int) -> void:
	if _video_pool != null:
		_video_pool.activate(id, asset_id)

func _open_audio(asset_id: String, id: int) -> void:
	if _audio_pool != null:
		_audio_pool.activate(id, asset_id)

func _toggle_asset_picker() -> void:
	if _library == null or _closing:
		return
	if not is_instance_valid(_asset_panel):
		_build_asset_picker()
	var show_picker: bool = not _asset_panel.visible
	_asset_panel.visible = show_picker
	_surface.visible = not show_picker
	board_view.set_external_keyboard_input_owned(show_picker)
	if show_picker:
		board_view.commit_active_editor()
		_refresh_assets()
		_asset_query.grab_focus()
	else:
		board_view.grab_focus()

func _build_asset_picker() -> void:
	_asset_panel = VBoxContainer.new()
	_asset_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_asset_panel.custom_minimum_size.y = 150.0
	_stack.add_child(_asset_panel)
	_stack.move_child(_asset_panel, _surface.get_index())
	var bar: HBoxContainer = HBoxContainer.new()
	_asset_panel.add_child(bar)
	_asset_query = LineEdit.new()
	_asset_query.placeholder_text = NotLightL10n.text("spaces.media_search")
	_asset_query.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_asset_query.clear_button_enabled = true
	bar.add_child(_asset_query)
	_asset_query.text_changed.connect(_on_asset_query)
	_asset_kind = OptionButton.new()
	_asset_kind.add_item(NotLightL10n.text("spaces.media_images"), AssetKinds.IMAGE)
	_asset_kind.add_item("PDF", AssetKinds.PDF)
	_asset_kind.add_item(NotLightL10n.text("spaces.media_videos"), AssetKinds.VIDEO)
	_asset_kind.add_item(NotLightL10n.text("spaces.media_audio"), AssetKinds.AUDIO)
	bar.add_child(_asset_kind)
	_asset_kind.item_selected.connect(_on_asset_kind)
	_button(bar, "common.close", _toggle_asset_picker, preload("res://assets/icons/close.svg"))
	_asset_count = Label.new()
	_asset_count.theme_type_variation = &"CaptionLabel"
	_asset_panel.add_child(_asset_count)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_asset_panel.add_child(scroll)
	_asset_list = VBoxContainer.new()
	_asset_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_asset_list)
	_asset_panel.hide()

func _on_asset_query(_text: String) -> void:
	_refresh_assets()
func _on_asset_kind(_index: int) -> void:
	_refresh_assets()
func _refresh_assets() -> void:
	for child: Node in _asset_list.get_children():
		_asset_list.remove_child(child)
		child.queue_free()
	var page: Dictionary = _library.query_assets(_asset_query.text, _asset_kind.get_selected_id(), AssetLibraryService.FOLDER_ANY, AssetLibraryService.USAGE_ALL, 0, 60)
	var records: Array = page.get("records", []) as Array
	_asset_count.text = "%d / %d" % [records.size(), int(page.get("total", 0))]
	for raw: Variant in records:
		if raw is not Dictionary:
			continue
		var record: Dictionary = raw as Dictionary
		var id: String = str(record.get("id", ""))
		var item: Button = Button.new()
		item.text = str(record.get("display_name", id))
		item.tooltip_text = item.text
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		item.pressed.connect(_pick_asset.bind(id))
		_asset_list.add_child(item)

func _pick_asset(id: String) -> void:
	_toggle_asset_picker()
	_insert_asset_at(id, board_view.get_view_center_world_position())

func import_media_files(paths: PackedStringArray) -> void:
	if _library == null or _closing or has_open_rich_editor():
		return
	var accepted: PackedStringArray = PackedStringArray()
	for path: String in paths:
		if [AssetKinds.IMAGE, AssetKinds.PDF, AssetKinds.VIDEO, AssetKinds.AUDIO].has(AssetImportCapabilities.kind_for_path(path)):
			accepted.append(path)
	if accepted.is_empty():
		show_status(NotLightL10n.text("spaces.paste_rejected"))
		return
	var jobs: PackedStringArray = _library.import_files(accepted)
	var at: Vector2 = board_view.get_view_center_world_position()
	for index: int in range(jobs.size()):
		_pending_imports[jobs[index]] = at + Vector2(24, 24) * float(index)
	if not jobs.is_empty():
		show_status(NotLightL10n.text("spaces.media_pending"))

func _on_import_finished(job: String, asset_id: String, _duplicate: bool) -> void:
	if _closing or not _pending_imports.has(job):
		return
	var at: Vector2 = _pending_imports[job] as Vector2
	_pending_imports.erase(job)
	_insert_asset_at(asset_id, at)
func _on_import_failed(job: String, _path: String, message: String) -> void:
	if _pending_imports.has(job):
		_pending_imports.erase(job)
		show_status(message)

func _wait_media(id: String, at: Vector2) -> void:
	var positions: Array = _pending_media.get(id, []) as Array
	positions.append(at)
	_pending_media[id] = positions
	if not _media_deadlines.has(id):
		_media_deadlines[id] = Time.get_ticks_msec() + 45000
	if _media_timer == null:
		_media_timer = Timer.new()
		_media_timer.wait_time = 0.5
		_media_timer.timeout.connect(_retry_pending_media)
		add_child(_media_timer)
	if _media_timer.is_stopped():
		_media_timer.start()
	show_status(NotLightL10n.text("spaces.media_pending"))

func _insert_asset_at(id: String, at: Vector2) -> void:
	if _closing or _library == null:
		return
	var asset: Dictionary = _library.get_asset(id)
	var kind: int = int(asset.get("kind", AssetKinds.OTHER))
	var created: int = 0
	match kind:
		AssetKinds.IMAGE:
			if _image_cache != null:
				var pixels: Vector2i = _image_cache.get_intrinsic_size(id)
				if pixels.x <= 0 or pixels.y <= 0:
					if _image_cache.has_failure(id):
						show_status(_image_cache.get_failure_message(id))
						return
					_wait_media(id, at)
					_image_cache.request_metadata(id)
					return
				created = board_view.create_image_from_asset(id, pixels, at)
		AssetKinds.PDF:
			if _pdf_media != null:
				var info: Dictionary = _pdf_media.ensure_document(id)
				if not bool(info.get("ok", false)) or bool(info.get("encrypted", false)):
					show_status(str(info.get("error", NotLightL10n.text("pdf.error.metadata"))))
					return
				if int(info.get("page_count", 0)) <= 0:
					_wait_media(id, at)
					return
				var page_size: Variant = info.get("page_size", PdfStore.DEFAULT_PAGE_SIZE)
				created = board_view.create_pdf_from_asset(id, int(info.get("page_count", 1)), page_size as Vector2i if page_size is Vector2i else PdfStore.DEFAULT_PAGE_SIZE, at)
		AssetKinds.VIDEO:
			if _video_media != null:
				var info: Dictionary = _video_media.ensure_asset(id)
				if bool(info.get("ok", false)):
					var pixels: Vector2i = Vector2i(maxi(1, int(info.get("width", VideoStore.DEFAULT_PIXEL_SIZE.x))), maxi(1, int(info.get("height", VideoStore.DEFAULT_PIXEL_SIZE.y))))
					created = board_view.create_video_from_asset(id, pixels, maxf(0.0, float(info.get("duration", 0.0))), at)
		AssetKinds.AUDIO:
			if _audio_media != null:
				var info: Dictionary = _audio_media.ensure_asset(id)
				if bool(info.get("ok", false)):
					created = board_view.create_audio_from_asset(id, maxf(0.0, float(info.get("duration", 0.0))), at)
	show_status(NotLightL10n.text("spaces.active_hint" if created > 0 else "spaces.paste_rejected"))

func _on_image_ready(id: String) -> void:
	if _image_cache != null and _image_cache.get_intrinsic_size(id).x > 0:
		_complete_media(id)
func _on_pdf_ready(id: String, info: Dictionary) -> void:
	if bool(info.get("encrypted", false)):
		_on_media_failed(id, NotLightL10n.text("pdf.error.encrypted_unsupported"))
	elif int(info.get("page_count", 0)) > 0:
		_complete_media(id)
func _complete_media(id: String) -> void:
	if _closing or not _pending_media.has(id):
		return
	var positions: Array = _pending_media[id] as Array
	_pending_media.erase(id)
	_media_deadlines.erase(id)
	for at: Variant in positions:
		if at is Vector2:
			_insert_asset_at(id, at as Vector2)
func _on_media_failed(id: String, message: String) -> void:
	if _pending_media.has(id):
		_pending_media.erase(id)
		_media_deadlines.erase(id)
		show_status(message)

func _retry_pending_media() -> void:
	# Shared decode/probe queues may be full. Retry without duplicating placements;
	# otherwise Done would be blocked forever by a request that was never queued.
	for raw_id: Variant in _pending_media.keys():
		var id: String = str(raw_id)
		if Time.get_ticks_msec() >= int(_media_deadlines.get(id, 0)):
			_on_media_failed(id, NotLightL10n.text("spaces.media_timeout"))
			continue
		var kind: int = int(_library.get_asset(id).get("kind", AssetKinds.OTHER))
		if kind == AssetKinds.IMAGE and _image_cache != null:
			if _image_cache.get_intrinsic_size(id).x > 0:
				_complete_media(id)
			elif _image_cache.has_failure(id):
				_on_media_failed(id, _image_cache.get_failure_message(id))
			else:
				_image_cache.request_metadata(id)
		elif kind == AssetKinds.PDF and _pdf_media != null:
			var info: Dictionary = _pdf_media.ensure_document(id, 1)
			if not bool(info.get("ok", false)) or bool(info.get("encrypted", false)):
				_on_media_failed(id, str(info.get("error", NotLightL10n.text("pdf.error.metadata"))))
			elif int(info.get("page_count", 0)) > 0:
				_complete_media(id)
		else:
			_on_media_failed(id, NotLightL10n.text("spaces.paste_rejected"))
	if _pending_media.is_empty():
		_media_timer.stop()

func update_surface_budget() -> void:
	if _container == null:
		return
	# SubViewportContainer performs the inverse input transform for stretch_shrink.
	# Keep unusually large or narrow cards from allocating an enormous texture.
	var shrink: int = maxi(1, ceili(maxf(size.x / 1600.0, size.y / 1000.0)))
	if _container.stretch_shrink != shrink:
		_container.stretch_shrink = shrink

func shutdown() -> void:
	_closing = true
	_layout_warmup.cancel()
	_pending_media.clear()
	_media_deadlines.clear()
	if _media_timer != null:
		_media_timer.stop()
	_pending_imports.clear()
	close_rich_editor()
