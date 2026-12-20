# SPDX-License-Identifier: GPL-3.0-or-later
# Godot 4.4.1: godot --headless --path . --script res://tools/notlight_ai_smoke_test.gd
extends SceneTree

var _failures: int = 0


# Tests must not overwrite an existing user's connection profile.
class SmokePanel extends NotLightAiPanel:
	func _save_profile() -> void:
		pass

	func _load_profile() -> void:
		_profile_scroll.hide()
		_main_box.show()
		_refresh_target()


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _run() -> void:
	_test_provider_contract()
	_test_stream_parser()
	_test_answer_conversion()
	_test_workspace_presentation()
	_test_plan_parser()
	_test_runtime()
	_test_long_local_export()
	await _test_panel_construction()
	if _failures == 0:
		print("NotLight AI foundation smoke test passed.")
	quit(0 if _failures == 0 else 1)


func _test_provider_contract() -> void:
	_check(NotLightAiProvider.normalize_endpoint("http://localhost:1234/") == "http://localhost:1234/v1", "LM Studio URL normalization")
	_check(NotLightAiProvider.normalize_endpoint("http://127.0.0.1:1234/v1") == NotLightAiProvider.DEFAULT_ENDPOINT, "Default endpoint")
	_check(NotLightAiProvider.normalize_endpoint("https://api.example.org/v1/") == "https://api.example.org/v1", "TLS URL normalization")
	for invalid: String in ["http://example.org/v1", "http://localhost.evil/v1", "https://user:pass@example.org/v1", "https://example.org/v1?secret=x", "file:///tmp/x"]:
		_check(NotLightAiProvider.normalize_endpoint(invalid).is_empty(), "Unsafe endpoint accepted: " + invalid)
	_check(NotLightAiProvider.model_ids({"data": [{"id": "model-a"}, {"id": "model-a"}, {"id": "model-b"}]}).size() == 2, "Model discovery deduplication")
	_check(NotLightAiProvider.assistant_text({"choices": [{"message": {"content": "Hello"}}]}) == "Hello", "Assistant response parsing")
	_check(NotLightAiProvider.assistant_text({"choices": [42]}).is_empty(), "Malformed response accepted")


func _valid_plan() -> Dictionary:
	return {"protocol": NotLightAiPlan.PROTOCOL, "objects": [{"type": "text", "content": "Solve x squared"}, {"type": "formula", "content": "x^2=4"}], "links": [[0, 1]]}


func _test_plan_parser() -> void:
	var plan: NotLightContentPlan = NotLightAiPlan.parse(JSON.stringify(_valid_plan()))
	_check(plan != null and plan.items.size() == 2 and plan.links.size() == 1, "Valid plan rejected")
	_check(NotLightAiPlan.parse("```json\n" + JSON.stringify(_valid_plan()) + "\n```") != null, "Fenced JSON rejected")
	for invalid_link: Variant in [[0, 0], [0, 9], [0, 1.5], ["0", 1]]:
		var malformed: Dictionary = _valid_plan()
		malformed["links"] = [invalid_link]
		_check(NotLightAiPlan.parse(JSON.stringify(malformed)) == null, "Invalid link accepted")
	var extra: Dictionary = _valid_plan()
	extra["delete"] = [1]
	_check(NotLightAiPlan.parse(JSON.stringify(extra)) == null, "Unknown mutation accepted")
	var unsupported: Dictionary = _valid_plan()
	unsupported["objects"] = [{"type": "shell", "content": "no"}]
	_check(NotLightAiPlan.parse(JSON.stringify(unsupported)) == null, "Unsupported object accepted")


func _test_runtime() -> void:
	var runtime: BoardRuntime = BoardRuntime.new()
	var seed: CreateTextBlockCommand = CreateTextBlockCommand.new(Rect2(10.0, 10.0, 140.0, 60.0), "Original")
	_check(runtime.commands.execute(seed, runtime), "Seed command failed")
	runtime.selection.set_single(seed.created_entity_id)
	var none_context: Dictionary = NotLightAiContext.capture(runtime, NotLightAiContext.Scope.NONE, Rect2())
	_check((none_context.get("entities", []) as Array).is_empty(), "No-context mode leaked board content")
	var selection_context: Dictionary = NotLightAiContext.capture(runtime, NotLightAiContext.Scope.SELECTION, Rect2())
	var selected: Array = selection_context.get("entities", []) as Array
	_check(selected.size() == 1 and str(selected[0].get("content", "")) == "Original", "Selection context failed")
	var plan: NotLightContentPlan = NotLightAiPlan.parse(JSON.stringify(_valid_plan()))
	if plan == null:
		_check(false, "Missing parsed plan")
		return
	_check(plan.layout(runtime, Vector2(10.0, 10.0)), "Layout failed to find free space")
	_check(plan.is_space_free(runtime), "Layout intersects existing object")
	var command: NotLightContentCreateCommand = NotLightContentCreateCommand.new(plan)
	_check(runtime.commands.execute(command, runtime), "Composite creation failed")
	_check(command.created_ids.size() == 3, "Expected two entities and one connection")
	if command.created_ids.size() != 3:
		return
	var ids: PackedInt64Array = command.created_ids.duplicate()
	_check(runtime.model.text_blocks.get_text(ids[0]) == "Solve x squared", "Text creation failed")
	_check(runtime.model.formulas.get_source(ids[1]) == "x^2=4", "Formula creation failed")
	_check(runtime.model.connectors.get_source_entity_id(ids[2]) == ids[0] and runtime.model.connectors.get_target_entity_id(ids[2]) == ids[1], "Connection endpoints wrong")
	_check(runtime.commands.undo(runtime), "One-step undo failed")
	for entity_id: int in ids:
		_check(not runtime.model.contains(entity_id), "Undo left an AI entity")
	_check(runtime.model.contains(seed.created_entity_id), "Undo removed original content")
	_check(runtime.commands.redo(runtime), "One-step redo failed")
	for entity_id: int in ids:
		_check(runtime.model.contains(entity_id), "Redo lost an AI entity")


func _test_panel_construction() -> void:
	var host: Control = Control.new()
	root.add_child(host)
	host.size = Vector2(1024.0, 680.0)
	host.theme = NotLightTheme.create_theme()
	var panel: NotLightAiPanel = SmokePanel.new()
	host.add_child(panel)
	_check(not panel.visible, "AI panel must not open by itself")
	_check(not panel._profile_scroll.visible and panel._main_box.visible, "Settings must start hidden")
	panel.show()
	panel._dock = true
	panel._update_geometry(true)
	await process_frame
	await process_frame
	_check(panel.size.x <= host.size.x and panel.get_rect().end.y <= host.size.y, "Dock overflowed host on first layout")
	_check(panel._send.text.is_empty() and panel._send.custom_minimum_size.x <= 44.0, "Send button must be compact")
	panel._toggle_profile()
	_check(panel._profile_scroll.visible and not panel._main_box.visible, "Settings overlay must replace chat")
	# Reproduce the reported synchronous close -> ownership -> close cycle.
	var events: Array[int] = [0]
	panel.interaction_region_changed.connect(func() -> void:
		events[0] += 1
		panel.close_panel())
	panel.visibility_changed.connect(func() -> void:
		if not panel.visible:
			panel.close_panel())
	panel.close_panel()
	_check(not panel.visible and not panel._closing and not panel._profile_scroll.visible, "Recursive close did not settle")
	_check(events[0] <= 2, "Close produced recursive geometry notifications")
	panel.close_panel()
	_check(events[0] <= 2, "Repeated close is not idempotent")
	await process_frame
	panel._light_context.button_pressed = false
	panel._pending_prompt = "Solve it"
	panel._pending_context = {"scope": "selection", "entities": [{"id": "17", "type": "formula", "content": "x^2=4"}]}
	panel._pending_request_text = "Solve it\n" + JSON.stringify(panel._pending_context)
	panel._add_display_pair(panel._pending_prompt, "x=2")
	panel._remember_exchange("x=2")
	panel._pending_context.clear()
	var history: Array[Dictionary] = panel._model_history()
	_check(history.size() == 2 and str(history[0]["content"]).contains("x^2=4"), "Previous board context missing from history")
	var captured: Dictionary = panel._display_history[0].get("context", {}) as Dictionary
	_check(not captured.is_empty(), "Sent context was not captured independently")
	panel._pending_prompt = ""
	panel._scope_changed(0)
	_check(panel._model_history().is_empty() and panel._display_history.size() == 2, "Scope reset must retain visible records only")
	var rich: NotLightAiRichText = NotLightAiRichText.new()
	host.add_child(rich)
	rich.size = Vector2(420.0, 100.0)
	rich.configure("**Bold**\n\n$$x=3$$", null, true)
	var pixels: Image = Image.create(200, 40, false, Image.FORMAT_RGBA8)
	pixels.fill(Color.WHITE)
	rich._textures["x=3"] = ImageTexture.create_from_image(pixels)
	rich._render()
	var math_block: PanelContainer = rich.get_child(rich.get_child_count() - 1) as PanelContainer
	_check(math_block != null and math_block.theme_type_variation == &"AiMathCard", "Display math must use its own block")
	host.queue_free()
	await process_frame


func _test_stream_parser() -> void:
	var stream: NotLightAiStream = NotLightAiStream.new()
	var line: String = "data: " + JSON.stringify({"choices": [{"delta": {"content": "Привет"}}]}) + "\r\n\r\n"
	var raw: PackedByteArray = (line + "data: {\"choices\":[{\"delta\":{\"content\":\"!\"},\"finish_reason\":\"stop\"}]}\n\ndata: [DONE]\n\n").to_utf8_buffer()
	for index: int in range(raw.size()):
		stream.feed_bytes(raw.slice(index, index + 1))
	_check(stream.answer_text() == "Привет!" and stream.is_complete() and stream.finish_reason() == "stop", "SSE split UTF-8 / event parse failed")
	stream.free()


func _test_answer_conversion() -> void:
	var plan: NotLightContentPlan = NotLightAiAnswer.to_plan("Solution: $$x^2=4$$ hence \\(x=2\\).")
	_check(plan != null and plan.items.size() == 5, "Mixed answer conversion failed")
	if plan != null and plan.items.size() == 5:
		_check(plan.items[1].kind == &"formula" and plan.items[1].content == "x^2=4" and plan.items[3].kind == &"formula", "Formula extraction failed")
	_check(NotLightAiAnswer.to_plan("Code: `$$x$$`") == null, "Code span incorrectly parsed as math")
	_check(NotLightAiAnswer.to_plan("Costs $5 and $10") == null, "Prices incorrectly parsed as math")


func _test_workspace_presentation() -> void:
	var record: Dictionary = NotLightAiMarkup.board_record("## Heading\n**Bold** and *italic*")
	_check(str(record.get("text")) == "Heading\nBold and italic", "Markdown remains in board text")
	_check((record.get("style_runs") as Array).size() == 3, "Native style runs missing")
	var mixed: NotLightContentPlan = NotLightAiAnswer.to_plan("Here $C$ is a constant. $$x^2=4$$")
	_check(mixed != null and mixed.items.size() == 2, "Single inline variable split the sentence")
	var only: NotLightContentPlan = NotLightAiAnswer.formulas_only("$$x^2=4$$ and $$x^2=4$$; $C$")
	_check(only != null and only.items.size() == 1, "Formula-only conversion did not deduplicate")
	var plan: NotLightContentPlan = NotLightAiPlan.parse(JSON.stringify(_valid_plan()))
	if plan == null:
		return
	plan.layout_mode = NotLightContentPlan.Layout.GRID
	var runtime: BoardRuntime = BoardRuntime.new()
	_check(plan.layout(runtime, Vector2.ZERO), "Grid layout failed")
	_check(not plan.items[0].bounds.intersects(plan.items[1].bounds), "Grid items overlap")
	var host: Control = Control.new()
	root.add_child(host)
	var editor: NotLightAiPlanEditor = NotLightAiPlanEditor.new()
	host.add_child(editor)
	editor.configure(plan, null)
	editor._link_checks[0].button_pressed = false
	var edited: NotLightContentPlan = editor.build_plan()
	_check(edited != null and edited.links.is_empty(), "Link exclusion failed")
	editor._checks[0].button_pressed = false
	edited = editor.build_plan()
	_check(edited != null and edited.items.size() == 1 and edited.links.is_empty(), "Item exclusion failed")
	var transcript: NotLightAiTranscript = NotLightAiTranscript.new()
	host.add_child(transcript)
	var records: Array[Dictionary] = [{"role": "user", "content": "Hi"}, {"role": "assistant", "content": "A", "live": true}]
	transcript.sync(records)
	var first: PanelContainer = transcript._cards[0]
	records[1]["content"] = "Answer"
	transcript.sync(records)
	_check(transcript._cards[0] == first and transcript._cards.size() == 2, "Streaming replaced earlier card")
	transcript.sync(records, true)
	host.queue_free()


func _test_long_local_export() -> void:
	var answer: String = ""
	for index: int in range(15):
		answer += "Step %d. Explanation.\n\n$$x=%d$$\n\n" % [index + 1, index]
	var plan: NotLightContentPlan = NotLightAiAnswer.to_plan(answer, false)
	_check(plan != null and plan.items.size() == 30, "Long mixed answer exceeds old model-only limit")
	var plain: NotLightContentPlan = NotLightAiAnswer.to_plan("**Plain prose only.**", false)
	_check(plain != null and plain.items.size() == 1, "Plain response must also insert")
	var bare: NotLightContentPlan = NotLightAiAnswer.formulas_only("We solve it:\n-4x = -20 + 8\n\n```math\n\\frac{-12}{-4}=3\n```\n\n\\begin{aligned}x&=3\\end{aligned}")
	_check(bare != null and bare.items.size() == 3, "Bare, fenced and aligned math extraction failed")
	_check(NotLightAiAnswer.formulas_only("Date: 2026-12-06\n2026-12-06\n```python\nx=3\n```\nCosts $5 and $10") == null, "Code or dates misclassified as math")
	var objects: Array[Dictionary] = []
	for index: int in range(15):
		objects.append({"type": "formula", "content": "x=%d" % index})
	var json: String = JSON.stringify({"protocol": NotLightAiPlan.PROTOCOL, "objects": objects, "links": []})
	_check(NotLightAiPlan.parse(json) == null, "Model limit must remain at 12")
	_check(NotLightAiPlan.parse(json, true) != null, "Local plan editor rejected a longer trusted plan")
