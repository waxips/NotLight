# SPDX-License-Identifier: GPL-3.0-or-later
class_name HandwrittenMathRecognitionService
extends Node

signal recognition_started(request_id: String)
signal recognition_succeeded(result: HandwrittenMathRecognitionResult)
signal recognition_failed(request_id: String, error_key: String, diagnostic: String)
signal recognition_cancelled(request_id: String)
signal runtime_changed(available: bool, root: String)

var _provider: HandwrittenMathRecognitionProvider = SeshatHandwrittenMathProvider.new()
var _active_request_id: String = ""
var _request_serial: int = 0


func _ready() -> void:
	add_to_group("optional_seshat")
	set_process(false)


func _exit_tree() -> void:
	_provider.close()


func is_runtime_available() -> bool:
	var optional: NotLightOptionalFeatures = NotLightOptionalFeatures.runtime()
	return (optional == null or not optional.busy("seshat")) and _provider.is_runtime_available()


func runtime_root() -> String:
	return _provider.runtime_root()


func runtime_root_validation_error(path: String) -> StringName:
	return _provider.runtime_root_validation_error(path)


func set_runtime_root(path: String) -> bool:
	var ok: bool = _provider.set_runtime_root(path)
	runtime_changed.emit(_provider.is_runtime_available(), _provider.runtime_root())
	return ok


func request_expression(expression: InkExpression) -> String:
	if not is_runtime_available() or not _active_request_id.is_empty() or expression == null or expression.is_empty():
		return ""
	_request_serial += 1
	var request_id: String = "ink_%d_%d" % [Time.get_ticks_msec(), _request_serial]
	if not _provider.begin(request_id, expression):
		return ""
	_active_request_id = request_id
	set_process(true)
	recognition_started.emit(request_id)
	return request_id


func cancel_active() -> bool:
	if _active_request_id.is_empty():
		return false
	_provider.cancel()
	return true


func _process(_delta: float) -> void:
	if _active_request_id.is_empty():
		set_process(false)
		return
	var state: Dictionary = _provider.poll()
	if not bool(state.get("finished", false)):
		return
	var request_id: String = _active_request_id
	_active_request_id = ""
	set_process(false)
	if bool(state.get("cancelled", false)):
		recognition_cancelled.emit(request_id)
		return
	var latex: String = str(state.get("latex", ""))
	if latex.is_empty():
		recognition_failed.emit(request_id, str(state.get("error_key", "handwriting.error.recognition_failed")), str(state.get("diagnostic", "")))
		return
	var result: HandwrittenMathRecognitionResult = HandwrittenMathRecognitionResult.new()
	result.request_id = request_id
	result.latex = latex
	result.provider_id = _provider.provider_id()
	result.elapsed_msec = int(state.get("elapsed_msec", 0))
	recognition_succeeded.emit(result)

func prepare_optional_change() -> bool:
	if not _active_request_id.is_empty(): return false
	_provider.close()
	return true

func refresh_optional_runtime() -> void:
	if not _active_request_id.is_empty(): return
	_provider = SeshatHandwrittenMathProvider.new()
	runtime_changed.emit(is_runtime_available(),runtime_root())
