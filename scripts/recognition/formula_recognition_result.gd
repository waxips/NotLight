# SPDX-License-Identifier: GPL-3.0-or-later
class_name FormulaRecognitionResult
extends RefCounted

var request_id: String = ""
var latex: String = ""
var provider_id: String = ""
var model_name: String = ""
var paddlex_version: String = ""
var runtime_contract: String = ""
var model_revision: String = ""
var weights_sha256: String = ""
var preprocess_version: String = ""
var source_sha256: String = ""
var elapsed_msec: int = 0
var inference_passes: int = 1
var stabilized_retry: bool = false
var cache_hit: bool = false


func is_valid() -> bool:
	return (
		not request_id.is_empty()
		and not latex.strip_edges().is_empty()
		and not provider_id.is_empty()
		and not source_sha256.is_empty()
	)


func to_cache_record() -> Dictionary:
	return {
		"schema": "notlight.formula-recognition-result",
		"version": 1,
		"latex": FormulaStore.normalize_source(latex),
		"provider_id": provider_id,
		"model_name": model_name,
		"paddlex_version": paddlex_version,
		"runtime_contract": runtime_contract,
		"model_revision": model_revision,
		"weights_sha256": weights_sha256,
		"preprocess_version": preprocess_version,
		"source_sha256": source_sha256,
		"elapsed_msec": elapsed_msec,
		"inference_passes": inference_passes,
		"stabilized_retry": stabilized_retry,
	}


static func from_cache_record(
	record: Dictionary,
	request_id_value: String,
	expected_signature: Dictionary
) -> FormulaRecognitionResult:
	if str(record.get("schema", "")) != "notlight.formula-recognition-result" or int(record.get("version", 0)) != 1:
		return null
	var source: String = FormulaStore.normalize_source(str(record.get("latex", "")))
	if source.is_empty() or source.length() > FormulaStore.MAX_SOURCE_LENGTH:
		return null
	if str(record.get("provider_id", "")) != str(expected_signature.get("provider_id", "")):
		return null
	if str(record.get("model_name", "")) != str(expected_signature.get("model_name", "")):
		return null
	if str(record.get("paddlex_version", "")) != str(expected_signature.get("paddlex_version", "")):
		return null
	if str(record.get("runtime_contract", "")) != str(expected_signature.get("runtime_contract", "")):
		return null
	if str(record.get("model_revision", "")) != str(expected_signature.get("model_revision", "")):
		return null
	if str(record.get("weights_sha256", "")) != str(expected_signature.get("weights_sha256", "")):
		return null
	if str(record.get("preprocess_version", "")) != str(expected_signature.get("preprocess_version", "")):
		return null
	var result: FormulaRecognitionResult = FormulaRecognitionResult.new()
	result.request_id = request_id_value
	result.latex = source
	result.provider_id = str(record.get("provider_id", ""))
	result.model_name = str(record.get("model_name", ""))
	result.paddlex_version = str(record.get("paddlex_version", ""))
	result.runtime_contract = str(record.get("runtime_contract", ""))
	result.model_revision = str(record.get("model_revision", ""))
	result.weights_sha256 = str(record.get("weights_sha256", ""))
	result.preprocess_version = str(record.get("preprocess_version", ""))
	result.source_sha256 = str(record.get("source_sha256", ""))
	result.elapsed_msec = maxi(0, int(record.get("elapsed_msec", 0)))
	result.inference_passes = maxi(1, int(record.get("inference_passes", 1)))
	result.stabilized_retry = bool(record.get("stabilized_retry", false))
	result.cache_hit = true
	return result if result.is_valid() else null
