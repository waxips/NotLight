# SPDX-License-Identifier: GPL-3.0-or-later
class_name PaddleFormulaRecognitionProvider
extends FormulaRecognitionProvider

const STARTUP_TIMEOUT_MSEC: int = 180000
const MAX_PROTOCOL_LINE_LENGTH: int = 512 * 1024
const MAX_DIAGNOSTIC_LENGTH: int = 8192
const MAX_PENDING_TRANSPORT_BYTES: int = 72 * 1024 * 1024
const MAX_SOCKET_READ_BYTES_PER_POLL: int = 512 * 1024
const MAX_SOCKET_WRITE_BYTES_PER_POLL: int = 512 * 1024

var _runner: SidecarProcessRunner = SidecarProcessRunner.new()
var _peer: StreamPeerTCP
var _ready: bool = false
var _starting: bool = false
var _startup_msec: int = 0
var _stdout_buffer: String = ""
var _socket_buffer: String = ""
var _diagnostic: String = ""
var _transport_token: String = ""
var _transport_port: int = 0
var _pending_write: PackedByteArray = PackedByteArray()
var _pending_write_offset: int = 0


func provider_id() -> StringName:
	return StringName(PaddleFormulaTools.PROVIDER_ID)


func provider_signature() -> Dictionary:
	return {
		"provider_id": PaddleFormulaTools.PROVIDER_ID,
		"model_name": PaddleFormulaTools.MODEL_NAME,
		"paddlex_version": PaddleFormulaTools.PADDLEX_VERSION,
		"runtime_contract": PaddleFormulaTools.RUNTIME_CONTRACT,
		"model_revision": PaddleFormulaTools.MODEL_REVISION,
		"weights_sha256": PaddleFormulaTools.MODEL_WEIGHTS_SHA256,
		"preprocess_version": PaddleFormulaTools.PREPROCESS_VERSION,
		"protocol_version": PaddleFormulaTools.PROTOCOL_VERSION,
	}


func runtime_available() -> bool:
	return PaddleFormulaTools.candidate_available()


func ensure_started() -> bool:
	if _runner.is_running():
		return true
	_reset_process_state()
	var python: String = PaddleFormulaTools.python_path()
	var arguments: PackedStringArray = PaddleFormulaTools.serve_arguments()
	if python.is_empty() or arguments.is_empty():
		return false
	if not _runner.start(python, arguments, 0, MAX_PROTOCOL_LINE_LENGTH):
		return false
	_starting = true
	_startup_msec = Time.get_ticks_msec()
	return true


func is_ready() -> bool:
	return _ready and _runner.is_running() and _peer != null and _peer.get_status() == StreamPeerTCP.STATUS_CONNECTED


func submit(request_id: String, image_png: PackedByteArray) -> bool:
	if not is_ready() or request_id.is_empty() or image_png.is_empty() or not _pending_write.is_empty():
		return false
	var header: Dictionary = {
		"type": "recognize",
		"token": _transport_token,
		"request_id": request_id,
		"image_encoding": "png",
		"image_size": image_png.size(),
	}
	var header_bytes: PackedByteArray = (JSON.stringify(header) + "\n").to_utf8_buffer()
	if header_bytes.size() + image_png.size() > MAX_PENDING_TRANSPORT_BYTES:
		return false
	_pending_write = header_bytes
	_pending_write.append_array(image_png)
	_pending_write_offset = 0
	return true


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
		_drain_startup_lines(events)
	_poll_transport(events)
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
	if is_ready():
		_queue_control_message("shutdown")
		_pump_transport_write()
	_runner.close()
	_reset_process_state()


func diagnostic_text() -> String:
	return _diagnostic


func _drain_startup_lines(events: Array[Dictionary]) -> void:
	while true:
		var newline: int = _stdout_buffer.find("\n")
		if newline < 0:
			if _stdout_buffer.length() > MAX_PROTOCOL_LINE_LENGTH:
				events.append({"type": "protocol_error", "detail": "startup protocol line exceeded the bounded limit"})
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
		if event_type == "transport_ready":
			if not _begin_transport(event):
				events.append({"type": "protocol_error", "detail": "failed to connect to local OCR transport"})
				cancel_active()
		elif event_type == "startup_status":
			events.append(event)
		elif event_type == "startup_error":
			events.append(event)


func _begin_transport(event: Dictionary) -> bool:
	var host: String = str(event.get("host", ""))
	var protocol_version: int = int(event.get("protocol_version", -1))
	var port: int = int(event.get("port", 0))
	var token: String = str(event.get("token", ""))
	if protocol_version != PaddleFormulaTools.PROTOCOL_VERSION or host != "127.0.0.1" or port <= 0 or port > 65535 or token.length() < 24:
		return false
	_transport_token = token
	_transport_port = port
	_peer = StreamPeerTCP.new()
	return _peer.connect_to_host(host, port) == OK


func _poll_transport(events: Array[Dictionary]) -> void:
	if _peer == null:
		return
	var poll_error: Error = _peer.poll()
	if poll_error != OK:
		events.append({"type": "protocol_error", "detail": "local OCR transport poll failed"})
		cancel_active()
		return
	var status: StreamPeerTCP.Status = _peer.get_status()
	if status == StreamPeerTCP.STATUS_CONNECTING:
		return
	if status == StreamPeerTCP.STATUS_ERROR or status == StreamPeerTCP.STATUS_NONE:
		if _starting or _ready:
			events.append({"type": "provider_exit", "detail": "local OCR transport disconnected"})
		cancel_active()
		return
	if status != StreamPeerTCP.STATUS_CONNECTED:
		return
	if not _ready:
		_ready = true
		_starting = false
		events.append({"type": "ready"})
	_pump_transport_write()
	_drain_transport_read(events)


func _pump_transport_write() -> void:
	if _peer == null or _peer.get_status() != StreamPeerTCP.STATUS_CONNECTED or _pending_write.is_empty():
		return
	var budget: int = MAX_SOCKET_WRITE_BYTES_PER_POLL
	while _pending_write_offset < _pending_write.size() and budget > 0:
		var chunk_end: int = mini(_pending_write.size(), _pending_write_offset + budget)
		var remaining: PackedByteArray = _pending_write.slice(_pending_write_offset, chunk_end)
		var write_result: Array = _peer.put_partial_data(remaining)
		if write_result.size() < 2:
			return
		var error_code: int = int(write_result[0])
		var sent: int = maxi(0, int(write_result[1]))
		if error_code != OK and error_code != ERR_BUSY:
			_diagnostic = "local OCR transport write failed (%d)" % error_code
			return
		if sent <= 0:
			return
		_pending_write_offset += sent
		budget -= sent
		if sent < remaining.size():
			return
	_pending_write = PackedByteArray()
	_pending_write_offset = 0


func _drain_transport_read(events: Array[Dictionary]) -> void:
	if _peer == null:
		return
	var budget: int = MAX_SOCKET_READ_BYTES_PER_POLL
	while budget > 0:
		var available: int = _peer.get_available_bytes()
		if available <= 0:
			break
		var requested: int = mini(available, budget)
		var read_result: Array = _peer.get_partial_data(requested)
		if read_result.size() < 2:
			break
		var error_code: int = int(read_result[0])
		var bytes: PackedByteArray = read_result[1] as PackedByteArray
		if error_code != OK and error_code != ERR_BUSY:
			events.append({"type": "protocol_error", "detail": "local OCR transport read failed"})
			return
		if bytes.is_empty():
			break
		_socket_buffer += bytes.get_string_from_utf8()
		budget -= bytes.size()
	_drain_socket_lines(events)


func _drain_socket_lines(events: Array[Dictionary]) -> void:
	while true:
		var newline: int = _socket_buffer.find("\n")
		if newline < 0:
			if _socket_buffer.length() > MAX_PROTOCOL_LINE_LENGTH:
				events.append({"type": "protocol_error", "detail": "response protocol line exceeded the bounded limit"})
			return
		var line: String = _socket_buffer.substr(0, newline).strip_edges()
		_socket_buffer = _socket_buffer.substr(newline + 1)
		if line.is_empty():
			continue
		var parsed: Variant = JSON.parse_string(line)
		if parsed is Dictionary:
			events.append(parsed as Dictionary)
		else:
			events.append({"type": "protocol_error", "detail": line.left(2048)})


func _queue_control_message(kind: String) -> void:
	if not _pending_write.is_empty() or _transport_token.is_empty():
		return
	_pending_write = (JSON.stringify({"type": kind, "token": _transport_token}) + "\n").to_utf8_buffer()
	_pending_write_offset = 0


func _reset_process_state() -> void:
	_ready = false
	_starting = false
	_startup_msec = 0
	_stdout_buffer = ""
	_socket_buffer = ""
	_transport_token = ""
	_transport_port = 0
	_pending_write = PackedByteArray()
	_pending_write_offset = 0
	if _peer != null:
		_peer.disconnect_from_host()
	_peer = null
