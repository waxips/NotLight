# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightBoardSpaceContent
extends RefCounted

const REFERENCE_ID: String = "notlight.board_reference"
const EMBEDDED_ID: String = "notlight.embedded_board"
const CHUNK_SIZE: int = 48000
const MAX_PREVIEW_BYTES: int = 196608
const MAX_STROKE_BYTES: int = 440000
const MAX_STATE_BYTES: int = ModuleStore.MAX_EMBEDDED_STATE_BYTES

static func is_space(module_id: String) -> bool:
	return module_id == REFERENCE_ID or module_id == EMBEDDED_ID

static func make_embedded() -> Dictionary:
	return {"document": BoardDocumentSchema.make_empty(), "strokes": [], "preview": [], "resize_mode": "fit", "preview_size": [640, 420]}

static func encode_bytes(bytes: PackedByteArray) -> Array[String]:
	var result: Array[String] = []
	# Empty stroke/preview payloads are normal; Godot logs an error if
	# raw_to_base64 receives an empty byte array. Preserve the [] wire format.
	if bytes.is_empty():
		return result
	var encoded: String = Marshalls.raw_to_base64(bytes)
	for offset: int in range(0, encoded.length(), CHUNK_SIZE):
		result.append(encoded.substr(offset, CHUNK_SIZE))
	return result

static func decode_bytes(chunks: Variant, max_bytes: int) -> PackedByteArray:
	if chunks is not Array or chunks.size() > 32:
		return PackedByteArray()
	var encoded: String = ""
	for chunk: Variant in chunks:
		if chunk is not String or str(chunk).length() > CHUNK_SIZE:
			return PackedByteArray()
		encoded += str(chunk)
		if encoded.length() > ceili(float(max_bytes) * 4.0 / 3.0) + 4:
			return PackedByteArray()
	if encoded.is_empty():
		return PackedByteArray()
	var result: PackedByteArray = Marshalls.base64_to_raw(encoded)
	return result if result.size() <= max_bytes else PackedByteArray()

static func load_runtime(state: Dictionary) -> BoardRuntime:
	if state.get("document") is not Dictionary or state.get("strokes", []) is not Array:
		return null
	var document: Dictionary = state.get("document", {}) as Dictionary
	if not BoardDocumentSchema.is_supported(document):
		return null
	if not supports_document(document):
		return null
	var strokes: PackedByteArray = decode_bytes(state.get("strokes", []), MAX_STROKE_BYTES)
	if not (state.get("strokes", []) as Array).is_empty() and strokes.is_empty():
		return null
	var runtime: BoardRuntime = BoardRuntime.new()
	runtime.load_document(document, strokes)
	runtime.is_embedded = true
	return runtime

static func write_state(runtime: BoardRuntime, view: Dictionary, previous: Dictionary, thumbnail: Image) -> Dictionary:
	var strokes: PackedByteArray = runtime.export_stroke_payload()
	if strokes.size() > MAX_STROKE_BYTES:
		return {}
	var state: Dictionary = previous.duplicate(true)
	var document: Dictionary = runtime.write_document(BoardDocumentSchema.make_empty())
	if not supports_document(document) or BoardDocumentSchema.collect_asset_references(document).size() > ModuleStore.MAX_ASSET_REFS:
		return {}
	document["view"] = view
	state["document"] = document
	state["strokes"] = encode_bytes(strokes)
	# Store a small passive snapshot rather than keeping all child renderers alive.
	if thumbnail != null and not thumbnail.is_empty():
		var aspect: float = float(thumbnail.get_width()) / maxf(1.0, float(thumbnail.get_height()))
		var width: int = mini(thumbnail.get_width(), 640)
		var height: int = maxi(1, roundi(float(width) / aspect))
		if height > 420:
			height = 420
			width = maxi(1, roundi(float(height) * aspect))
		thumbnail.resize(width, height, Image.INTERPOLATE_LANCZOS)
		var png: PackedByteArray = thumbnail.save_png_to_buffer()
		# Media-rich cards contain more high-frequency pixels than pen-only cards.
		# Shrink the passive snapshot, never the editable content, to meet the budget.
		while png.size() > MAX_PREVIEW_BYTES and maxi(width, height) > 160:
			width = maxi(1, roundi(float(width) * 0.75))
			height = maxi(1, roundi(float(height) * 0.75))
			thumbnail.resize(width, height, Image.INTERPOLATE_LANCZOS)
			png = thumbnail.save_png_to_buffer()
		if png.size() <= MAX_PREVIEW_BYTES:
			state["preview"] = encode_bytes(png)
			state["preview_size"] = [width, height]
		else:
			state["preview"] = []
	var checked: Dictionary = ModuleStore.normalize_state(state, MAX_STATE_BYTES)
	if not bool(checked.get("ok", false)):
		state["preview"] = []
		checked = ModuleStore.normalize_state(state, MAX_STATE_BYTES)
	if not bool(checked.get("ok", false)):
		return {}
	# Normalizer truncates oversize strings. Refuse rather than silently lose data.
	if JSON.stringify(checked.get("state", {})) != JSON.stringify(state):
		return {}
	return state


static func supports_document(document: Dictionary) -> bool:
	if document.get("content", {}) is not Dictionary:
		return false
	var content: Dictionary = document.get("content", {}) as Dictionary
	for key: String in ["module_objects", "note_portals", "images", "videos", "audios", "pdf_blocks"]:
		if content.get(key, []) is not Array:
			return false
	if not (content.get("note_portals", []) as Array).is_empty():
		return false
	for entry: Variant in content.get("module_objects", []):
		if entry is not Dictionary:
			return false
		var module: Dictionary = entry as Dictionary
		if not NotLightVisualObjects.is_native(str(module.get("module_id", ""))):
			return false
	return true

static func allows_entity(type_id: StringName, record: Dictionary) -> bool:
	if type_id == BoardEntityTypes.MODULE:
		return NotLightVisualObjects.is_native(str(record.get("module_id", "")))
	return [BoardEntityTypes.TEXT, BoardEntityTypes.FORMULA, BoardEntityTypes.STROKE, BoardEntityTypes.CONNECTOR, BoardEntityTypes.IMAGE, BoardEntityTypes.PDF, BoardEntityTypes.VIDEO, BoardEntityTypes.AUDIO].has(type_id)
