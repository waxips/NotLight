# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightAiPlanEditor
extends PanelContainer

signal draft_changed
signal refresh_requested
var _original: NotLightContentPlan
var _checks: Array[CheckBox] = []
var _link_checks: Array[CheckBox] = []
var _editors: Array[TextEdit] = []
var _layout_choice: OptionButton
var _style_choice: OptionButton
var _bodies: Array[NotLightAiRichText] = []
var _edit_button: Button
var _service: FormulaRenderService


func configure(plan: NotLightContentPlan, service: FormulaRenderService) -> void:
	_original = plan
	_service = service
	theme_type_variation = &"AiPlanCard"
	var stack: VBoxContainer = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 8)
	add_child(stack)
	var heading: Label = Label.new()
	heading.theme_type_variation = &"SectionLabel"
	NotLightL10n.bind_text(heading, "ai.plan.preview")
	stack.add_child(heading)
	var help: Label = Label.new()
	help.theme_type_variation = &"CaptionLabel"
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	NotLightL10n.bind_text(help, "ai.plan.edit_help")
	stack.add_child(help)
	_layout_choice = OptionButton.new()
	_layout_choice.fit_to_longest_item = false
	for key: String in ["ai.plan.column", "ai.plan.grid", "ai.plan.row"]:
		_layout_choice.add_item(NotLightL10n.text(key))
	_layout_choice.select(plan.layout_mode)
	stack.add_child(_layout_choice)
	_layout_choice.item_selected.connect(func(_index: int) -> void: draft_changed.emit())
	_style_choice = OptionButton.new()
	_style_choice.fit_to_longest_item = false
	_style_choice.add_item(NotLightL10n.text("ai.plan.style_plain"))
	_style_choice.add_item(NotLightL10n.text("ai.plan.style_cards"))
	_style_choice.select(1 if plan.card_style else 0)
	stack.add_child(_style_choice)
	_style_choice.item_selected.connect(func(_index: int) -> void: draft_changed.emit())
	_edit_button = Button.new()
	_edit_button.toggle_mode = true
	NotLightL10n.bind_text(_edit_button, "ai.plan.edit")
	stack.add_child(_edit_button)
	for index: int in range(plan.items.size()):
		var item: NotLightContentItem = plan.items[index]
		var card: PanelContainer = PanelContainer.new()
		card.theme_type_variation = &"AiAssistantCard"
		stack.add_child(card)
		var column: VBoxContainer = VBoxContainer.new()
		card.add_child(column)
		var check: CheckBox = CheckBox.new()
		check.text = "%d · %s" % [index + 1, NotLightL10n.text("rich.document" if item.kind == &"document" else ("rich.table" if item.kind == &"table" else ("ai.type.formula" if item.kind == &"formula" else "ai.type.text")))]
		check.button_pressed = true
		column.add_child(check)
		_checks.append(check)
		check.toggled.connect(func(_pressed: bool) -> void: draft_changed.emit())
		var body: NotLightAiRichText = NotLightAiRichText.new()
		column.add_child(body)
		_bodies.append(body)
		body.configure("$$" + item.content + "$$" if item.kind == &"formula" else item.content, service, true)
		var editor: TextEdit = TextEdit.new()
		editor.theme_type_variation = &"InspectorTextEdit"
		editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		editor.custom_minimum_size.y = 90.0
		editor.text = item.content
		column.add_child(editor)
		editor.hide()
		_editors.append(editor)
		editor.text_changed.connect(func() -> void: draft_changed.emit())
		_edit_button.toggled.connect(func(editing: bool) -> void:
			editor.visible = editing
			body.visible = not editing)
	for edge: Vector2i in plan.links:
		var link: CheckBox = CheckBox.new()
		link.text = NotLightL10n.text("ai.plan.link", {"from": edge.x + 1, "to": edge.y + 1})
		link.button_pressed = true
		stack.add_child(link)
		_link_checks.append(link)
		link.toggled.connect(func(_pressed: bool) -> void: draft_changed.emit())
	var refresh: Button = Button.new()
	NotLightL10n.bind_text(refresh, "ai.plan.refresh")
	stack.add_child(refresh)
	refresh.pressed.connect(func() -> void: refresh_requested.emit())


func build_plan() -> NotLightContentPlan:
	if _original == null:
		return null
	var objects: Array[Dictionary] = []
	var mapping: Dictionary = {}
	for index: int in range(_checks.size()):
		if not _checks[index].button_pressed:
			continue
		mapping[index] = objects.size()
		objects.append({"type": str(_original.items[index].kind), "content": _editors[index].text.strip_edges()})
	var edges: Array = []
	for index: int in range(_original.links.size()):
		var edge: Vector2i = _original.links[index]
		if _link_checks[index].button_pressed and mapping.has(edge.x) and mapping.has(edge.y):
			edges.append([mapping[edge.x], mapping[edge.y]])
	var plan: NotLightContentPlan = NotLightAiPlan.parse(JSON.stringify({"protocol": NotLightAiPlan.PROTOCOL, "objects": objects, "links": edges}), true)
	if plan != null:
		plan.layout_mode = _layout_choice.selected
		plan.card_style = _style_choice.selected == 1
	return plan


func accept_draft() -> void:
	for index: int in range(_editors.size()):
		var content: String = _editors[index].text.strip_edges()
		var kind: StringName = _original.items[index].kind
		_bodies[index].configure("$$" + content + "$$" if kind == &"formula" else content, _service, true)
