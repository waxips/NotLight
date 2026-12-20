# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightBoardNavigatorPanel
extends PanelContainer

signal closed
signal open_requested(board_id: String)
signal reference_requested(board_id: String, title: String)
signal create_requested(title: String)
signal back_requested
signal embedded_requested

var _search: LineEdit
var _new_name: LineEdit
var _list: VBoxContainer
var _records: Array[Dictionary] = []
var _current_id: String
var _back: Button
var _count: Label

func _ready() -> void:
	theme_type_variation = &"LibraryDrawerPanel"
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 500
	var stack: VBoxContainer = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 8)
	add_child(stack)
	var header: HBoxContainer = HBoxContainer.new()
	stack.add_child(header)
	var title: Label = Label.new()
	title.theme_type_variation = &"SectionLabel"
	NotLightL10n.bind_text(title, "spaces.boards")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close: Button = Button.new()
	close.theme_type_variation = &"IconButton"
	close.icon = preload("res://assets/icons/close.svg")
	header.add_child(close)
	close.pressed.connect(_close)
	_search = LineEdit.new()
	_search.placeholder_text = NotLightL10n.text("spaces.search")
	_search.clear_button_enabled = true
	stack.add_child(_search)
	_search.text_changed.connect(_filter)
	var create_row: HBoxContainer = HBoxContainer.new()
	stack.add_child(create_row)
	_new_name = LineEdit.new()
	_new_name.placeholder_text = NotLightL10n.text("spaces.new_name")
	_new_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	create_row.add_child(_new_name)
	_button(create_row, "spaces.create", _create, preload("res://assets/icons/plus.svg"))
	_new_name.text_submitted.connect(_create_from_text)
	var tools: HBoxContainer = HBoxContainer.new()
	stack.add_child(tools)
	_back = _button(tools, "spaces.back", func() -> void: back_requested.emit(), preload("res://assets/icons/arrow_left.svg"))
	_button(tools, "spaces.embedded", func() -> void: embedded_requested.emit(), preload("res://assets/icons/pages.svg"))
	_count = Label.new()
	_count.theme_type_variation = &"CaptionLabel"
	stack.add_child(_count)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stack.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 5)
	scroll.add_child(_list)
	hide()

func populate(records: Array[Dictionary], current_id: String, can_go_back: bool) -> void:
	_records = records
	_current_id = current_id
	_back.disabled = not can_go_back
	_filter(_search.text)

func focus_search() -> void:
	_search.grab_focus()

func _button(parent: Control, key: String, action: Callable, texture: Texture2D = null) -> Button:
	var button: Button = Button.new()
	NotLightL10n.bind_text(button, key)
	button.icon = texture
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _create_from_text(_value: String) -> void:
	_create()

func _create() -> void:
	var title: String = _new_name.text.strip_edges()
	if not title.is_empty():
		create_requested.emit(title)
		_new_name.clear()

func _filter(query: String) -> void:
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var needle: String = query.strip_edges().to_lower()
	var count: int = 0
	for record: Dictionary in _records:
		var board_id: String = str(record.get("id", ""))
		var title: String = str(record.get("name", board_id))
		if board_id.is_empty() or (not needle.is_empty() and not title.to_lower().contains(needle)):
			continue
		count += 1
		var row: HBoxContainer = HBoxContainer.new()
		_list.add_child(row)
		var open_button: Button = Button.new()
		open_button.text = ("✓  " if board_id == _current_id else "") + title
		open_button.tooltip_text = title
		open_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		open_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		open_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		open_button.disabled = board_id == _current_id
		open_button.pressed.connect(_open_board.bind(board_id))
		row.add_child(open_button)
		var reference: Button = Button.new()
		reference.theme_type_variation = &"IconButton"
		reference.icon = preload("res://assets/icons/plus.svg")
		NotLightL10n.bind_tooltip(reference, "spaces.reference")
		reference.disabled = board_id == _current_id
		reference.pressed.connect(_reference_board.bind(board_id, title))
		row.add_child(reference)
	_count.text = "%d / %d" % [count, _records.size()]

func _close() -> void:
	hide()
	closed.emit()

func _open_board(board_id: String) -> void:
	open_requested.emit(board_id)

func _reference_board(board_id: String, title: String) -> void:
	reference_requested.emit(board_id, title)
