# SPDX-License-Identifier: GPL-3.0-or-later
class_name TransientArtifact
extends RefCounted

var artifact_id: String = ""
var kind: int = AssetKinds.OTHER
var file_path: String = ""
var source_resource_ids: PackedStringArray = PackedStringArray()
var operation_id: StringName = &""
var parameters: Dictionary = {}
var tool_id: String = ""
var created_unix: int = 0
var metadata: Dictionary = {}


func is_valid() -> bool:
	return not artifact_id.is_empty() and not file_path.is_empty() and FileAccess.file_exists(file_path)


func provenance_manifest() -> Dictionary:
	return {
		"source_ids": Array(source_resource_ids),
		"operation": String(operation_id),
		"parameters": parameters.duplicate(true),
		"tool": tool_id,
		"created_unix": created_unix,
		"output": metadata.duplicate(true),
	}
