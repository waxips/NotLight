# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightAiTranscript
extends ScrollContainer

signal message_action(action: StringName, content: String)
signal context_requested(context: Dictionary)
const MAX_CARDS: int = 16
var _service: FormulaRenderService
var _stack: VBoxContainer
var _messages: VBoxContainer
var _empty: Label
var _cards: Array[PanelContainer] = []
var _records: Array[Dictionary] = []
var _bodies: Array[NotLightAiRichText] = []
var _actions: Array[Button] = []
var _plan_host: VBoxContainer
var _follow_tail: bool = true
var _busy: bool = false
var _role_fonts: TextFontRegistry = TextFontRegistry.new()
var _tail_queued: bool = false
var _return_scroll: int = 0
var _return_follow_tail: bool = true
var _reading_scale: float = 1.0


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	custom_minimum_size.y = 96.0
	clip_contents = true
	focus_mode = Control.FOCUS_NONE
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_stack = VBoxContainer.new()
	_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stack.add_theme_constant_override("separation", 12)
	add_child(_stack)
	_empty = Label.new()
	_empty.theme_type_variation = &"BodyMutedLabel"
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	NotLightL10n.bind_text(_empty, "ai.chat.empty")
	_stack.add_child(_empty)
	_messages = VBoxContainer.new()
	_messages.add_theme_constant_override("separation", 10)
	_messages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stack.add_child(_messages)
	_plan_host = VBoxContainer.new()
	_plan_host.add_theme_constant_override("separation", 8)
	_plan_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stack.add_child(_plan_host)
	get_v_scroll_bar().value_changed.connect(_scroll_changed)
	get_v_scroll_bar().changed.connect(_queue_tail)


func adjust_reading_scale(factor: float) -> void:
	_reading_scale = clampf(_reading_scale * factor, 0.85, 1.8)
	for body: NotLightAiRichText in _bodies:
		body.set_reading_scale(_reading_scale)

func set_formula_service(service: FormulaRenderService) -> void:
	_service = service


func sync(records: Array[Dictionary], force_tail: bool = false) -> void:
	var next: Array[Dictionary] = []
	for index: int in range(maxi(0, records.size() - MAX_CARDS), records.size()):
		next.append(records[index])
	var common: int = 0
	while common < mini(next.size(), _records.size()):
		var old: Dictionary = _records[common]
		var fresh: Dictionary = next[common]
		if old == fresh:
			common += 1
			continue
		if old.get("live", false) and fresh.get("live", false) and old.get("role") == fresh.get("role"):
			_bodies[common].set_live_text(str(fresh.get("content", "")))
			common += 1
			continue
		break
	while _cards.size() > common:
		var card: PanelContainer = _cards.pop_back()
		_bodies.pop_back()
		_messages.remove_child(card)
		card.queue_free()
	for index: int in range(common, next.size()):
		_add_card(next[index])
	_records = next.duplicate(true)
	_empty.visible = _records.is_empty() and _plan_host.get_child_count() == 0
	if force_tail and _plan_host.get_child_count() == 0:
		_follow_tail = true
	_queue_tail()


func _add_card(record: Dictionary) -> void:
	var user: bool = record.get("role") == "user"
	var system: bool = record.get("role") == "system"
	var live: bool = bool(record.get("live", false))
	var content: String = str(record.get("content", ""))
	var card: PanelContainer = PanelContainer.new()
	card.theme_type_variation = &"AiUserCard" if user else (&"AiPlanCard" if system else &"AiAssistantCard")
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.clip_contents = true
	_messages.add_child(card)
	_cards.append(card)
	var body: VBoxContainer = VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	card.add_child(body)
	var header: HBoxContainer = HBoxContainer.new()
	body.add_child(header)
	var avatar: Label = Label.new()
	avatar.text = "●" if user else ("✓" if system else "✦")
	avatar.theme_type_variation = &"AiRoleIcon"
	header.add_child(avatar)
	var role: Label = Label.new()
	role.theme_type_variation = &"AiRoleLabel"
	role.add_theme_font_override("font", _role_fonts.get_font(TextBlockStore.DEFAULT_FONT_FAMILY, TextBlockStore.FONT_STYLE_BOLD))
	NotLightL10n.bind_text(role, "ai.role.you" if user else ("ai.chat.system" if system else "ai.title"))
	header.add_child(role)
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var stamp: Label = Label.new()
	stamp.theme_type_variation = &"CaptionLabel"
	stamp.text = str(record.get("time", ""))
	header.add_child(stamp)
	var message: NotLightAiRichText = NotLightAiRichText.new()
	body.add_child(message)
	_bodies.append(message)
	message.configure(content, _service, not user and not live and not bool(record.get("literal", false)))
	message.set_reading_scale(_reading_scale)
	if user:
		var snapshot: Dictionary = record.get("context", {}) as Dictionary
		if not snapshot.is_empty() and (str(snapshot.get("scope", "none")) != "none" or snapshot.has("reply_reference")):
			var entities: Array = snapshot.get("entities", []) as Array
			var attachment: Button = Button.new()
			attachment.theme_type_variation = &"AiActionButton"
			attachment.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			attachment.focus_mode = Control.FOCUS_NONE
			attachment.text = NotLightL10n.text("ai.context.attachment", {"count": entities.size()}) if str(snapshot.get("scope", "none")) != "none" else NotLightL10n.text("ai.context.reference")
			attachment.icon = preload("res://assets/icons/pages.svg")
			attachment.expand_icon = true
			attachment.add_theme_constant_override("icon_max_width", 16)
			for state: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
				attachment.add_theme_color_override(state, NotLightTheme.semantic_color("text"))
			body.add_child(attachment)
			attachment.pressed.connect(func() -> void: context_requested.emit(snapshot.duplicate(true)))
	if not user and not live and not bool(record.get("literal", false)):
		var actions: HFlowContainer = HFlowContainer.new()
		actions.add_theme_constant_override("h_separation", 4)
		body.add_child(actions)
		_action(actions, "ai.copy", &"copy", content)
		_action(actions, "ai.insert", &"insert", content)
		_action(actions, "ai.chat.formulas_only", &"formulas_only", content)
		_more_actions(actions, content)


func _action(parent: Control, key: String, action: StringName, content: String) -> void:
	var button: Button = Button.new()
	button.theme_type_variation = &"AiActionButton"
	button.focus_mode = Control.FOCUS_NONE
	NotLightL10n.bind_text(button, key)
	parent.add_child(button)
	button.disabled = _busy and action != &"copy"
	button.pressed.connect(func() -> void: message_action.emit(action, content))
	if action != &"copy":
		_actions.append(button)


func _more_actions(parent: Control, content: String) -> void:
	var menu: MenuButton = MenuButton.new()
	menu.theme_type_variation = &"AiActionButton"
	menu.text = "⋯"
	menu.focus_mode = Control.FOCUS_NONE
	NotLightL10n.bind_tooltip(menu, "ai.chat.more")
	parent.add_child(menu)
	var popup: PopupMenu = menu.get_popup()
	var keys: Array[String] = ["ai.chat.short", "ai.chat.expand", "ai.chat.math", "rich.only_tables", "ai.chat.diagram"]
	var action_ids: Array[StringName] = [&"short", &"expand", &"math", &"tables_only", &"diagram"]
	for index: int in range(keys.size()):
		popup.add_item(NotLightL10n.text(keys[index]), index)
	popup.id_pressed.connect(func(id: int) -> void:
		if id >= 0 and id < action_ids.size():
			message_action.emit(action_ids[id], content))
	menu.disabled = _busy
	_actions.append(menu)


func set_busy(busy: bool) -> void:
	_busy = busy
	var retained: Array[Button] = []
	for button: Button in _actions:
		if is_instance_valid(button) and not button.is_queued_for_deletion():
			button.disabled = busy
			retained.append(button)
	_actions = retained


func set_plan_view(view: Control) -> void:
	var had_plan: bool = _plan_host.get_child_count() > 0
	if view != null and not had_plan:
		_return_scroll = scroll_vertical
		_return_follow_tail = _follow_tail
	for child: Node in _plan_host.get_children():
		_plan_host.remove_child(child)
		child.queue_free()
	if view != null:
		_plan_host.add_child(view)
	# Plan editing has its own view in the transcript viewport, not a long
	# appendix below the entire conversation. Restore the chat afterwards.
	_messages.visible = view == null
	_empty.visible = view == null and _records.is_empty()
	if view != null:
		_follow_tail = false
		scroll_vertical = 0
	elif had_plan:
		_restore_chat_scroll.call_deferred()


func _restore_chat_scroll() -> void:
	if _plan_host.get_child_count() > 0:
		return
	_follow_tail = _return_follow_tail
	if _follow_tail:
		_queue_tail()
	else:
		scroll_vertical = _return_scroll


func _scroll_changed(value: float) -> void:
	if _plan_host.get_child_count() > 0:
		return
	var bar: VScrollBar = get_v_scroll_bar()
	if not _tail_queued:
		_follow_tail = bar.max_value - bar.page - value < 32.0


func _queue_tail() -> void:
	if not _follow_tail or _tail_queued or _plan_host.get_child_count() > 0:
		return
	_tail_queued = true
	_scroll_tail.call_deferred()


func _scroll_tail() -> void:
	_tail_queued = false
	if _follow_tail and is_inside_tree() and _plan_host.get_child_count() == 0:
		scroll_vertical = int(get_v_scroll_bar().max_value)
