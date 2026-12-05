# SPDX-License-Identifier: GPL-3.0-or-later
class_name SympyMathComputationProvider
extends MathComputationProvider

const STARTUP_TIMEOUT_MSEC: int = 15000
const MAX_PROTOCOL_LINE_LENGTH: int = 512 * 1024
const MAX_REQUEST_BYTES: int = 256 * 1024
const MAX_DIAGNOSTIC_LENGTH: int = 8192

var _runner: SidecarProcessRunner = SidecarProcessRunner.new()
var _ready: bool = false
var _starting: bool = false
var _startup_msec: int = 0
var _stdout_buffer: String = ""
var _diagnostic: String = ""


func provider_id() -> StringName:
	return StringName(PythonComputeTools.PROVIDER_ID)


func provider_signature() -> Dictionary:
	return PythonComputeTools.provider_signature()


func runtime_available() -> bool:
	return PythonComputeTools.candidate_available()


func ensure_started() -> bool:
	if _runner.is_running():
		return true
	_reset_process_state()
	var python: String = PythonComputeTools.python_path()
	var arguments: PackedStringArray = PythonComputeTools.serve_arguments()
	if python.is_empty() or arguments.is_empty():
		return false
	if not _runner.start(python, arguments, 0, MAX_PROTOCOL_LINE_LENGTH):
		return false
	_starting = true
	_startup_msec = Time.get_ticks_msec()
	return true


func is_ready() -> bool:
	return _ready and _runner.is_running()


func submit(request: MathComputationRequest) -> bool:
	if request == null or not request.is_valid() or not is_ready():
		return false
	# One audited codec owns the Godot -> Python JSON boundary. In-memory roots
	# are lowered there to the stable sqrt/core-arithmetic compatibility vocabulary.
	# Do not stringify or rewrite Math Contract nodes ad hoc in the provider.
	var encoded: PackedByteArray = MathComputeWireV1.encode_request(request)
	if encoded.size() <= 0 or encoded.size() > MAX_REQUEST_BYTES:
		return false
	encoded.append(10)
	return _runner.write_bytes(encoded, true)


func poll_events() -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if not _runner.is_running():
		if _starting or _ready:
			var final_state: Dictionary = _runner.poll()
			var detail: String = str(final_state.get("stderr", "")).strip_edges()
			if detail.is_empty():
				detail = _diagnostic
			events.append({"type": "provider_exit", "detail": detail.left(MAX_DIAGNOSTIC_LENGTH)})
			_reset_process_state()
		return events
	var state: Dictionary = _runner.poll()
	var stderr_chunk: String = _runner.take_stderr_text().strip_edges()
	if not stderr_chunk.is_empty():
		_diagnostic = (_diagnostic + "\n" + stderr_chunk).strip_edges().right(MAX_DIAGNOSTIC_LENGTH)
	var stdout_chunk: String = _runner.take_stdout_text()
	if not stdout_chunk.is_empty():
		_stdout_buffer += stdout_chunk
		_drain_lines(events)
	if _starting and Time.get_ticks_msec() - _startup_msec > STARTUP_TIMEOUT_MSEC:
		events.append({"type": "startup_timeout", "detail": _diagnostic})
		cancel_active()
	if bool(state.get("finished", false)):
		var detail: String = str(state.get("stderr", "")).strip_edges()
		if detail.is_empty():
			detail = _diagnostic
		events.append({"type": "provider_exit", "detail": detail.left(MAX_DIAGNOSTIC_LENGTH)})
		_reset_process_state()
	return events


func cancel_active() -> void:
	_runner.cancel()
	_runner.close()
	_reset_process_state()


func shutdown() -> void:
	_runner.close()
	_reset_process_state()


func diagnostic_text() -> String:
	return _diagnostic


func _drain_lines(events: Array[Dictionary]) -> void:
	while true:
		var newline: int = _stdout_buffer.find("\n")
		if newline < 0:
			if _stdout_buffer.length() > MAX_PROTOCOL_LINE_LENGTH:
				events.append({"type": "protocol_error", "detail": "math compute protocol line exceeded the bounded limit"})
				cancel_active()
			return
		var line: String = _stdout_buffer.substr(0, newline).strip_edges()
		_stdout_buffer = _stdout_buffer.substr(newline + 1)
		if line.is_empty():
			continue
		var parsed: Variant = JSON.parse_string(line)
		if parsed is not Dictionary:
			events.append({"type": "protocol_error", "detail": line.left(2048)})
			continue
		var event: Dictionary = parsed as Dictionary
		var event_type: String = str(event.get("type", ""))
		if event_type == "ready":
			if int(event.get("protocol_version", -1)) != PythonComputeTools.PROTOCOL_VERSION:
				events.append({"type": "protocol_error", "detail": "math compute protocol version mismatch"})
				cancel_active()
				return
			var runtime_value: Variant = event.get("runtime", {})
			if runtime_value is not Dictionary:
				events.append({"type": "protocol_error", "detail": "math compute ready event is missing runtime identity"})
				cancel_active()
				return
			var runtime: Dictionary = runtime_value as Dictionary
			if not PythonComputeTools.runtime_signature_compatible(runtime):
				events.append({
					"type": "protocol_error",
					"detail": "math compute runtime contract mismatch: %s" % JSON.stringify(runtime),
				})
				cancel_active()
				return
			# Build/wire identity is diagnostic metadata, not protocol compatibility.
			# v47 incorrectly made this a hard gate and therefore disabled every
			# computation when a compatible sidecar omitted/lagged those fields.
			if not PythonComputeTools.runtime_build_is_current(runtime):
				_diagnostic = (
					"Compatible math sidecar uses a different diagnostic build identity. "
					+ "expected=%s/%s actual=%s/%s" % [
						PythonComputeTools.SIDECAR_BUILD_ID,
						PythonComputeTools.ROOT_WIRE_ENCODING,
						str(runtime.get("sidecar_build", "legacy")),
						str(runtime.get("root_wire", "legacy")),
					]
				).left(MAX_DIAGNOSTIC_LENGTH)
			_ready = true
			_starting = false
			events.append(event)
		elif event_type == "result":
			if int(event.get("protocol_version", -1)) != PythonComputeTools.PROTOCOL_VERSION:
				events.append({"type": "protocol_error", "detail": "math compute result protocol version mismatch"})
				cancel_active()
				return
			events.append(event)
		else:
			events.append({"type": "protocol_error", "detail": "unexpected math compute event: %s" % event_type})


func _reset_process_state() -> void:
	_ready = false
	_starting = false
	_startup_msec = 0
	_stdout_buffer = ""
