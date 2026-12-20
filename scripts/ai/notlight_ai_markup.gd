# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightAiMarkup
extends RefCounted

# Compatibility facade; the lexer is shared with documents and clipboard.

static func segments(source: String) -> Array[Dictionary]:
	return NotLightRichMarkup.segments(source)

static func is_standalone_math(value: String) -> bool:
	return NotLightRichMarkup.is_standalone_math(value)

static func looks_like_math(value: String) -> bool:
	return NotLightRichMarkup.looks_like_math(value)

static func code_content(raw: String) -> String:
	return NotLightRichMarkup.code_content(raw)

static func markdown_text(source: String, rich: bool) -> String:
	return NotLightRichMarkup.markdown_text(source, rich)

static func plain_board_text(source: String) -> String:
	return NotLightRichMarkup.plain_board_text(source)

static func board_record(source: String) -> Dictionary:
	return NotLightRichMarkup.board_record(source)
