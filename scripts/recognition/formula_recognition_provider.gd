# SPDX-License-Identifier: GPL-3.0-or-later
class_name FormulaRecognitionProvider
extends RefCounted


func provider_id() -> StringName:
	return &""


func provider_signature() -> Dictionary:
	return {"provider_id": String(provider_id())}


func runtime_available() -> bool:
	return false


func ensure_started() -> bool:
	return false


func is_ready() -> bool:
	return false


func submit(_request_id: String, _image_png: PackedByteArray) -> bool:
	return false


func poll_events() -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	return events


func cancel_active() -> void:
	pass


func shutdown() -> void:
	pass
