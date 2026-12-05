# SPDX-License-Identifier: GPL-3.0-or-later
class_name MathComputationResult
extends RefCounted

const _SOLUTION_SCHEMA: String = "notlight.math.solutions"
const _SOLUTION_VERSION: int = 1
const _DOCUMENT_RESULT_KINDS: PackedStringArray = [
	"document",
	"expression",
	"condition",
	"finite_solutions",
	"finite_system_solutions",
]

var request_id: String = ""
var operation: StringName = &""
var ok: bool = false
var result_kind: StringName = &""
var document: Dictionary = {}
var latex: String = ""
var plain: String = ""
var error_code: StringName = &""
var detail: String = ""
var runtime: Dictionary = {}
var solutions: Dictionary = {}


static func from_protocol(event: Dictionary) -> MathComputationResult:
	var result: MathComputationResult = MathComputationResult.new()
	if str(event.get("type", "")) != "result":
		return _invalid(result, "Unexpected math-compute event type.")
	if int(event.get("protocol_version", -1)) != PythonComputeTools.PROTOCOL_VERSION:
		return _invalid(result, "Math-compute result protocol version mismatch.")

	result.request_id = str(event.get("request_id", "")).strip_edges()
	result.operation = StringName(str(event.get("operation", "")).strip_edges())
	result.ok = bool(event.get("ok", false))
	result.result_kind = StringName(str(event.get("result_kind", "")).strip_edges())
	result.error_code = StringName(str(event.get("error_code", "")).strip_edges())
	result.detail = str(event.get("detail", "")).left(8192)

	var runtime_value: Variant = event.get("runtime", {})
	if runtime_value is Dictionary:
		result.runtime = (runtime_value as Dictionary).duplicate(true)

	if result.request_id.is_empty() or not MathComputationOperation.is_supported(result.operation):
		return _invalid(result, "Math-compute result is missing request identity or operation.")
	if not _runtime_matches_provider(result.runtime):
		return _invalid(result, "Math-compute runtime signature disagrees with the active provider contract.")

	if not result.ok:
		if result.error_code.is_empty():
			return _invalid(result, "Math-compute failure did not include an error code.")
		return result

	if result.result_kind.is_empty():
		return _invalid(result, "Math-compute success did not include a result kind.")

	var representations: Variant = event.get("representations", {})
	if representations is not Dictionary:
		return _invalid(result, "Math-compute success did not include representations.")
	var typed_representations: Dictionary = representations as Dictionary
	result.latex = FormulaStore.normalize_source(str(typed_representations.get("latex", "")))
	result.plain = str(typed_representations.get("plain", "")).left(8192)
	if result.latex.is_empty():
		return _invalid(result, "Math-compute success returned empty LaTeX.")

	var math_value: Variant = event.get("math", {})
	if math_value is Dictionary and not (math_value as Dictionary).is_empty():
		result.document = MathContractV1.normalize_document(math_value)
		if result.document.is_empty():
			return _invalid(result, "Math-compute success returned an invalid Math Contract document.")
	elif _DOCUMENT_RESULT_KINDS.has(String(result.result_kind)):
		return _invalid(result, "Math-compute result kind requires a Math Contract document.")

	var solutions_value: Variant = event.get("solutions", {})
	if solutions_value is Dictionary:
		var candidate_solutions: Dictionary = (solutions_value as Dictionary).duplicate(true)
		if (
			str(candidate_solutions.get("schema", "")) == _SOLUTION_SCHEMA
			and int(candidate_solutions.get("version", -1)) == _SOLUTION_VERSION
			and str(candidate_solutions.get("kind", "")) == String(result.result_kind)
		):
			result.solutions = candidate_solutions
		elif not candidate_solutions.is_empty():
			return _invalid(result, "Math-compute success returned an invalid solutions payload.")
	return result


static func _runtime_matches_provider(runtime: Dictionary) -> bool:
	return PythonComputeTools.runtime_signature_compatible(runtime)


static func _invalid(result: MathComputationResult, message: String) -> MathComputationResult:
	result.ok = false
	result.error_code = &"formula.compute.error.invalid_result"
	result.detail = message.left(8192)
	result.document = {}
	result.solutions = {}
	return result


func formula_record(template: Dictionary = {}) -> Dictionary:
	if not ok or latex.is_empty():
		return {}
	var foreground_value: Variant = template.get("foreground", FormulaStore.DEFAULT_FOREGROUND)
	var foreground: Color = foreground_value if foreground_value is Color else FormulaStore.DEFAULT_FOREGROUND
	var record: Dictionary = {
		"source_latex": latex,
		"display_mode": int(template.get("display_mode", FormulaStore.DEFAULT_DISPLAY_MODE)),
		"font_scale": float(template.get("font_scale", FormulaStore.DEFAULT_FONT_SCALE)),
		"foreground": foreground,
	}
	if MathContractV1.is_valid_document(document):
		record["math"] = document.duplicate(true)
	return FormulaStore.normalize_record(record)
