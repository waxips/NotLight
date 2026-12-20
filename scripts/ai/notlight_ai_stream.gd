# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightAiStream
extends Node

# Optional OpenAI-compatible SSE transport. The non-streaming threaded
# HTTPRequest remains the default. Never poll in a busy loop or follow redirects.
signal partial_answer(text: String)
signal finished(text: String, error_key: String, http_status: int)
const MAX_BYTES: int = 1024 * 1024
const MAX_TEXT: int = 48000
var _client: HTTPClient
var _path: String = ""
var _headers: PackedStringArray = PackedStringArray()
var _body: String = ""
var _sent: bool = false
var _checked_response: bool = false
var _received: int = 0
var _buffer: PackedByteArray = PackedByteArray()
var _event_data: String = ""
var _answer: String = ""
var _done: bool = false
var _finish_reason: String = ""
var _parse_failed: bool = false
var _deadline: int = 0
var _last_publish: int = 0
var _published_length: int = 0


func start(base: String, secret: String, body: String, timeout_seconds: int) -> bool:
	var url: String = base.get_slice("://", 1)
	var authority: String = url.get_slice("/", 0)
	var host: String = authority.get_slice(":", 0)
	var secure: bool = base.begins_with("https://")
	var port: int = int(authority.get_slice(":", 1)) if authority.contains(":") else (443 if secure else 80)
	if port <= 0 or port > 65535:
		return false
	_path = url.substr(authority.length()) + "/chat/completions"
	_headers = PackedStringArray(["Content-Type: application/json", "Accept: text/event-stream", "Accept-Encoding: identity"])
	if not secret.is_empty():
		_headers.append("Authorization: Bearer " + secret)
	_body = body
	_client = HTTPClient.new()
	_client.blocking_mode_enabled = false
	_client.read_chunk_size = 16384
	var tls: TLSOptions = TLSOptions.client() if secure else null
	if _client.connect_to_host(host, port, tls) != OK:
		cancel()
		return false
	_deadline = Time.get_ticks_msec() + clampi(timeout_seconds, 60, 3600) * 1000
	set_process(true)
	return true


func cancel() -> void:
	set_process(false)
	if _client != null:
		_client.close()
		_client = null
	_headers.clear()
	_body = ""


func _exit_tree() -> void:
	cancel()


func _process(_delta: float) -> void:
	if _client == null:
		return
	if Time.get_ticks_msec() >= _deadline:
		_end("ai.error.timeout")
		return
	var status: HTTPClient.Status = _client.get_status()
	if status in [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_REQUESTING, HTTPClient.STATUS_BODY]:
		var poll_error: Error = _client.poll()
		if poll_error != OK:
			_end("ai.error.stream")
			return
	status = _client.get_status()
	if status == HTTPClient.STATUS_CONNECTED and not _sent:
		_sent = true
		if _client.request(HTTPClient.METHOD_POST, _path, _headers, _body) != OK:
			_end("ai.error.stream")
		return
	if _sent and not _checked_response and _client.has_response():
		_checked_response = true
		var code: int = _client.get_response_code()
		if code < 200 or code >= 300:
			_end("ai.error.http", code)
			return
	if status == HTTPClient.STATUS_BODY:
		# One bounded chunk per frame; UTF-8 is decoded only at complete line
		# boundaries, so Cyrillic and other multi-byte characters survive splits.
		feed_bytes(_client.read_response_body_chunk())
		if _parse_failed:
			_end("ai.error.stream")
			return
		if _done:
			_end("" if not _answer.strip_edges().is_empty() else "ai.error.response")
			return
		var now: int = Time.get_ticks_msec()
		if _answer.length() != _published_length and now - _last_publish >= 150:
			_last_publish = now
			_published_length = _answer.length()
			partial_answer.emit(_answer)
		return
	if status == HTTPClient.STATUS_CONNECTED and _sent and _checked_response:
		_finish_body()
	elif status == HTTPClient.STATUS_DISCONNECTED and _sent and _checked_response:
		_finish_body()
	elif status not in [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_REQUESTING]:
		_end("ai.error.stream")


func _finish_body() -> void:
	if not _buffer.is_empty():
		_consume_line(_buffer.get_string_from_utf8().trim_suffix("\r"))
		_buffer.clear()
	_dispatch_event()
	_end("" if not _parse_failed and (_done or not _finish_reason.is_empty()) and not _answer.strip_edges().is_empty() else "ai.error.stream")


func _end(error_key: String, code: int = 0) -> void:
	cancel()
	finished.emit(_answer, error_key, code)


func feed_bytes(chunk: PackedByteArray) -> void:
	if _done or _parse_failed or chunk.is_empty():
		return
	_received += chunk.size()
	if _received > MAX_BYTES:
		_parse_failed = true
		return
	_buffer.append_array(chunk)
	var start_index: int = 0
	for index: int in range(_buffer.size()):
		if _buffer[index] != 10:
			continue
		var line: String = _buffer.slice(start_index, index).get_string_from_utf8().trim_suffix("\r")
		start_index = index + 1
		_consume_line(line)
		if _done or _parse_failed:
			break
	if start_index > 0:
		_buffer = _buffer.slice(start_index)
	if _buffer.size() > 131072 or _event_data.length() > 131072:
		_parse_failed = true


func _consume_line(line: String) -> void:
	if line.is_empty():
		_dispatch_event()
	elif line.begins_with("data:"):
		var value: String = line.substr(5)
		if value.begins_with(" "):
			value = value.substr(1)
		if not _event_data.is_empty():
			_event_data += "\n"
		_event_data += value


func _dispatch_event() -> void:
	var data: String = _event_data.strip_edges()
	_event_data = ""
	if data.is_empty() or _done or _parse_failed:
		return
	if data == "[DONE]":
		_done = true
		return
	var parsed: Variant = JSON.parse_string(data)
	if parsed is not Dictionary or parsed.has("error"):
		_parse_failed = true
		return
	var choices: Variant = parsed.get("choices", [])
	if choices is not Array or choices.is_empty():
		return
	if choices[0] is not Dictionary:
		_parse_failed = true
		return
	var choice: Dictionary = choices[0] as Dictionary
	var delta: Variant = choice.get("delta", {})
	if delta is Dictionary:
		var content: Variant = delta.get("content", "")
		if content is String:
			_answer += content
			if _answer.length() > MAX_TEXT:
				_parse_failed = true
	var reason: Variant = choice.get("finish_reason")
	if reason is String and not reason.is_empty():
		_finish_reason = reason


func finish_reason() -> String:
	return _finish_reason


func answer_text() -> String:
	return _answer


func is_complete() -> bool:
	return _done and not _parse_failed
