# SPDX-License-Identifier: GPL-3.0-or-later
class_name HandwrittenMathRecognitionProvider
extends RefCounted


func provider_id() -> StringName:
	return &"handwritten.unknown"


func is_runtime_available() -> bool:
	return false


func runtime_root() -> String:
	return ""


func runtime_root_validation_error(_path: String) -> StringName:
	return &"handwriting.error.invalid_seshat_runtime"


func set_runtime_root(_path: String) -> bool:
	return false


func begin(_request_id: String, _expression: InkExpression) -> bool:
	return false


func poll() -> Dictionary:
	return {"finished": false}


func cancel() -> void:
	pass


func close() -> void:
	pass
