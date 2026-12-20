# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightContentTransformPanel
extends Control

signal dismissed
signal history_requested
signal applied
var _session: BoardSession
var _board: NativeBoardView
var _preview: NotLightContentPreview
var _runtime: BoardRuntime
var _board_id: String
var _anchor: Vector2
var _options: Dictionary = {}
var _modes: Array[StringName] = []
var _plan: NotLightContentPlan
var _panel: PanelContainer
var _mode: OptionButton
var _layout_choice: OptionButton
var _list: VBoxContainer
var _checks: Array[CheckBox] = []
var _status: Label
var _apply: Button
var _history: Button
var _title: Label
var _source_id: int = 0
var _source_snapshot: Dictionary = {}
var _closing: bool = false
var _warmup: ControlLayoutWarmup = ControlLayoutWarmup.new()
var _original: Button
var _original_action: Callable
var _original_thumbnail: TextureRect
var _focus_button: Button
var _selection_tools: HFlowContainer
var _spatial_plan: NotLightSpatialContentPlan
var _replace_source: CheckBox


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 650
	_panel = PanelContainer.new()
	_panel.theme_type_variation = &"LibraryDrawerPanel"
	_panel.clip_contents = true
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	var stack: VBoxContainer = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	_panel.add_child(stack)
	var header: HBoxContainer = HBoxContainer.new()
	stack.add_child(header)
	_title = Label.new()
	_title.theme_type_variation = &"SectionLabel"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header.add_child(_title)
	var close: Button = Button.new()
	close.theme_type_variation = &"IconButton"
	close.icon = preload("res://assets/icons/close.svg")
	NotLightL10n.bind_tooltip(close, "common.cancel")
	header.add_child(close)
	close.pressed.connect(cancel)
	var hint: Label = Label.new()
	hint.theme_type_variation = &"CaptionLabel"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	NotLightL10n.bind_text(hint, "transform.hint")
	stack.add_child(hint)
	_mode = OptionButton.new()
	_mode.fit_to_longest_item = false
	stack.add_child(_mode)
	_mode.item_selected.connect(_mode_changed)
	_layout_choice = OptionButton.new()
	_layout_choice.fit_to_longest_item = false
	for key: String in ["transform.layout.column", "transform.layout.grid", "transform.layout.row"]:
		_layout_choice.add_item(NotLightL10n.text(key))
	stack.add_child(_layout_choice)
	_layout_choice.item_selected.connect(func(_index: int) -> void: _refresh_plan())
	_replace_source = CheckBox.new()
	NotLightL10n.bind_text(_replace_source, "transform.spatial_replace")
	_replace_source.toggled.connect(_refresh_spatial)
	stack.add_child(_replace_source)
	_replace_source.hide()
	_selection_tools = HFlowContainer.new()
	stack.add_child(_selection_tools)
	_button(_selection_tools, "transform.select_all", _set_all.bind(true))
	_button(_selection_tools, "transform.select_none", _set_all.bind(false))
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stack.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_list)
	_original_thumbnail = TextureRect.new()
	_original_thumbnail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_original_thumbnail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_original_thumbnail.custom_minimum_size = Vector2(0, 100)
	_original_thumbnail.hide()
	stack.add_child(_original_thumbnail)
	_status = Label.new()
	_status.theme_type_variation = &"CaptionLabel"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(_status)
	var actions: HBoxContainer = HBoxContainer.new()
	stack.add_child(actions)
	_apply = _button(actions, "rich.apply", _commit)
	_apply.theme_type_variation = &"PrimaryButton"
	_apply.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(actions, "common.cancel", cancel)
	_focus_button = _button(stack, "transform.focus", _focus)
	_original = _button(stack, "transform.original", _commit_original)
	_history = _button(stack, "clipboard_history.title", _open_history)
	resized.connect(_fit)
	hide()

func _button(parent: Control, key: String, callback: Callable) -> Button:
	var button: Button = Button.new()
	NotLightL10n.bind_text(button, key)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func open_options(session: BoardSession, board: NativeBoardView, preview: NotLightContentPreview, options: Dictionary, anchor: Vector2, source_id: int = 0, preferred_mode: StringName = &"", original_action: Callable = Callable(), thumbnail: Texture2D = null) -> void:
	if visible:
		cancel()
	_spatial_plan = null
	_plan = null
	_replace_source.hide()
	_session = session
	_board = board
	_preview = preview
	_runtime = session.runtime
	_board_id = session.current_board_id
	_anchor = anchor
	_source_id = source_id
	_source_snapshot = _runtime.model.modules.get_record(source_id).duplicate(true) if source_id > 0 else {}
	_options = options
	_original_action = original_action
	_original.visible = original_action.is_valid()
	_original_thumbnail.texture = thumbnail
	_original_thumbnail.visible = thumbnail != null
	_modes.clear()
	_mode.clear()
	for mode: StringName in [&"blocks", &"formulas", &"tables", &"code", &"document", &"table", &"formula", &"text"]:
		if _options.has(mode):
			_modes.append(mode)
			_mode.add_item(NotLightL10n.text(_mode_key(mode)))
	_title.text = NotLightL10n.text("transform.extract" if source_id > 0 else "transform.paste")
	_history.visible = source_id == 0
	_layout_choice.select(NotLightContentPlan.Layout.GRID if source_id > 0 else NotLightContentPlan.Layout.COLUMN)
	_mode.visible = not _modes.is_empty()
	_layout_choice.visible = not _modes.is_empty()
	_selection_tools.visible = not _modes.is_empty()
	_focus_button.visible = not _modes.is_empty()
	_apply.visible = not _modes.is_empty()
	modulate.a = 0.0
	_fit()
	show()
	if _modes.is_empty():
		_clear_list()
		_apply.disabled = true
		_status.text = NotLightL10n.text("transform.original_only" if _original.visible else "transform.unavailable")
	else:
		var initial: int = _modes.find(preferred_mode) if _modes.has(preferred_mode) else 0
		_mode.select(initial)
		_mode_changed(initial)
	_warmup.schedule(self, _reveal, ControlLayoutWarmup.DEFAULT_FRAME_COUNT, _stabilize)

func _stabilize() -> void:
	_fit()
	ControlLayoutWarmup.refresh_layout_tree(_panel)
	_fit()

func _reveal() -> void:
	if visible:
		_fit()
		modulate.a = 1.0
		if _replace_source.visible:
			_replace_source.grab_focus()
		elif _mode.visible:
			_mode.grab_focus()
		elif _original.visible:
			_original.grab_focus()
		elif _history.visible:
			_history.grab_focus()
		_focus()

func _fit() -> void:
	if _panel == null:
		return
	var width: float = minf(430.0, maxf(260.0, size.x * 0.43))
	_panel.position = Vector2(maxf(6.0, size.x - width - 18.0), 22.0)
	_panel.size = Vector2(width, maxf(200.0, size.y - 100.0))

func _clear_list() -> void:
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_checks.clear()

func _mode_changed(index: int) -> void:
	if index < 0 or index >= _modes.size():
		return
	_clear_list()
	var original: NotLightContentPlan = _options[_modes[index]]
	for item: NotLightContentItem in original.items:
		var check: CheckBox = CheckBox.new()
		var sample: String = item.content.replace("\n", " ").strip_edges()
		var display_kind: String = "code" if item.kind == &"document" and (item.content.begins_with("```") or item.content.begins_with("~~~")) else String(item.kind)
		check.text = NotLightL10n.text(_item_key(display_kind)) + " · " + sample.left(100) + ("…" if sample.length() > 100 else "")
		check.tooltip_text = item.content.left(500)
		check.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		check.button_pressed = true
		check.toggled.connect(func(_enabled: bool) -> void: _refresh_plan())
		_list.add_child(check)
		_checks.append(check)
	_refresh_plan()

func _set_all(enabled: bool) -> void:
	for check: CheckBox in _checks:
		check.set_pressed_no_signal(enabled)
	_refresh_plan()

func _mode_key(mode: StringName) -> String:
	match mode:
		&"blocks": return "transform.mode.blocks"
		&"formulas": return "transform.mode.formulas"
		&"tables": return "transform.mode.tables"
		&"code": return "transform.mode.code"
		&"document": return "transform.mode.document"
		&"table": return "transform.mode.table"
		&"formula": return "transform.mode.formula"
		_: return "transform.mode.text"

func _item_key(kind: String) -> String:
	match kind:
		"document": return "transform.item.document"
		"table": return "transform.item.table"
		"formula": return "transform.item.formula"
		"code": return "transform.item.code"
		_: return "transform.item.text"

func _refresh_plan() -> void:
	if _mode.selected < 0 or _mode.selected >= _modes.size() or not _is_current():
		return
	var original: NotLightContentPlan = _options[_modes[_mode.selected]]
	_plan = NotLightContentPlan.new()
	_plan.layout_mode = _layout_choice.selected
	_plan.card_style = original.card_style
	for index: int in range(_checks.size()):
		if _checks[index].button_pressed:
			var source: NotLightContentItem = original.items[index]
			var item: NotLightContentItem = NotLightContentItem.new(source.kind, source.content)
			item.literal = source.literal
			item.dimensions = source.dimensions.duplicate(true)
			_plan.items.append(item)
	var placed: bool = not _plan.items.is_empty() and _plan.layout(_runtime, _anchor)
	_apply.disabled = not placed
	_focus_button.disabled = not placed
	_preview.show_plan(_board, _plan if placed else null)
	_status.text = NotLightL10n.text("transform.count", {"count": _plan.items.size()}) if placed else NotLightL10n.text("transform.unavailable" if _plan.items.is_empty() else "transform.no_space")
	if placed and modulate.a > 0.0:
		_focus()

func _is_current() -> bool:
	return _session != null and _session.runtime == _runtime and _session.current_board_id == _board_id and (_source_id == 0 or (_runtime.model.modules.contains(_source_id) and _runtime.model.modules.get_record(_source_id) == _source_snapshot))

func _focus() -> void:
	if (_plan == null and _spatial_plan == null) or _apply.disabled:
		return
	var safe: Rect2 = Rect2(Vector2(72.0, 60.0), Vector2(maxf(120.0, _panel.position.x - 84.0), maxf(120.0, size.y - 130.0)))
	_board.focus_world_rect(_spatial_plan.bounds if _spatial_plan != null else _plan.world_bounds(), safe)

func _commit() -> void:
	if _spatial_plan != null:
		_commit_spatial()
		return
	if not _is_current():
		_status.text = NotLightL10n.text("rich.conflict")
		_apply.disabled = true
		return
	if _plan == null or _apply.disabled:
		return
	_preview.finalize_measured_bounds(_plan)
	if not _plan.is_space_free(_runtime):
		_refresh_plan()
		return
	var command: NotLightContentCreateCommand = NotLightContentCreateCommand.new(_plan)
	if not _session.execute_command(command):
		_status.text = NotLightL10n.text("transform.failed")
		return
	_runtime.selection.set_many(command.created_ids, command.created_ids[-1])
	cancel()
	applied.emit()

func _commit_original() -> void:
	if not _is_current() or not _original_action.is_valid():
		_status.text = NotLightL10n.text("rich.conflict")
		return
	if not bool(_original_action.call()):
		_status.text = NotLightL10n.text("transform.failed")
		return
	cancel()
	applied.emit()

func _open_history() -> void:
	cancel()
	history_requested.emit()

func cancel() -> void:
	if _closing or not visible:
		return
	_closing = true
	_warmup.cancel()
	_original_action = Callable()
	_original_thumbnail.texture = null
	if is_instance_valid(_preview):
		_preview.show_plan(_board, null)
	_plan = null
	_spatial_plan = null
	_replace_source.hide()
	_options.clear()
	_source_snapshot.clear()
	_clear_list()
	hide()
	modulate.a = 1.0
	_closing = false
	dismissed.emit()


func open_spatial(session: BoardSession, board: NativeBoardView, preview: NotLightContentPreview, proposal: NotLightSpatialContentPlan) -> void:
	if visible:
		cancel()
	_session = session
	_board = board
	_preview = preview
	_runtime = session.runtime
	_board_id = session.current_board_id
	_source_id = 0
	_source_snapshot.clear()
	_spatial_plan = proposal
	_title.text = NotLightL10n.text("transform.spatial_title")
	_mode.hide()
	_layout_choice.hide()
	_selection_tools.hide()
	_history.hide()
	_original.hide()
	_original_thumbnail.hide()
	_focus_button.show()
	_apply.show()
	_replace_source.show()
	_replace_source.set_pressed_no_signal(false)
	_replace_source.disabled = not proposal.can_replace() or proposal.state.is_empty()
	_clear_list()
	var summary: Label = Label.new()
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.text = NotLightL10n.text("transform.spatial_summary", {"count": proposal.source_ids.size()})
	_list.add_child(summary)
	if not proposal.external_links.is_empty():
		var warning: Label = Label.new()
		warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		warning.text = NotLightL10n.text("transform.spatial_external", {"count": proposal.external_links.size()})
		_list.add_child(warning)
	if proposal.locked:
		var locked_hint: Label = Label.new()
		locked_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		locked_hint.text = NotLightL10n.text("transform.spatial_locked")
		_list.add_child(locked_hint)
	modulate.a = 0.0
	_fit()
	show()
	_refresh_spatial(false)
	_warmup.schedule(self, _reveal, ControlLayoutWarmup.DEFAULT_FRAME_COUNT, _stabilize)

func _refresh_spatial(replace: bool) -> void:
	if _spatial_plan == null:
		return
	var placed: bool = _is_current() and _spatial_plan.error_key.is_empty() and _spatial_plan.place(_runtime, replace)
	_apply.disabled = not placed
	_focus_button.disabled = not placed
	_status.text = NotLightL10n.text(_spatial_plan.error_key if not _spatial_plan.error_key.is_empty() else ("transform.spatial_replace_hint" if placed and replace else ("transform.spatial_copy_hint" if placed else "transform.no_space")))
	_preview.show_spatial_plan(_board, _spatial_plan if placed else null)
	if placed and modulate.a > 0.0:
		_focus()

func _commit_spatial() -> void:
	if not _is_current() or not _spatial_plan.is_current(_runtime):
		_status.text = NotLightL10n.text("rich.conflict")
		_apply.disabled = true
		return
	if _apply.disabled:
		return
	var replace: bool = _replace_source.button_pressed
	if not _spatial_plan.is_space_free(_runtime, _spatial_plan.bounds, replace):
		_refresh_spatial(replace)
		return
	var command: NotLightSpatialContentCommand = NotLightSpatialContentCommand.new(_spatial_plan, replace, _preview.spatial_thumbnail())
	if not _session.execute_command(command):
		_status.text = NotLightL10n.text("transform.failed")
		return
	cancel()
	applied.emit()
