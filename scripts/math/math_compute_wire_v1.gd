# SPDX-License-Identifier: GPL-3.0-or-later
class_name MathComputeWireV1
extends RefCounted

# Single audited JSON boundary for Math Contract v1.
#
# NotLight owns first-class NODE_ROOT in memory. MathContractV1.to_protocol_document()
# lowers radicals only at the process boundary: sqrt uses the stable v1 function
# spelling; indexed roots use arithmetic carrier shapes containing only core
# div/pow/number nodes. No root/sign/abs compatibility function is needed on the
# wire. The canonical AST inside NotLight remains unchanged.

const MAX_ENCODED_BYTES: int = 256 * 1024


static func encode_request(request: MathComputationRequest) -> PackedByteArray:
	if request == null or not request.is_valid():
		return PackedByteArray()
	var protocol: Dictionary = request.to_protocol()
	if protocol.is_empty():
		return PackedByteArray()
	var encoded_text: String = JSON.stringify(protocol)
	if encoded_text.is_empty():
		return PackedByteArray()
	var encoded: PackedByteArray = encoded_text.to_utf8_buffer()
	if encoded.is_empty() or encoded.size() > MAX_ENCODED_BYTES:
		return PackedByteArray()

	# Validate the exact wire document after a real JSON encode/decode cycle.
	# The process representation is intentionally not identical to the in-memory
	# AST for indexed roots, so compare it to the deterministic encoded document
	# rather than pretending a transport lowering is a second semantic parser.
	var decoded_value: Variant = JSON.parse_string(encoded_text)
	if decoded_value is not Dictionary:
		return PackedByteArray()
	var decoded: Dictionary = decoded_value as Dictionary
	var decoded_math_value: Variant = decoded.get("math", {})
	var protocol_math_value: Variant = protocol.get("math", {})
	if decoded_math_value is not Dictionary or protocol_math_value is not Dictionary:
		return PackedByteArray()
	var decoded_math: Dictionary = MathContractV1.normalize_document(decoded_math_value)
	var expected_math: Dictionary = MathContractV1.normalize_document(protocol_math_value)
	if decoded_math.is_empty() or expected_math.is_empty() or decoded_math != expected_math:
		return PackedByteArray()
	return encoded
