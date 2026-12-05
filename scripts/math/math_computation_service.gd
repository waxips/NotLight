# SPDX-License-Identifier: GPL-3.0-or-later
class_name MathComputationService
extends Node

signal computation_started(request_id: String, operation: StringName)
signal computation_succeeded(request_id: String, result: MathComputationResult)
signal computation_failed(request_id: String, error_code: StringName, detail: String)
signal computation_cancelled(request_id: String)
signal backend_status_changed

const REQUEST_TIMEOUT_MSEC: int = 15000

var _provider: MathComputationProvider = SympyMathComputationProvider.new()
var _active_request: MathComputationRequest
var _active_started_msec: int = 0
var _submitted: bool = false
var _sequence: int = 0


func _ready() -> void:
	set_process(false)


func _exit_tree() -> void:
	_provider.shutdown()


func runtime_available() -> bool:
	return _provider.runtime_available()


func provider_signature() -> Dictionary:
	return _provider.provider_signature()


func is_busy() -> bool:
	return _active_request != null


func active_request_id() -> String:
	return _active_request.request_id if _active_request != null else ""


func operation_available(operation: StringName, document: Dictionary) -> bool:
	return MathComputationOperation.available(operation, document)


func preferred_operation(document: Dictionary) -> StringName:
	return MathComputationOperation.preferred(document)


func request(operation: StringName, document: Dictionary, symbol: String = "") -> String:
	if not operation_available(operation, document):
		return ""
	if _active_request != null:
		cancel_active(false)
	_sequence += 1
	var request_id: String = "math-%d-%d" % [Time.get_ticks_msec(), _sequence]
	var resolved_symbol: String = symbol.strip_edges()
	if operation == MathComputationOperation.SOLVE and resolved_symbol.is_empty():
		var symbols: PackedStringArray = MathContractV1.symbols_for_document(document)
		if symbols.size() == 1:
			resolved_symbol = symbols[0]
	_active_request = MathComputationRequest.make(request_id, operation, document, resolved_symbol)
	if not _active_request.is_valid():
		_active_request = null
		return ""
	_active_started_msec = Time.get_ticks_msec()
	_submitted = false
	computation_started.emit(request_id, operation)
	if not _provider.runtime_available():
		call_deferred("_fail_if_active", request_id, StringName(PythonComputeTools.missing_component_key()), "")
		return request_id
	if not _provider.ensure_started():
		call_deferred("_fail_if_active", request_id, &"formula.compute.error.backend_start", "")
		return request_id
	set_process(true)
	return request_id


func cancel_request(request_id: String) -> bool:
	if _active_request == null or _active_request.request_id != request_id:
		return false
	cancel_active(true)
	return true


func cancel_active(emit_signal: bool = true) -> void:
	if _active_request == null:
		return
	var request_id: String = _active_request.request_id
	_provider.cancel_active()
	_cleanup_active()
	if emit_signal:
		computation_cancelled.emit(request_id)
	backend_status_changed.emit()
	set_process(false)


func _process(_delta: float) -> void:
	if _active_request == null:
		# Keep the ready sidecar persistent without polling it every frame. The
		# next request re-enables processing; ensure_started() also detects a child
		# that exited while idle and restarts it.
		set_process(false)
		return
	for event: Dictionary in _provider.poll_events():
		_handle_provider_event(event)
		if _active_request == null:
			return
	if _provider.is_ready() and not _submitted:
		if not _provider.submit(_active_request):
			_fail_active(&"formula.compute.error.submit", "")
			return
		_submitted = true
		_active_started_msec = Time.get_ticks_msec()
	if _submitted and Time.get_ticks_msec() - _active_started_msec > REQUEST_TIMEOUT_MSEC:
		_fail_active(&"formula.compute.error.timeout", "")


func _handle_provider_event(event: Dictionary) -> void:
	var event_type: String = str(event.get("type", ""))
	match event_type:
		"ready":
			backend_status_changed.emit()
		"result":
			if _active_request == null or str(event.get("request_id", "")) != _active_request.request_id:
				return
			if str(event.get("operation", "")) != String(_active_request.operation):
				_fail_active(&"formula.compute.error.protocol", "math compute result operation mismatch")
				return
			var result: MathComputationResult = MathComputationResult.from_protocol(event)
			if not result.ok:
				var code: StringName = result.error_code if not result.error_code.is_empty() else &"formula.compute.error.invalid_result"
				_fail_active(code, result.detail)
				return
			var request_id: String = _active_request.request_id
			_cleanup_active()
			computation_succeeded.emit(request_id, result)
			set_process(false)
		"startup_timeout":
			_fail_active(&"formula.compute.error.backend_start", str(event.get("detail", "")))
		"protocol_error":
			_fail_active(&"formula.compute.error.protocol", str(event.get("detail", "")))
		"provider_exit":
			_fail_active(&"formula.compute.error.backend_exit", str(event.get("detail", "")))


func _fail_if_active(request_id: String, error_code: StringName, detail: String) -> void:
	if _active_request == null or _active_request.request_id != request_id:
		return
	_fail_active(error_code, detail)


func _fail_active(error_code: StringName, detail: String) -> void:
	var request_id: String = _active_request.request_id if _active_request != null else ""
	_provider.cancel_active()
	_cleanup_active()
	if not request_id.is_empty():
		computation_failed.emit(request_id, error_code, detail.left(8192))
	backend_status_changed.emit()
	set_process(false)


func _cleanup_active() -> void:
	_active_request = null
	_active_started_msec = 0
	_submitted = false
