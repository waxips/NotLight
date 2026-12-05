# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotePreviewEditor
extends ScrollContainer

signal content_replace_requested(start_offset: int, end_offset: int, replacement: String, keep_live_editor: bool, expected_source: String)
signal note_link_requested(target: String, open_in_new_tab: bool)
signal source_edit_requested
signal source_edit_at_requested(source_offset: int)
signal asset_preview_requested(asset_id: String)
signal video_extract_requested(asset_id: String, mode: int, position_seconds: float)

const MAX_INLINE_EDITOR_HEIGHT: float = 560.0
const MIN_INLINE_EDITOR_HEIGHT: float = 32.0
const MAX_NOTE_MODULE_LIVE_SURFACES: int = 8
const PROGRESSIVE_REBUILD_BUDGET_USEC: int = 2200
const PROGRESSIVE_MIN_BLOCKS_PER_FRAME: int = 3
const PROGRESSIVE_MAX_BLOCKS_PER_FRAME: int = 18
const HEADING_FONT_SIZES: Array[int] = [32, 27, 23, 20, 18, 16]

var _markdown: String = ""
var _blocks: Array[Dictionary] = []
var _stack: VBoxContainer
var _active_inline_start: int = -1
var _active_inline_end: int = -1
var _active_inline_expected_source: String = ""
var _active_inline_shell: PanelContainer
var _active_inline_rendered: Control
var _active_inline_editor: TextEdit
var _pending_inline_source_offset: int = -1
var _pending_inline_shell: PanelContainer
var _pending_inline_block: Dictionary = {}
var _rebuilding: bool = false
var _formula_service: FormulaRenderService
var _asset_library: AssetLibraryService
var _image_cache: ImageAssetCache
var _video_media: VideoMediaService
var _audio_media: AudioMediaService
var _pdf_media: PdfMediaService
var _module_registry: ModuleRegistry
var _app_settings: AppSettingsStore
var _embed_live_budget: int = AppSettingsStore.DEFAULT_NOTE_EMBED_LIVE_MEDIA
var _embed_rich_preview: bool = true
var _embed_live_order: Array[NoteResourceEmbedBlock] = []
var _embed_blocks: Array[NoteResourceEmbedBlock] = []
var _module_live_budget: int = 1
var _module_live_order: Array[NoteModuleEmbedBlock] = []
var _callout_fold_state: Dictionary = {}
var _progressive_rebuild_active: bool = false
var _progressive_next_block: int = 0
var _progressive_restore_scroll: int = -1
var _hybrid_editing_enabled: bool = false


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	var vertical_bar: VScrollBar = get_v_scroll_bar()
	vertical_bar.theme_type_variation = "NoteScrollBar"
	vertical_bar.custom_minimum_size = Vector2(11.0, 0.0)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stack = VBoxContainer.new()
	_stack.name = "NotePreviewStack"
	_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stack.add_theme_constant_override("separation", 7)
	add_child(_stack)


func _exit_tree() -> void:
	if _app_settings != null and _app_settings.settings_changed.is_connected(_on_settings_changed):
		_app_settings.settings_changed.disconnect(_on_settings_changed)
	deactivate_live_surfaces()


func deactivate_live_surfaces() -> void:
	# Notes preview nodes stay inside the scene tree while the workspace overlay is
	# merely hidden. Explicitly release every materialized/pending media surface so
	# a looping Video/Audio embed cannot outlive the Notes surface that owns it.
	for block: NoteResourceEmbedBlock in _embed_blocks:
		if block != null and is_instance_valid(block):
			block.deactivate_live()
	_embed_live_order.clear()
	deactivate_module_embeds()


func deactivate_module_embeds() -> void:
	for module_block: NoteModuleEmbedBlock in _module_live_order:
		if module_block != null and is_instance_valid(module_block):
			module_block.deactivate_live()
	_module_live_order.clear()


func configure(
	formula_service: FormulaRenderService = null,
	asset_library: AssetLibraryService = null,
	image_cache: ImageAssetCache = null,
	video_media: VideoMediaService = null,
	audio_media: AudioMediaService = null,
	pdf_media: PdfMediaService = null,
	app_settings: AppSettingsStore = null,
	module_registry: ModuleRegistry = null
) -> void:
	deactivate_live_surfaces()
	if _app_settings != null and _app_settings.settings_changed.is_connected(_on_settings_changed):
		_app_settings.settings_changed.disconnect(_on_settings_changed)
	_formula_service = formula_service
	_asset_library = asset_library
	_image_cache = image_cache
	_video_media = video_media
	_audio_media = audio_media
	_pdf_media = pdf_media
	_module_registry = module_registry
	_app_settings = app_settings
	if _app_settings != null:
		if not _app_settings.settings_changed.is_connected(_on_settings_changed):
			_app_settings.settings_changed.connect(_on_settings_changed)
		_apply_embed_budget(_app_settings.get_snapshot())
	else:
		_embed_live_budget = AppSettingsStore.DEFAULT_NOTE_EMBED_LIVE_MEDIA
		_module_live_budget = 1
		_embed_rich_preview = true


func set_hybrid_editing_enabled(enabled: bool) -> void:
	if _hybrid_editing_enabled == enabled:
		return
	flush_pending_edits()
	_hybrid_editing_enabled = enabled
	_reset_inline_edit_state()
	if _stack == null or _rebuilding:
		return
	var old_scroll: int = scroll_vertical
	_rebuild()
	call_deferred("_restore_scroll", old_scroll)


func is_hybrid_editing_enabled() -> bool:
	return _hybrid_editing_enabled


func set_markdown(markdown: String, preserve_scroll: bool = true) -> void:
	if markdown == _markdown and not _rebuilding:
		return
	_cancel_progressive_rebuild()
	var old_scroll: int = scroll_vertical
	_markdown = markdown
	_blocks = NoteMarkdownBlocks.parse(markdown)
	_reset_inline_edit_state()
	_rebuild()
	if preserve_scroll:
		call_deferred("_restore_scroll", old_scroll)


func set_markdown_progressive(markdown: String, preserve_scroll: bool = true) -> void:
	if markdown == _markdown and not _rebuilding:
		return
	_cancel_progressive_rebuild()
	_markdown = markdown
	_blocks = NoteMarkdownBlocks.parse(markdown)
	_reset_inline_edit_state()
	_progressive_restore_scroll = scroll_vertical if preserve_scroll else 0
	_prepare_progressive_rebuild()
	_build_progressive_chunk()


func get_markdown() -> String:
	return _markdown


func request_scroll_restore(value: int) -> void:
	var safe_value: int = maxi(0, value)
	if _progressive_rebuild_active:
		_progressive_restore_scroll = safe_value
		return
	call_deferred("_restore_scroll", safe_value)


func flush_pending_edits() -> void:
	_commit_active_inline()


func _process(_delta: float) -> void:
	if _progressive_rebuild_active:
		_build_progressive_chunk()


func _prepare_progressive_rebuild() -> void:
	_reset_inline_edit_state()
	_rebuilding = true
	_progressive_rebuild_active = true
	_progressive_next_block = 0
	deactivate_live_surfaces()
	_embed_blocks.clear()
	for child: Node in _stack.get_children():
		_stack.remove_child(child)
		child.queue_free()
	if _blocks.is_empty():
		_stack.add_child(_empty_state_control())
		_finish_progressive_rebuild()
		return
	set_process(true)


func _build_progressive_chunk() -> void:
	if not _progressive_rebuild_active:
		return
	var started_usec: int = Time.get_ticks_usec()
	var built: int = 0
	while _progressive_next_block < _blocks.size() and built < PROGRESSIVE_MAX_BLOCKS_PER_FRAME:
		var block: Dictionary = _blocks[_progressive_next_block]
		var control: Control = _block_control(block, _progressive_next_block)
		if control != null:
			_stack.add_child(control)
		_progressive_next_block += 1
		built += 1
		if built >= PROGRESSIVE_MIN_BLOCKS_PER_FRAME and Time.get_ticks_usec() - started_usec >= PROGRESSIVE_REBUILD_BUDGET_USEC:
			break
	if _progressive_next_block >= _blocks.size():
		_finish_progressive_rebuild()


func _finish_progressive_rebuild() -> void:
	_progressive_rebuild_active = false
	_rebuilding = false
	set_process(false)
	var restore_scroll: int = _progressive_restore_scroll
	_progressive_restore_scroll = -1
	call_deferred("_restore_scroll", maxi(restore_scroll, 0))


func _cancel_progressive_rebuild() -> void:
	if not _progressive_rebuild_active:
		return
	_progressive_rebuild_active = false
	_rebuilding = false
	_progressive_next_block = 0
	_progressive_restore_scroll = -1
	set_process(false)


func _restore_scroll(value: int) -> void:
	scroll_vertical = value


func _rebuild(preserve_pending_inline: bool = false) -> void:
	_reset_inline_edit_state(preserve_pending_inline)
	_rebuilding = true
	deactivate_live_surfaces()
	_embed_blocks.clear()
	for child: Node in _stack.get_children():
		_stack.remove_child(child)
		child.queue_free()
	if _blocks.is_empty():
		_stack.add_child(_empty_state_control())
		_rebuilding = false
		return
	for index: int in range(_blocks.size()):
		var block: Dictionary = _blocks[index]
		var control: Control = _block_control(block, index)
		if control != null:
			_stack.add_child(control)
	_rebuilding = false
	if preserve_pending_inline and _pending_inline_source_offset >= 0:
		call_deferred("_resume_pending_inline_edit")


func _block_control(block: Dictionary, block_index: int) -> Control:
	var type_name: StringName = StringName(str(block.get("type", NoteMarkdownBlocks.TYPE_PARAGRAPH)))
	if type_name == NoteMarkdownBlocks.TYPE_RULE:
		var separator: HSeparator = HSeparator.new()
		separator.custom_minimum_size = Vector2(0.0, 18.0)
		return _editable_shell(separator, block, true)
	var direct_hybrid_edit: bool = type_name != NoteMarkdownBlocks.TYPE_EMBED and type_name != NoteMarkdownBlocks.TYPE_MODULE_EMBED
	var content: Control = _content_for_block(block, type_name)
	return _editable_shell(content, block, direct_hybrid_edit)


func _content_for_block(block: Dictionary, type_name: StringName) -> Control:
	match type_name:
		NoteMarkdownBlocks.TYPE_CODE:
			return _code_block(block)
		NoteMarkdownBlocks.TYPE_MATH:
			return _math_block(block)
		NoteMarkdownBlocks.TYPE_EMBED:
			return _resource_embed_block(block)
		NoteMarkdownBlocks.TYPE_MODULE_EMBED:
			return _module_embed_block(block)
		NoteMarkdownBlocks.TYPE_FRONTMATTER:
			return _frontmatter_block(block)
		NoteMarkdownBlocks.TYPE_TASKS:
			return _tasks_block(block)
		NoteMarkdownBlocks.TYPE_TABLE:
			return _table_block(block)
		NoteMarkdownBlocks.TYPE_HEADING:
			return _heading_block(block)
		NoteMarkdownBlocks.TYPE_QUOTE:
			return _quote_block(block)
		NoteMarkdownBlocks.TYPE_LIST:
			return _list_block(block)
	return _paragraph_block(block)


func _editable_shell(content: Control, block: Dictionary, direct_hybrid_edit: bool) -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = "NotePreviewBlockPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.mouse_default_cursor_shape = Control.CURSOR_IBEAM if _hybrid_editing_enabled and direct_hybrid_edit else Control.CURSOR_ARROW
	panel.set_meta("note_block_start", int(block.get("start", 0)))
	panel.set_meta("note_block_end", int(block.get("end", int(block.get("start", 0)))))
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(content)
	if _hybrid_editing_enabled and not direct_hybrid_edit:
		NotLightL10n.bind_tooltip(panel, "notes.hybrid.embed_edit_hint")
	if _hybrid_editing_enabled and direct_hybrid_edit:
		# Hybrid behaves as a live Markdown surface. Every non-interactive point of a
		# rendered block is a generous edit target; links/buttons keep their native
		# semantics. The editor is opened in-place and the rendered node is retained
		# underneath, so leaving an unchanged block is an instant reveal rather than a
		# full-note rebuild.
		_bind_hybrid_edit_targets(content, panel, block)
	panel.gui_input.connect(_on_block_shell_gui_input.bind(panel, block, direct_hybrid_edit))
	return panel


func _on_block_shell_gui_input(event: InputEvent, shell: PanelContainer, block: Dictionary, direct_hybrid_edit: bool) -> void:
	if event is not InputEventMouseButton:
		return
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	if mouse.button_index != MOUSE_BUTTON_LEFT or not mouse.pressed:
		return
	if _hybrid_editing_enabled and direct_hybrid_edit:
		_request_inline_edit(shell, block, int(block.get("start", 0)))
		shell.accept_event()
	elif _hybrid_editing_enabled and mouse.double_click:
		_request_inline_edit(shell, block, int(block.get("start", 0)))
		shell.accept_event()
	elif not _hybrid_editing_enabled and mouse.double_click:
		source_edit_at_requested.emit(int(block.get("start", 0)))


func _bind_hybrid_edit_targets(control: Control, shell: PanelContainer, block: Dictionary) -> void:
	# Built-in child controls often consume mouse input before a PanelContainer can
	# see it. Bind the actual rendered descendants so table cells, task labels,
	# callouts, code and formula surfaces all obey the same one-click contract.
	if control is BaseButton:
		return
	control.mouse_default_cursor_shape = Control.CURSOR_IBEAM
	if control is RichTextLabel:
		var rich: RichTextLabel = control as RichTextLabel
		if not rich.has_meta("notlight_hybrid_precise_bound"):
			rich.gui_input.connect(_on_hybrid_rich_text_input.bind(rich, shell, block))
	elif control is TextEdit:
		var text_edit: TextEdit = control as TextEdit
		text_edit.gui_input.connect(_on_hybrid_nested_text_input.bind(text_edit, shell, block))
	else:
		if control.mouse_filter == Control.MOUSE_FILTER_STOP:
			control.mouse_filter = Control.MOUSE_FILTER_PASS
		control.gui_input.connect(_on_hybrid_generic_control_input.bind(control, shell, block))
	for child: Node in control.get_children():
		if child is Control:
			_bind_hybrid_edit_targets(child as Control, shell, block)


func _on_hybrid_generic_control_input(event: InputEvent, target: Control, shell: PanelContainer, block: Dictionary) -> void:
	if not _hybrid_editing_enabled or event is not InputEventMouseButton:
		return
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	if mouse.button_index == MOUSE_BUTTON_LEFT and mouse.pressed:
		var default_offset: int = int(block.get("start", 0))
		var source_offset: int = int(target.get_meta("notlight_hybrid_caret_offset", default_offset))
		_request_inline_edit(shell, block, source_offset)


func _on_hybrid_nested_text_input(event: InputEvent, text_edit: TextEdit, shell: PanelContainer, block: Dictionary) -> void:
	if not _hybrid_editing_enabled or event is not InputEventMouseButton:
		return
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	if mouse.button_index != MOUSE_BUTTON_LEFT or not mouse.pressed:
		return
	text_edit.accept_event()
	_request_inline_edit(shell, block, int(block.get("start", 0)))


func _on_hybrid_rich_text_input(event: InputEvent, label: RichTextLabel, shell: PanelContainer, block: Dictionary) -> void:
	if not _hybrid_editing_enabled or event is not InputEventMouseButton:
		return
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	if mouse.button_index != MOUSE_BUTTON_LEFT or not mouse.pressed:
		return
	if label.has_meta("notlight_meta_hovered") and bool(label.get_meta("notlight_meta_hovered")):
		return
	label.accept_event()
	_request_inline_edit(shell, block, int(block.get("start", 0)))


func _request_inline_edit(shell: PanelContainer, block: Dictionary, caret_source_offset: int) -> void:
	if shell == null or not is_instance_valid(shell):
		return
	if _has_active_inline_editor():
		if shell == _active_inline_shell:
			return
		_pending_inline_source_offset = clampi(caret_source_offset, 0, _markdown.length())
		_pending_inline_shell = shell
		_pending_inline_block = block.duplicate(true)
		_commit_active_inline()
		return
	_open_inline_editor(shell, block, caret_source_offset)


func _open_inline_editor(shell: PanelContainer, block: Dictionary, caret_source_offset: int = -1) -> void:
	if shell == null or not is_instance_valid(shell) or _has_active_inline_editor():
		return
	var start: int = int(block.get("start", 0))
	var end: int = int(block.get("end", start))
	var expected_source: String = str(block.get("raw", ""))
	var rendered: Control = shell.get_child(0) as Control if shell.get_child_count() > 0 and shell.get_child(0) is Control else null
	if rendered == null:
		return
	rendered.visible = false
	var editor: TextEdit = TextEdit.new()
	editor.theme_type_variation = "NoteHybridInlineEdit"
	editor.text = expected_source
	editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	editor.scroll_fit_content_height = true
	editor.scroll_smooth = true
	NotLightL10n.bind_placeholder_text(editor, "notes.preview.block_placeholder")
	editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var block_type: StringName = StringName(str(block.get("type", NoteMarkdownBlocks.TYPE_PARAGRAPH)))
	if block_type == NoteMarkdownBlocks.TYPE_HEADING:
		var heading_level: int = clampi(int(block.get("level", 1)), 1, HEADING_FONT_SIZES.size())
		editor.add_theme_font_size_override("font_size", HEADING_FONT_SIZES[heading_level - 1])
	var line_count: int = maxi(1, editor.text.count("\n") + 1)
	editor.custom_minimum_size = Vector2(0.0, clampf(float(line_count * 25 + 12), MIN_INLINE_EDITOR_HEIGHT, MAX_INLINE_EDITOR_HEIGHT))
	shell.add_child(editor)
	_active_inline_start = start
	_active_inline_end = end
	_active_inline_expected_source = expected_source
	_active_inline_shell = shell
	_active_inline_rendered = rendered
	_active_inline_editor = editor
	editor.focus_exited.connect(_on_inline_editor_focus_exited.bind(editor))
	editor.gui_input.connect(_on_inline_editor_gui_input.bind(editor))
	var local_caret_offset: int = clampi(caret_source_offset - start, 0, editor.text.length()) if caret_source_offset >= start else 0
	var caret_line: int = 0
	var caret_column: int = local_caret_offset
	if local_caret_offset > 0:
		var prefix: String = editor.text.substr(0, local_caret_offset)
		caret_line = prefix.count("\n")
		var last_newline: int = prefix.rfind("\n")
		caret_column = local_caret_offset if last_newline < 0 else local_caret_offset - last_newline - 1
	editor.set_caret_line(caret_line)
	editor.set_caret_column(caret_column)
	editor.grab_focus()


func _on_inline_editor_focus_exited(editor: TextEdit) -> void:
	# Focus loss from editor A can be delivered before the click that opens editor B.
	# Bind the deferred commit to A itself: a stale callback is never allowed to see
	# B as "the active editor" and instantly close it before B grabs focus.
	call_deferred("_commit_active_inline_if_focus_left", editor)


func _commit_active_inline_if_focus_left(editor: TextEdit) -> void:
	if editor == null or not is_instance_valid(editor):
		return
	if editor != _active_inline_editor or not _has_active_inline_editor():
		return
	if editor.has_focus():
		return
	_commit_active_inline()


func _on_inline_editor_gui_input(event: InputEvent, editor: TextEdit) -> void:
	if editor != _active_inline_editor or event is not InputEventKey:
		return
	var key: InputEventKey = event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.keycode == KEY_ESCAPE:
		_cancel_active_inline()
		editor.accept_event()
		return
	if key.ctrl_pressed and (key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER):
		_commit_active_inline()
		editor.release_focus()


func _has_active_inline_editor() -> bool:
	return _active_inline_start >= 0 and _active_inline_editor != null and is_instance_valid(_active_inline_editor)


func _commit_active_inline() -> void:
	if not _has_active_inline_editor():
		return
	var editor: TextEdit = _active_inline_editor
	var replacement: String = editor.text
	var start: int = _active_inline_start
	var end: int = _active_inline_end
	var expected_source: String = _active_inline_expected_source
	var pending_offset: int = _pending_inline_source_offset
	if pending_offset >= end:
		pending_offset += replacement.length() - (end - start)
	_pending_inline_source_offset = pending_offset
	if replacement == expected_source:
		# The empty-note editor is the rendered Hybrid surface itself. Keep it alive
		# when focus merely moves away; non-empty blocks instantly reveal their retained
		# rendered node without rebuilding the document.
		if _active_inline_rendered == null:
			_pending_inline_source_offset = -1
			return
		_restore_active_rendered_block()
		_reset_inline_edit_state(true)
		_resume_pending_inline_edit()
		return
	var next_markdown: String = _markdown.substr(0, start) + replacement + _markdown.substr(end)
	_reset_inline_edit_state(true)
	_markdown = next_markdown
	_blocks = NoteMarkdownBlocks.parse(_markdown)
	_rebuild(true)
	# The preview has already applied the exact optimistic patch locally. The owner
	# validates expected_source and persists it; on failure it restores authoritative
	# Markdown via set_markdown(). This removes save/rebuild latency from live preview.
	content_replace_requested.emit(start, end, replacement, true, expected_source)


func _cancel_active_inline() -> void:
	if not _has_active_inline_editor():
		return
	_pending_inline_source_offset = -1
	_pending_inline_shell = null
	_pending_inline_block = {}
	_restore_active_rendered_block()
	_reset_inline_edit_state()


func _restore_active_rendered_block() -> void:
	if _active_inline_editor != null and is_instance_valid(_active_inline_editor):
		var editor: TextEdit = _active_inline_editor
		if editor.get_parent() != null:
			editor.get_parent().remove_child(editor)
		editor.queue_free()
	if _active_inline_rendered != null and is_instance_valid(_active_inline_rendered):
		_active_inline_rendered.visible = true


func _reset_inline_edit_state(preserve_pending: bool = false) -> void:
	_active_inline_start = -1
	_active_inline_end = -1
	_active_inline_expected_source = ""
	_active_inline_shell = null
	_active_inline_rendered = null
	_active_inline_editor = null
	if not preserve_pending:
		_pending_inline_source_offset = -1
		_pending_inline_shell = null
		_pending_inline_block = {}


func _resume_pending_inline_edit() -> void:
	if _pending_inline_source_offset < 0 or not _hybrid_editing_enabled or _rebuilding:
		return
	var requested_offset: int = _pending_inline_source_offset
	var direct_shell: PanelContainer = _pending_inline_shell
	var direct_block: Dictionary = _pending_inline_block
	_pending_inline_source_offset = -1
	_pending_inline_shell = null
	_pending_inline_block = {}
	# If editor A was unchanged, block B is still the exact rendered node that was
	# clicked. Open it directly instead of rediscovering it from offsets. A changed
	# A rebuilds the stack, so the old B shell is detached and we safely fall back
	# to the reparsed source offset below.
	if direct_shell != null and is_instance_valid(direct_shell) and direct_shell.is_inside_tree() and direct_shell.get_parent() == _stack and not direct_block.is_empty():
		_open_inline_editor(direct_shell, direct_block, requested_offset)
		return
	var block: Dictionary = _block_for_source_offset(requested_offset)
	if block.is_empty():
		return
	var shell: PanelContainer = _shell_for_block_start(int(block.get("start", -1)))
	if shell != null:
		_open_inline_editor(shell, block, requested_offset)


func _block_for_source_offset(source_offset: int) -> Dictionary:
	for block: Dictionary in _blocks:
		var start: int = int(block.get("start", 0))
		var end: int = int(block.get("end", start))
		if source_offset >= start and (source_offset < end or (start == end and source_offset == start)):
			return block
	return {}


func _shell_for_block_start(block_start: int) -> PanelContainer:
	if _stack == null:
		return null
	for child: Node in _stack.get_children():
		if child is PanelContainer and child.has_meta("note_block_start") and int(child.get_meta("note_block_start")) == block_start:
			return child as PanelContainer
	return null


func _frontmatter_block(block: Dictionary) -> Control:
	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 5)
	var title: Label = Label.new()
	NotLightL10n.bind_text(title, "notes.preview.properties")
	title.theme_type_variation = "CaptionStrongLabel"
	root.add_child(title)
	var raw: String = str(block.get("raw", "")).replace("\r\n", "\n")
	var lines: PackedStringArray = raw.split("\n", true)
	var body: PackedStringArray = PackedStringArray()
	for index: int in range(1, lines.size()):
		var clean: String = lines[index].strip_edges()
		if clean == "---" or clean == "...":
			break
		body.append(lines[index])
	var text: String = "\n".join(body).strip_edges()
	var label: RichTextLabel = _rich_label("[code]%s[/code]" % NoteInlineMarkup.escape_bbcode(text))
	label.add_theme_color_override("default_color", NotLightTheme.semantic_color("text_muted"))
	root.add_child(label)
	return root


func _heading_block(block: Dictionary) -> Control:
	var raw: String = str(block.get("raw", "")).strip_edges()
	var level: int = clampi(int(block.get("level", 1)), 1, 6)
	var prefix_length: int = level + 1
	var text: String = raw.substr(prefix_length) if raw.length() >= prefix_length else raw
	var label: RichTextLabel = _rich_label(NoteInlineMarkup.to_bbcode(text))
	label.add_theme_font_size_override("normal_font_size", HEADING_FONT_SIZES[level - 1])
	label.add_theme_font_size_override("bold_font_size", HEADING_FONT_SIZES[level - 1])
	label.text = "[b]%s[/b]" % NoteInlineMarkup.to_bbcode(text)
	_attach_precise_source_navigation(label, block, text, maxi(0, raw.find(text)))
	return label


func _math_block(block: Dictionary) -> Control:
	var source_raw: String = str(block.get("raw", ""))
	var raw: String = source_raw.strip_edges()
	var source: String = raw
	if source.begins_with("$$"):
		source = source.substr(2)
	if source.ends_with("$$"):
		source = source.substr(0, maxi(0, source.length() - 2))
	source = source.strip_edges()
	# NoteFormulaBlock owns centering internally. Keep the block itself full-width
	# so its responsive layout can measure the actual Notes column instead of a
	# shrink-to-content CenterContainer minimum.
	var formula: NoteFormulaBlock = NoteFormulaBlock.new()
	formula.configure(_formula_service, source)
	var raw_offset: int = maxi(0, source_raw.find(raw))
	var latex_offset: int = maxi(0, raw.find(source))
	formula.set_meta("notlight_hybrid_caret_offset", int(block.get("start", 0)) + raw_offset + latex_offset)
	return formula


func _resource_embed_block(block: Dictionary) -> Control:
	var parsed: Dictionary = NoteResourceEmbed.parse_exact(str(block.get("raw", "")))
	var embed: NoteResourceEmbedBlock = NoteResourceEmbedBlock.new()
	embed.configure(
		_asset_library,
		_image_cache,
		_video_media,
		_audio_media,
		_pdf_media,
		str(parsed.get("hash_sha256", "")),
		str(parsed.get("caption", "")),
		_embed_rich_preview
	)
	embed.preview_requested.connect(func(asset_id: String) -> void: asset_preview_requested.emit(asset_id))
	embed.video_extract_requested.connect(func(asset_id: String, mode: int, position_seconds: float) -> void: video_extract_requested.emit(asset_id, mode, position_seconds))
	embed.live_activation_requested.connect(_on_embed_live_activation_requested)
	_embed_blocks.append(embed)
	return embed


func _on_embed_live_activation_requested(block: NoteResourceEmbedBlock) -> void:
	if block == null or not is_instance_valid(block):
		return
	var existing_index: int = _embed_live_order.find(block)
	if existing_index >= 0:
		_embed_live_order.remove_at(existing_index)
	while _embed_live_order.size() >= _embed_live_budget and not _embed_live_order.is_empty():
		var oldest: NoteResourceEmbedBlock = _embed_live_order[0]
		_embed_live_order.remove_at(0)
		if oldest != null and is_instance_valid(oldest):
			oldest.deactivate_live()
	if block.activate_live():
		_embed_live_order.append(block)


func _module_embed_block(block: Dictionary) -> Control:
	var parsed: Dictionary = NoteModuleEmbed.parse_exact(str(block.get("raw", "")))
	var embed: NoteModuleEmbedBlock = NoteModuleEmbedBlock.new()
	var instance_id: String = "note-embed:%s:%d" % [str(parsed.get("module_id", "")), int(block.get("start", 0))]
	embed.configure(
		_module_registry,
		str(parsed.get("module_id", "")),
		str(parsed.get("caption", "")),
		instance_id
	)
	embed.live_activation_requested.connect(_on_module_embed_live_activation_requested)
	return embed


func _on_module_embed_live_activation_requested(block: NoteModuleEmbedBlock) -> void:
	if block == null or not is_instance_valid(block):
		return
	var existing_index: int = _module_live_order.find(block)
	if existing_index >= 0:
		_module_live_order.remove_at(existing_index)
	while _module_live_order.size() >= _module_live_budget and not _module_live_order.is_empty():
		var oldest: NoteModuleEmbedBlock = _module_live_order[0]
		_module_live_order.remove_at(0)
		if oldest != null and is_instance_valid(oldest):
			oldest.deactivate_live()
	if block.activate_live():
		_module_live_order.append(block)


func _on_settings_changed(snapshot: Dictionary) -> void:
	var previous_rich_preview: bool = _embed_rich_preview
	_apply_embed_budget(snapshot)
	if previous_rich_preview != _embed_rich_preview and _stack != null and not _rebuilding:
		flush_pending_edits()
		var old_scroll: int = scroll_vertical
		_rebuild()
		call_deferred("_restore_scroll", old_scroll)


func _apply_embed_budget(snapshot: Dictionary) -> void:
	_embed_live_budget = clampi(
		int(snapshot.get("effective_note_embed_live_media", AppSettingsStore.DEFAULT_NOTE_EMBED_LIVE_MEDIA)),
		AppSettingsStore.MIN_NOTE_EMBED_LIVE_MEDIA,
		AppSettingsStore.MAX_NOTE_EMBED_LIVE_MEDIA
	)
	_embed_rich_preview = bool(snapshot.get("effective_note_embed_rich_preview", true))
	var performance_budget: Dictionary = _app_settings.get_performance_budget() if _app_settings != null else {}
	_module_live_budget = clampi(
		int(performance_budget.get("active_module_surfaces", 1)),
		1,
		MAX_NOTE_MODULE_LIVE_SURFACES
	)
	while _embed_live_order.size() > _embed_live_budget:
		var oldest: NoteResourceEmbedBlock = _embed_live_order[0]
		_embed_live_order.remove_at(0)
		if oldest != null and is_instance_valid(oldest):
			oldest.deactivate_live()
	while _module_live_order.size() > _module_live_budget:
		var oldest_module: NoteModuleEmbedBlock = _module_live_order[0]
		_module_live_order.remove_at(0)
		if oldest_module != null and is_instance_valid(oldest_module):
			oldest_module.deactivate_live()


func _paragraph_block(block: Dictionary) -> Control:
	var source_raw: String = str(block.get("raw", ""))
	var raw: String = source_raw.strip_edges()
	var label: RichTextLabel = _rich_label(NoteInlineMarkup.to_bbcode(raw))
	_attach_precise_source_navigation(label, block, raw, maxi(0, source_raw.find(raw)))
	return label


func _quote_block(block: Dictionary) -> Control:
	var lines: PackedStringArray = str(block.get("raw", "")).split("\n", false)
	var clean_lines: PackedStringArray = PackedStringArray()
	for line: String in lines:
		var clean: String = line.strip_edges()
		if clean.begins_with(">"):
			clean = clean.substr(1).strip_edges()
		clean_lines.append(clean)
	var callout_type: String = ""
	var callout_title: String = ""
	var foldable: bool = false
	var collapsed_default: bool = false
	if not clean_lines.is_empty():
		var first: String = clean_lines[0]
		if first.begins_with("[!") and first.contains("]"):
			var close: int = first.find("]")
			callout_type = first.substr(2, maxi(0, close - 2)).strip_edges().to_upper()
			var remainder: String = first.substr(close + 1).strip_edges()
			if remainder.begins_with("+") or remainder.begins_with("-"):
				foldable = true
				collapsed_default = remainder.begins_with("-")
				remainder = remainder.substr(1).strip_edges()
			callout_title = remainder
			clean_lines.remove_at(0)
	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = "NoteCalloutPanel" if not callout_type.is_empty() else "NoteQuotePanel"
	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 5)
	panel.add_child(root)
	var body: String = "\n".join(clean_lines).strip_edges()
	var body_control: Control = _rich_label(NoteInlineMarkup.to_bbcode(body)) if not body.is_empty() else Control.new()
	if not callout_type.is_empty():
		var header: HBoxContainer = HBoxContainer.new()
		header.add_theme_constant_override("separation", 6)
		root.add_child(header)
		var fold_button: Button
		if foldable:
			fold_button = Button.new()
			fold_button.theme_type_variation = "CompactIconButton"
			fold_button.focus_mode = Control.FOCUS_NONE
			fold_button.custom_minimum_size = Vector2(26.0, 26.0)
			header.add_child(fold_button)
		var heading: Label = Label.new()
		heading.text = callout_title if not callout_title.is_empty() else callout_type
		heading.theme_type_variation = "CaptionStrongLabel"
		heading.add_theme_color_override("font_color", NotLightTheme.semantic_color("accent"))
		heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header.add_child(heading)
		if foldable:
			var state_key: int = int(block.get("start", 0))
			var collapsed: bool = bool(_callout_fold_state.get(state_key, collapsed_default))
			body_control.visible = not collapsed
			fold_button.text = "›" if collapsed else "⌄"
			fold_button.tooltip_text = NotLightL10n.text("notes.callout.expand" if collapsed else "notes.callout.collapse")
			fold_button.pressed.connect(func() -> void:
				var next_collapsed: bool = body_control.visible
				body_control.visible = not next_collapsed
				_callout_fold_state[state_key] = next_collapsed
				fold_button.text = "›" if next_collapsed else "⌄"
				fold_button.tooltip_text = NotLightL10n.text("notes.callout.expand" if next_collapsed else "notes.callout.collapse")
			)
	if not body.is_empty():
		root.add_child(body_control)
	return panel


func _list_block(block: Dictionary) -> Control:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	var source_raw: String = str(block.get("raw", ""))
	var line_cursor: int = 0
	for line: String in source_raw.split("\n", false):
		var line_source_start: int = line_cursor
		line_cursor += line.length() + 1
		var clean: String = line.strip_edges()
		if clean.is_empty():
			continue
		var marker_end: int = clean.find(" ")
		var marker: String = clean.substr(0, marker_end) if marker_end >= 0 else ""
		var text: String = clean.substr(marker_end + 1) if marker_end >= 0 else clean
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 9)
		var bullet: Label = Label.new()
		bullet.text = marker if marker.ends_with(".") and marker.trim_suffix(".").is_valid_int() else "•"
		bullet.theme_type_variation = "CaptionStrongLabel"
		row.add_child(bullet)
		var label: RichTextLabel = _rich_label(NoteInlineMarkup.to_bbcode(text))
		var text_offset_in_line: int = maxi(0, line.find(text))
		_attach_precise_source_navigation(label, block, text, line_source_start + text_offset_in_line)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		box.add_child(row)
	return box


func _tasks_block(block: Dictionary) -> Control:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	var raw: String = str(block.get("raw", ""))
	var lines: PackedStringArray = raw.split("\n", true)
	var line_source_start: int = 0
	for line_index: int in range(lines.size()):
		var original_line: String = lines[line_index]
		var line: String = original_line.trim_suffix("\r")
		var current_line_start: int = line_source_start
		line_source_start += original_line.length() + 1
		if line.strip_edges().is_empty():
			continue
		var bracket: int = line.find("[")
		if bracket < 0 or bracket + 2 >= line.length():
			continue
		var close: int = line.find("]", bracket + 1)
		if close < 0:
			continue
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var checkbox: CheckBox = CheckBox.new()
		var state: String = line.substr(bracket + 1, 1).to_lower()
		checkbox.button_pressed = state == "x"
		checkbox.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		checkbox.focus_mode = Control.FOCUS_NONE
		checkbox.toggled.connect(func(checked: bool) -> void:
			_toggle_task(block, line_index, checked)
		)
		row.add_child(checkbox)
		var task_text: String = line.substr(close + 1).strip_edges()
		var label: RichTextLabel = _rich_label(NoteInlineMarkup.to_bbcode(task_text))
		var task_text_offset: int = maxi(0, line.find(task_text, close + 1))
		_attach_precise_source_navigation(label, block, task_text, current_line_start + task_text_offset)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		box.add_child(row)
	return box


func _toggle_task(block: Dictionary, line_index: int, checked: bool) -> void:
	# A checkbox is an interactive live-preview control. If another Markdown block
	# is being edited, commit it first and then resolve this task block against the
	# current parsed document so one click cannot discard an in-flight edit.
	if _has_active_inline_editor():
		_commit_active_inline()
	var current_block: Dictionary = _current_equivalent_block(block)
	if current_block.is_empty():
		return
	var raw: String = str(current_block.get("raw", ""))
	var newline: String = "\r\n" if raw.contains("\r\n") else "\n"
	var normalized_raw: String = raw.replace("\r\n", "\n")
	var lines: PackedStringArray = normalized_raw.split("\n", true)
	if line_index < 0 or line_index >= lines.size():
		return
	var line: String = lines[line_index]
	var bracket: int = line.find("[")
	if bracket < 0 or bracket + 2 >= line.length():
		return
	lines[line_index] = line.substr(0, bracket + 1) + ("x" if checked else " ") + line.substr(bracket + 2)
	content_replace_requested.emit(int(current_block.get("start", 0)), int(current_block.get("end", 0)), newline.join(lines), false, raw)


func _current_equivalent_block(previous_block: Dictionary) -> Dictionary:
	var expected_type: StringName = StringName(str(previous_block.get("type", "")))
	var expected_raw: String = str(previous_block.get("raw", ""))
	var expected_start: int = int(previous_block.get("start", 0))
	var best: Dictionary = {}
	var best_distance: int = 2147483647
	for candidate: Dictionary in _blocks:
		if StringName(str(candidate.get("type", ""))) != expected_type or str(candidate.get("raw", "")) != expected_raw:
			continue
		var distance: int = absi(int(candidate.get("start", 0)) - expected_start)
		if distance < best_distance:
			best = candidate
			best_distance = distance
	return best


func _table_block(block: Dictionary) -> Control:
	var source_raw: String = str(block.get("raw", ""))
	var source_lines: PackedStringArray = source_raw.split("\n", false)
	if source_lines.size() < 2:
		return _paragraph_block(block)
	var rows: Array[PackedStringArray] = []
	var row_source_starts: Array[int] = []
	var row_source_lines: Array[String] = []
	var line_start: int = 0
	for index: int in range(source_lines.size()):
		var original_line: String = source_lines[index]
		var visible_line: String = original_line.trim_suffix("\r")
		if index != 1:
			var cells: PackedStringArray = visible_line.strip_edges().trim_prefix("|").trim_suffix("|").split("|", true)
			for cell_index: int in range(cells.size()):
				cells[cell_index] = cells[cell_index].strip_edges()
			rows.append(cells)
			row_source_starts.append(line_start)
			row_source_lines.append(visible_line)
		line_start += original_line.length() + 1
	var column_count: int = 1
	for row: PackedStringArray in rows:
		column_count = maxi(column_count, row.size())
	var grid: GridContainer = GridContainer.new()
	grid.columns = column_count
	grid.add_theme_constant_override("h_separation", 2)
	grid.add_theme_constant_override("v_separation", 2)
	for row_index: int in range(rows.size()):
		var row: PackedStringArray = rows[row_index]
		var source_line: String = row_source_lines[row_index]
		var source_search_cursor: int = 0
		for column: int in range(column_count):
			var cell_panel: PanelContainer = PanelContainer.new()
			cell_panel.theme_type_variation = "NoteTableHeaderPanel" if row_index == 0 else "NoteTableCellPanel"
			cell_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var cell_text: String = row[column] if column < row.size() else ""
			var label: RichTextLabel = _rich_label(NoteInlineMarkup.to_bbcode(cell_text))
			var cell_offset_in_line: int = source_line.find(cell_text, source_search_cursor) if not cell_text.is_empty() else source_search_cursor
			if cell_offset_in_line < 0:
				cell_offset_in_line = source_search_cursor
			_attach_precise_source_navigation(label, block, cell_text, row_source_starts[row_index] + cell_offset_in_line)
			source_search_cursor = mini(source_line.length(), cell_offset_in_line + cell_text.length())
			if row_index == 0:
				label.text = "[b]%s[/b]" % label.text
			cell_panel.add_child(label)
			grid.add_child(cell_panel)
	return grid


func _code_block(block: Dictionary) -> Control:
	var raw: String = str(block.get("raw", ""))
	var normalized_raw: String = raw.replace("\r\n", "\n")
	var lines: PackedStringArray = normalized_raw.split("\n", true)
	var opening: String = lines[0] if not lines.is_empty() else "```"
	var fence: String = "~~~" if opening.strip_edges().begins_with("~~~") else "```"
	var language: String = opening.strip_edges().trim_prefix(fence).strip_edges()
	var terminal_newline: bool = normalized_raw.ends_with("\n")
	var last_content_index: int = lines.size() - 1
	if terminal_newline and last_content_index >= 0 and lines[last_content_index].is_empty():
		last_content_index -= 1
	var has_closing: bool = last_content_index >= 1 and lines[last_content_index].strip_edges().begins_with(fence)
	var body_end: int = last_content_index if has_closing else lines.size()
	if not has_closing and terminal_newline and body_end > 0:
		body_end -= 1
	var code_lines: PackedStringArray = PackedStringArray()
	for index: int in range(1, body_end):
		code_lines.append(lines[index])
	var code_text: String = "\n".join(code_lines)

	var shell: PanelContainer = PanelContainer.new()
	shell.theme_type_variation = "NoteCodeBlockPanel"
	shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	shell.add_child(root)

	var toolbar: HBoxContainer = HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 8)
	root.add_child(toolbar)
	var language_label: Label = Label.new()
	language_label.text = language if not language.is_empty() else NotLightL10n.text("notes.code.language_text")
	language_label.theme_type_variation = "CaptionStrongLabel"
	language_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toolbar.add_child(language_label)
	var copy_button: Button = Button.new()
	copy_button.icon = load("res://assets/icons/copy.svg") as Texture2D
	copy_button.theme_type_variation = "IconButton"
	copy_button.custom_minimum_size = Vector2(32.0, 32.0)
	copy_button.focus_mode = Control.FOCUS_NONE
	NotLightL10n.bind_tooltip(copy_button, "notes.preview.copy_code")
	toolbar.add_child(copy_button)

	var editor: CodeEdit = CodeEdit.new()
	editor.theme_type_variation = "NoteCodeEdit"
	editor.text = code_text
	editor.gutters_draw_line_numbers = true
	editor.gutters_zero_pad_line_numbers = false
	editor.line_folding = false
	editor.indent_use_spaces = false
	editor.wrap_mode = TextEdit.LINE_WRAPPING_NONE
	editor.scroll_smooth = true
	# Code is rendered/readable until the user explicitly clicks the block in
	# Hybrid, at which point the same generic inline Markdown editor takes over.
	# This keeps code consistent with prose/math instead of leaving every code
	# block as a permanently active editor.
	editor.editable = false
	editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var visible_lines: int = clampi(maxi(1, code_lines.size()), 2, 18)
	editor.custom_minimum_size = Vector2(0.0, float(visible_lines * 24 + 32))
	root.add_child(editor)
	copy_button.pressed.connect(func() -> void:
		ClipboardService.copy_text(editor.text)
		NotLightL10n.bind_tooltip(copy_button, "notes.preview.copied")
	)
	return shell


func _attach_precise_source_navigation(label: RichTextLabel, block: Dictionary, inline_source: String, raw_offset: int) -> void:
	label.set_meta("notlight_hybrid_precise_bound", true)
	label.gui_input.connect(func(event: InputEvent) -> void:
		if event is not InputEventMouseButton:
			return
		var mouse: InputEventMouseButton = event as InputEventMouseButton
		if mouse.button_index != MOUSE_BUTTON_LEFT or not mouse.pressed:
			return
		if _hybrid_editing_enabled and label.has_meta("notlight_meta_hovered") and bool(label.get_meta("notlight_meta_hovered")):
			# Links remain links in live preview. Clicking a URL/wiki-link must not
			# unexpectedly replace the whole paragraph with source text.
			return
		if not _hybrid_editing_enabled and not mouse.double_click:
			return
		var visible_index: int = _visible_character_at(label, mouse.position)
		var inline_offset: int = NoteInlineMarkup.source_offset_for_visible_index(inline_source, visible_index)
		var source_offset: int = int(block.get("start", 0)) + raw_offset + inline_offset
		var bounded_offset: int = clampi(source_offset, int(block.get("start", 0)), int(block.get("end", source_offset)))
		if _hybrid_editing_enabled:
			var shell: PanelContainer = _find_preview_block_shell(label)
			if shell != null:
				_request_inline_edit(shell, block, bounded_offset)
		else:
			source_edit_at_requested.emit(bounded_offset)
		# Do not let the outer shell re-handle a precise text click at block start.
		label.accept_event()
	)


func _find_preview_block_shell(control: Control) -> PanelContainer:
	var current: Node = control
	while current != null and current != self:
		if current is PanelContainer:
			var panel: PanelContainer = current as PanelContainer
			if panel.theme_type_variation == &"NotePreviewBlockPanel":
				return panel
		current = current.get_parent()
	return null


func _visible_character_at(label: RichTextLabel, local_position: Vector2) -> int:
	var line_count: int = maxi(1, label.get_line_count())
	var line: int = 0
	for candidate: int in range(line_count):
		if label.get_line_offset(candidate) <= local_position.y:
			line = candidate
		else:
			break
	var character_range: Vector2i = label.get_line_range(line)
	var parsed: String = label.get_parsed_text()
	var start: int = clampi(character_range.x, 0, parsed.length())
	var finish: int = clampi(character_range.y + 1, start, parsed.length())
	var line_text: String = parsed.substr(start, finish - start)
	if line_text.is_empty():
		return start
	var font: Font = label.get_theme_font("normal_font")
	if font == null:
		font = ThemeDB.fallback_font
	var font_size: int = label.get_theme_font_size("normal_font_size")
	if font_size <= 0:
		font_size = 16
	var best: int = 0
	var best_distance: float = 1.0e30
	for offset: int in range(line_text.length() + 1):
		var prefix: String = line_text.substr(0, offset)
		var width: float = font.get_string_size(prefix, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
		var distance: float = absf(width - local_position.x)
		if distance < best_distance:
			best_distance = distance
			best = offset
	return clampi(start + best, start, finish)


func _rich_label(bbcode: String) -> RichTextLabel:
	var label: RichTextLabel = RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.selection_enabled = true
	label.context_menu_enabled = true
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.theme_type_variation = "NoteRichText"
	label.text = bbcode
	label.meta_clicked.connect(_on_meta_clicked)
	label.meta_hover_started.connect(func(_meta: Variant) -> void: label.set_meta("notlight_meta_hovered", true))
	label.meta_hover_ended.connect(func(_meta: Variant) -> void: label.set_meta("notlight_meta_hovered", false))
	return label


func _on_meta_clicked(meta: Variant) -> void:
	var value: String = str(meta)
	if value.begins_with("note://"):
		var open_in_new_tab: bool = Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META)
		note_link_requested.emit(value.trim_prefix("note://").uri_decode(), open_in_new_tab)
		return
	if value.begins_with("external://"):
		var target: String = value.trim_prefix("external://").uri_decode()
		if _is_safe_external_target(target):
			OS.shell_open(target)


func _is_safe_external_target(target: String) -> bool:
	var lower: String = target.strip_edges().to_lower()
	return lower.begins_with("https://") or lower.begins_with("http://") or lower.begins_with("mailto:")


func _empty_state_control() -> Control:
	if not _hybrid_editing_enabled:
		var empty: Label = Label.new()
		NotLightL10n.bind_text(empty, "notes.preview.empty")
		empty.theme_type_variation = "BodyMutedLabel"
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.custom_minimum_size = Vector2(0.0, 80.0)
		empty.mouse_filter = Control.MOUSE_FILTER_STOP
		empty.gui_input.connect(_on_empty_input)
		return empty
	var editor: TextEdit = TextEdit.new()
	editor.theme_type_variation = "NoteHybridInlineEdit"
	editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	editor.scroll_fit_content_height = true
	editor.custom_minimum_size = Vector2(0.0, 150.0)
	NotLightL10n.bind_placeholder_text(editor, "notes.hybrid.empty_placeholder")
	_active_inline_start = 0
	_active_inline_end = 0
	_active_inline_expected_source = ""
	_active_inline_shell = null
	_active_inline_rendered = null
	_active_inline_editor = editor
	editor.focus_exited.connect(_on_inline_editor_focus_exited.bind(editor))
	editor.gui_input.connect(_on_inline_editor_gui_input.bind(editor))
	return editor


func _on_empty_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse: InputEventMouseButton = event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT and mouse.pressed and mouse.double_click:
			source_edit_at_requested.emit(0)

