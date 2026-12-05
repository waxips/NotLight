# SPDX-License-Identifier: GPL-3.0-or-later
class_name MathComputationRequest
extends RefCounted

var request_id: String = ""
var operation: StringName = &""
var document: Dictionary = {}
var symbol: String = ""


static func make(id: String, requested_operation: StringName, math_document: Dictionary, requested_symbol: String = "") -> MathComputationRequest:
	var result: MathComputationRequest = MathComputationRequest.new()
	result.request_id = id.strip_edges()
	result.operation = requested_operation
	result.document = MathContractV1.normalize_document(math_document)
	result.symbol = requested_symbol.strip_edges()
	return result


func is_valid() -> bool:
	if request_id.is_empty() or not MathComputationOperation.is_supported(operation) or not MathContractV1.is_valid_document(document):
		return false
	if not symbol.is_empty() and not MathContractV1.is_valid_symbol(symbol):
		return false
	return true


func to_protocol() -> Dictionary:
	var protocol_document: Dictionary = MathContractV1.to_protocol_document(document)
	if protocol_document.is_empty():
		return {}
	return {
		"type": "request",
		"protocol_version": PythonComputeTools.PROTOCOL_VERSION,
		"request_id": request_id,
		"operation": String(operation),
		"math": protocol_document,
		"symbol": symbol,
	}
