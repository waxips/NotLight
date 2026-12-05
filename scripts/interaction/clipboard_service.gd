# SPDX-License-Identifier: GPL-3.0-or-later
class_name ClipboardService
extends RefCounted

const MAX_HISTORY_ENTRIES: int = 12
const MAX_IMAGE_HISTORY_PIXELS: int = 24_000_000
const INTERNAL_MARKER_PREFIX: String = "notlight-board://clipboard-"

static var _history: Array[ClipboardHistoryEntry] = []


static func copy_text(value: String) -> bool:
	if value.is_empty():
		return false
	DisplayServer.clipboard_set(value)
	if not value.begins_with(INTERNAL_MARKER_PREFIX):
		_remember_text(value)
	return true


static func read_text() -> String:
	return DisplayServer.clipboard_get()


static func has_image() -> bool:
	return DisplayServer.clipboard_has_image()


static func read_image() -> Image:
	return DisplayServer.clipboard_get_image()


static func capture_current() -> void:
	# Godot exposes the current OS clipboard, not the platform's historical Win+V
	# database. NotLight therefore maintains a bounded in-process history and
	# opportunistically captures external clipboard contents whenever the history
	# surface is opened or a normal paste occurs. A clipboard transaction may expose
	# multiple MIME flavors at once; mirror Board paste precedence so one external
	# copy becomes one history entry rather than a confusing image+text duplicate.
	var current_text: String = read_text()
	if current_text.begins_with(INTERNAL_MARKER_PREFIX):
		# Internal Board snapshots own the clipboard transaction. Some platforms retain
		# an older image flavor alongside new text, so do not accidentally remember it.
		return
	if has_image():
		var current_image: Image = read_image()
		if current_image != null and not current_image.is_empty():
			_remember_image(current_image)
			return
	if not current_text.is_empty():
		_remember_text(current_text)


static func history_snapshot() -> Array[ClipboardHistoryEntry]:
	var result: Array[ClipboardHistoryEntry] = []
	for entry: ClipboardHistoryEntry in _history:
		if entry != null and entry.is_valid():
			result.append(entry.duplicate_entry())
	return result


static func clear_history() -> void:
	_history.clear()


static func _remember_text(value: String) -> void:
	var normalized: String = value
	if normalized.is_empty():
		return
	var fingerprint: String = "text:%s" % normalized.sha256_text()
	_remove_existing(fingerprint)
	_history.push_front(ClipboardHistoryEntry.from_text(normalized, fingerprint))
	_trim_history()


static func _remember_image(value: Image) -> void:
	if value == null or value.is_empty():
		return
	var context: HashingContext = HashingContext.new()
	if context.start(HashingContext.HASH_SHA256) != OK:
		return
	if context.update(value.get_data()) != OK:
		return
	var digest: PackedByteArray = context.finish()
	var fingerprint: String = "image:%dx%d:%s" % [value.get_width(), value.get_height(), digest.hex_encode()]
	_remove_existing(fingerprint)
	_history.push_front(ClipboardHistoryEntry.from_image(value, fingerprint))
	_trim_history()


static func _remove_existing(fingerprint: String) -> void:
	for index: int in range(_history.size() - 1, -1, -1):
		var entry: ClipboardHistoryEntry = _history[index]
		if entry != null and entry.fingerprint == fingerprint:
			_history.remove_at(index)


static func _trim_history() -> void:
	while _history.size() > MAX_HISTORY_ENTRIES:
		_history.pop_back()
	var image_pixels: int = 0
	for entry: ClipboardHistoryEntry in _history:
		image_pixels += entry.estimated_pixels() if entry != null else 0
	if image_pixels <= MAX_IMAGE_HISTORY_PIXELS:
		return
	for index: int in range(_history.size() - 1, -1, -1):
		if image_pixels <= MAX_IMAGE_HISTORY_PIXELS:
			break
		var entry: ClipboardHistoryEntry = _history[index]
		if entry == null or entry.kind != ClipboardHistoryEntry.Kind.IMAGE:
			continue
		image_pixels -= entry.estimated_pixels()
		_history.remove_at(index)
