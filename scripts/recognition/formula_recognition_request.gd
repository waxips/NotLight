# SPDX-License-Identifier: GPL-3.0-or-later
class_name FormulaRecognitionRequest
extends RefCounted

var request_id: String = ""
var source_sha256: String = ""
var image: Image
var image_png: PackedByteArray = PackedByteArray()
var width: int = 0
var height: int = 0
var created_msec: int = 0


static func from_image(source: Image, id: String) -> FormulaRecognitionRequest:
	if source == null or source.is_empty() or id.strip_edges().is_empty():
		return null
	var request: FormulaRecognitionRequest = FormulaRecognitionRequest.new()
	request.request_id = id
	request.width = source.get_width()
	request.height = source.get_height()
	request.created_msec = Time.get_ticks_msec()
	request.source_sha256 = _image_sha256(source)
	if request.source_sha256.is_empty():
		return null
	request.image = Image.create_from_data(
		request.width,
		request.height,
		source.has_mipmaps(),
		source.get_format(),
		source.get_data()
	)
	request.image_png = request.image.save_png_to_buffer()
	if request.image_png.is_empty():
		return null
	return request


func is_valid() -> bool:
	return (
		not request_id.is_empty()
		and not source_sha256.is_empty()
		and image != null
		and not image.is_empty()
		and not image_png.is_empty()
		and width > 0
		and height > 0
	)


func cache_key(provider_signature: Dictionary) -> String:
	if provider_signature.is_empty():
		return ""
	var payload: Dictionary = {
		"source_sha256": source_sha256,
		"width": width,
		"height": height,
		"provider": provider_signature.duplicate(true),
	}
	return JSON.stringify(payload).sha256_text()


static func _image_sha256(source: Image) -> String:
	var context: HashingContext = HashingContext.new()
	if context.start(HashingContext.HASH_SHA256) != OK:
		return ""
	if context.update(source.get_data()) != OK:
		return ""
	return context.finish().hex_encode()
