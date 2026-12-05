# SPDX-License-Identifier: GPL-3.0-or-later
class_name ClipboardHistoryEntry
extends RefCounted

enum Kind {
	TEXT,
	IMAGE,
}

var kind: Kind = Kind.TEXT
var text: String = ""
var image: Image
var fingerprint: String = ""
var captured_at_msec: int = 0


static func from_text(value: String, identity: String) -> ClipboardHistoryEntry:
	var result: ClipboardHistoryEntry = ClipboardHistoryEntry.new()
	result.kind = Kind.TEXT
	result.text = value
	result.fingerprint = identity
	result.captured_at_msec = Time.get_ticks_msec()
	return result


static func from_image(value: Image, identity: String) -> ClipboardHistoryEntry:
	var result: ClipboardHistoryEntry = ClipboardHistoryEntry.new()
	result.kind = Kind.IMAGE
	result.image = value.duplicate() as Image if value != null else null
	result.fingerprint = identity
	result.captured_at_msec = Time.get_ticks_msec()
	return result


func is_valid() -> bool:
	if kind == Kind.TEXT:
		return not text.is_empty()
	return image != null and not image.is_empty()


func estimated_pixels() -> int:
	if kind != Kind.IMAGE or image == null:
		return 0
	return image.get_width() * image.get_height()


func duplicate_entry() -> ClipboardHistoryEntry:
	var result: ClipboardHistoryEntry = ClipboardHistoryEntry.new()
	result.kind = kind
	result.text = text
	result.image = image.duplicate() as Image if image != null else null
	result.fingerprint = fingerprint
	result.captured_at_msec = captured_at_msec
	return result
