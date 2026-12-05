# SPDX-License-Identifier: GPL-3.0-or-later
class_name NoteWorkspaceTabBar
extends HBoxContainer

signal tab_activated(index: int)
signal tab_closed(index: int)
signal history_back_requested
signal history_forward_requested

var _repository: NoteRepository
var _scroll: ScrollContainer
var _row: HBoxContainer
var _history_back: Button
var _history_forward: Button
var _tabs: PackedStringArray = PackedStringArray()
var _active_index: int = 0
var _can_go_back: bool = false
var _can_go_forward: bool = false
var _rebuild_generation: int = 0


func _ready() -> void:
	custom_minimum_size = Vector2(0.0, 40.0)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 5)
	NotLightL10n.bind_tooltip(self, "notes.tabs.hint")
	_history_back = _history_button("res://assets/icons/arrow_left.svg", "notes.tabs.history_back")
	_history_back.pressed.connect(func() -> void: history_back_requested.emit())
	add_child(_history_back)
	_history_forward = _history_button("res://assets/icons/arrow_right.svg", "notes.tabs.history_forward")
	_history_forward.pressed.connect(func() -> void: history_forward_requested.emit())
	add_child(_history_forward)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.custom_minimum_size = Vector2(0.0, 36.0)
	add_child(_scroll)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 4)
	_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_row)
	NotLightL10n.connect_locale_changed(_on_locale_changed)
	_rebuild()


func _exit_tree() -> void:
	NotLightL10n.disconnect_locale_changed(_on_locale_changed)


func configure(repository: NoteRepository) -> void:
	_repository = repository
	_rebuild()


func set_state(tab_ids: PackedStringArray, active_index: int) -> void:
	_tabs = tab_ids.duplicate()
	_active_index = clampi(active_index, 0, maxi(0, _tabs.size() - 1))
	_rebuild()


func set_navigation_state(can_go_back: bool, can_go_forward: bool) -> void:
	_can_go_back = can_go_back
	_can_go_forward = can_go_forward
	_refresh_history_buttons()


func is_pointer_over() -> bool:
	return visible and is_visible_in_tree() and get_global_rect().has_point(get_viewport().get_mouse_position())


func tab_count() -> int:
	return _tabs.size()


func active_index() -> int:
	return _active_index


func labels() -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for note_id: String in _tabs:
		var note: Dictionary = _repository.get_note(note_id) if _repository != null else {}
		result.append(str(note.get("display_name", NotLightL10n.text("notes.untitled"))))
	return result


func _rebuild() -> void:
	if _row == null:
		return
	_rebuild_generation += 1
	var generation: int = _rebuild_generation
	for child: Node in _row.get_children():
		_row.remove_child(child)
		child.queue_free()
	for index: int in range(_tabs.size()):
		var note_id: String = _tabs[index]
		var note: Dictionary = _repository.get_note(note_id) if _repository != null else {}
		var title: String = str(note.get("display_name", NotLightL10n.text("notes.untitled")))
		var chip: PanelContainer = PanelContainer.new()
		chip.theme_type_variation = "NoteActiveTabChip" if index == _active_index else "NoteTabChip"
		chip.custom_minimum_size = Vector2(116.0, 32.0)
		chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_row.add_child(chip)

		var content: HBoxContainer = HBoxContainer.new()
		content.add_theme_constant_override("separation", 0)
		chip.add_child(content)

		var tab: Button = Button.new()
		tab.text = title
		tab.theme_type_variation = "NoteActiveTabTextButton" if index == _active_index else "NoteTabTextButton"
		tab.focus_mode = Control.FOCUS_NONE
		tab.custom_minimum_size = Vector2(92.0, 30.0)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tab.tooltip_text = NotLightL10n.text("notes.tabs.activate", {"title": title})
		tab.pressed.connect(_emit_tab_activated.bind(index))
		tab.gui_input.connect(_on_tab_gui_input.bind(index, tab))
		content.add_child(tab)

		if _tabs.size() > 1:
			var close: Button = Button.new()
			close.icon = load("res://assets/icons/close.svg") as Texture2D
			close.theme_type_variation = "NoteTabCloseButton"
			close.custom_minimum_size = Vector2(22.0, 22.0)
			close.focus_mode = Control.FOCUS_NONE
			NotLightL10n.bind_tooltip(close, "notes.tabs.close")
			close.pressed.connect(_emit_tab_closed.bind(index))
			content.add_child(close)
	_refresh_history_buttons()
	if _active_index >= 0 and _active_index < _row.get_child_count():
		call_deferred("_ensure_active_visible", generation)


func _history_button(icon_path: String, tooltip_key: String) -> Button:
	var button: Button = Button.new()
	button.icon = load(icon_path) as Texture2D
	button.theme_type_variation = "NoteTabHistoryButton"
	button.custom_minimum_size = Vector2(28.0, 30.0)
	button.focus_mode = Control.FOCUS_NONE
	NotLightL10n.bind_tooltip(button, tooltip_key)
	return button


func _refresh_history_buttons() -> void:
	if _history_back != null:
		_history_back.disabled = not _can_go_back
	if _history_forward != null:
		_history_forward.disabled = not _can_go_forward


func _emit_tab_activated(index: int) -> void:
	tab_activated.emit(index)


func _emit_tab_closed(index: int) -> void:
	tab_closed.emit(index)


func _on_tab_gui_input(event: InputEvent, index: int, tab: Button) -> void:
	if event is not InputEventMouseButton:
		return
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	if mouse.button_index != MOUSE_BUTTON_MIDDLE or not mouse.pressed or _tabs.size() <= 1:
		return
	tab.accept_event()
	tab_closed.emit(index)


func _ensure_active_visible(generation: int) -> void:
	# Rebuilds can happen several times in the same frame (note rename, locale change,
	# tab-state refresh). Never retain a Control from an older row: by the time the
	# deferred layout pass runs it may already be detached and Godot correctly rejects
	# ensure_control_visible() for a non-descendant. Resolve the current active chip
	# only after the final rebuild has won.
	if generation != _rebuild_generation or _scroll == null or _row == null:
		return
	if _active_index < 0 or _active_index >= _row.get_child_count():
		return
	var active: Control = _row.get_child(_active_index) as Control
	if active == null or not is_instance_valid(active) or not active.is_inside_tree():
		return
	if not _scroll.is_ancestor_of(active):
		return
	_scroll.ensure_control_visible(active)


func _on_locale_changed(_locale: String) -> void:
	_rebuild()
