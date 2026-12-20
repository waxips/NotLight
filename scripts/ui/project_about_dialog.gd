# SPDX-License-Identifier: GPL-3.0-or-later
class_name ProjectAboutDialog
extends Control

var _title_label: Label
var _subtitle_label: Label
var _body_label: RichTextLabel
var _diagnostics_report: String = ""
var _copy_button: Button
var _diagnostics_title: Label
var _diagnostics_rows: VBoxContainer


func _init() -> void:
	visible = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_as_relative = false
	z_index = 1000
	_build_ui()
	NotLightL10n.connect_locale_changed(_on_locale_changed)
	_refresh_copy()
	visible = false


func open_dialog() -> void:
	_refresh_copy()
	visible = true


func close_dialog() -> void:
	visible = false


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or event is not InputEventKey:
		return
	var key_event: InputEventKey = event as InputEventKey
	if key_event.pressed and not key_event.echo and key_event.keycode == KEY_ESCAPE:
		close_dialog()
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	var scrim: ColorRect = ColorRect.new()
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.055, 0.075, 0.062, 0.48)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	scrim.gui_input.connect(_on_scrim_input)
	add_child(scrim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = "SettingsModalPanel"
	panel.custom_minimum_size = Vector2(700.0, 520.0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(panel)

	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	panel.add_child(root)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root.add_child(header)

	var mark_panel: PanelContainer = PanelContainer.new()
	mark_panel.theme_type_variation = "SaveStatusDot"
	mark_panel.custom_minimum_size = Vector2(44.0, 44.0)
	header.add_child(mark_panel)
	var mark: TextureRect = TextureRect.new()
	mark.texture = load("res://assets/brand/notlight_internal_triad.svg") as Texture2D
	mark.custom_minimum_size = Vector2(36.0, 36.0)
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark_panel.add_child(mark)

	var copy: VBoxContainer = VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(copy)
	_title_label = Label.new()
	_title_label.theme_type_variation = "TitleLabel"
	copy.add_child(_title_label)
	_subtitle_label = Label.new()
	_subtitle_label.theme_type_variation = "BodyMutedLabel"
	copy.add_child(_subtitle_label)

	var close_button: Button = Button.new()
	close_button.icon = load("res://assets/icons/close.svg") as Texture2D
	close_button.theme_type_variation = "IconButton"
	close_button.custom_minimum_size = Vector2(42.0, 42.0)
	close_button.pressed.connect(close_dialog)
	header.add_child(close_button)

	root.add_child(HSeparator.new())
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0.0, 330.0)
	root.add_child(scroll)
	var content: VBoxContainer = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 14)
	scroll.add_child(content)
	_body_label = RichTextLabel.new()
	_body_label.theme_type_variation = &"NoteRichText"
	_body_label.bbcode_enabled = true
	_body_label.fit_content = true
	_body_label.scroll_active = false
	_body_label.selection_enabled = true
	_body_label.meta_underlined = true
	_body_label.meta_clicked.connect(_on_body_meta_clicked)
	_body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(_body_label)
	var diagnostics_panel: PanelContainer = PanelContainer.new()
	diagnostics_panel.theme_type_variation = &"SoftPanel"
	content.add_child(diagnostics_panel)
	var diagnostics_content: VBoxContainer = VBoxContainer.new()
	diagnostics_content.add_theme_constant_override("separation", 10)
	diagnostics_panel.add_child(diagnostics_content)
	_diagnostics_title = Label.new()
	_diagnostics_title.theme_type_variation = &"SectionLabel"
	diagnostics_content.add_child(_diagnostics_title)
	diagnostics_content.add_child(HSeparator.new())
	_diagnostics_rows = VBoxContainer.new()
	_diagnostics_rows.add_theme_constant_override("separation", 6)
	diagnostics_content.add_child(_diagnostics_rows)
	_copy_button = Button.new()
	_copy_button.theme_type_variation = &"PrimaryButton"
	_copy_button.pressed.connect(_copy_diagnostics)
	diagnostics_content.add_child(_copy_button)


func _refresh_copy() -> void:
	if _title_label == null:
		return
	NotLightL10n.bind_text(_title_label, "about.title")
	NotLightL10n.bind_text(_subtitle_label, "about.subtitle")
	_diagnostics_report = _build_diagnostics_report()
	NotLightL10n.bind_text(_copy_button, "about.diagnostics.copy")
	_body_label.text = _linkify_web_urls(NotLightL10n.text("about.body"))
	NotLightL10n.bind_text(_diagnostics_title, "about.diagnostics.title")
	for child: Node in _diagnostics_rows.get_children():
		_diagnostics_rows.remove_child(child)
		child.queue_free()
	for line: String in _diagnostics_report.split("\n"):
		var pair: PackedStringArray = line.split(": ", true, 1)
		if pair.size() != 2:
			continue
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_diagnostics_rows.add_child(row)
		var key: Label = Label.new()
		key.theme_type_variation = &"BodyMutedLabel"
		key.custom_minimum_size.x = 110.0
		key.text = pair[0]
		row.add_child(key)
		var value: Label = Label.new()
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		value.text = pair[1]
		row.add_child(value)


func _diagnostic_value(value: String) -> String:
	return NotLightL10n.text("about.diagnostics.unknown") if value.strip_edges().is_empty() else value.strip_edges()


func _build_diagnostics_report() -> String:
	var physical_bytes: int = int(OS.get_memory_info().get("physical", -1))
	var ram: String = "%.1f GiB" % (float(physical_bytes) / 1073741824.0) if physical_bytes > 0 else NotLightL10n.text("about.diagnostics.unknown")
	var fields: Array[String] = [
		"NotLight: " + _diagnostic_value(str(ProjectSettings.get_setting("application/config/version", ""))),
		"Godot: " + _diagnostic_value(str(Engine.get_version_info().get("string", ""))),
		NotLightL10n.text("about.diagnostics.os") + ": " + _diagnostic_value(OS.get_name() + " " + OS.get_version()),
		"CPU: " + _diagnostic_value(OS.get_processor_name()) + " (%d)" % OS.get_processor_count(),
		"RAM: " + ram,
		"GPU: " + _diagnostic_value(RenderingServer.get_video_adapter_name()),
		"API: " + _diagnostic_value(RenderingServer.get_video_adapter_api_version()),
	]
	return "\n".join(fields)


func _copy_diagnostics() -> void:
	DisplayServer.clipboard_set(_diagnostics_report)
	NotLightL10n.bind_text(_copy_button, "about.diagnostics.copied")


func _linkify_web_urls(bbcode: String) -> String:
	# Localization copy stays easy to edit: plain HTTP(S) URLs are converted
	# to RichTextLabel URL tags at display time. If the copy later contains
	# hand-authored [url] markup, leave it untouched rather than nesting tags.
	if bbcode.contains("[url"):
		return bbcode
	var url_pattern: RegEx = RegEx.new()
	if url_pattern.compile("(https?://[^\\s\\[\\]<>]+)") != OK:
		return bbcode
	var linked: String = url_pattern.sub(bbcode, "[url=$1]$1[/url]", true)
	return linked.replace("notlight.official@gmail.com", "[url=mailto:notlight.official@gmail.com]notlight.official@gmail.com[/url]")


func _on_body_meta_clicked(meta: Variant) -> void:
	var target: String = str(meta).strip_edges()
	var lower: String = target.to_lower()
	if lower.begins_with("https://") or lower.begins_with("http://") or lower == "mailto:notlight.official@gmail.com":
		OS.shell_open(target)


func _on_locale_changed(_locale: String) -> void:
	_refresh_copy()


func _on_scrim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		close_dialog()
