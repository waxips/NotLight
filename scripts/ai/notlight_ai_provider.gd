# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightAiProvider
extends Node

# Async OpenAI-compatible transport. No request is made until explicitly asked.
signal completed(kind: StringName, payload: Dictionary)
signal failed(kind: StringName, reason: String, http_status: int)
signal partial_answer(text: String)

const DEFAULT_ENDPOINT: String = "http://127.0.0.1:1234/v1"
const MAX_RESPONSE_BYTES: int = 1024 * 1024
const MAX_MODELS_RESPONSE_BYTES: int = 4 * 1024 * 1024
var _request: HTTPRequest
var _kind: StringName = &""
var _stream: NotLightAiStream


static func is_local(endpoint: String) -> bool:
	return endpoint.begins_with("http://127.0.0.1:") or endpoint.begins_with("http://localhost:") or endpoint.begins_with("http://127.0.0.1/") or endpoint.begins_with("http://localhost/")


static func normalize_endpoint(raw: String) -> String:
	var endpoint: String = raw.strip_edges().trim_suffix("/")
	if endpoint.is_empty() or endpoint.length() > 512:
		return ""
	# Only permit TLS remote endpoints or loopback HTTP; reject credentials,
	# query/fragment, whitespace, and ambiguous backslash URL syntax.
	var pattern: RegEx = RegEx.new()
	pattern.compile("^(https://[A-Za-z0-9.-]+(?::[0-9]{1,5})?|http://(?:localhost|127\\.0\\.0\\.1)(?::[0-9]{1,5})?)(/[A-Za-z0-9._~/-]*)?$")
	if pattern.search(endpoint) == null or endpoint.contains("/../") or endpoint.ends_with("/.."):
		return ""
	var authority: String = endpoint.get_slice("://", 1).get_slice("/", 0)
	if authority.contains(":") and (int(authority.get_slice(":", 1)) <= 0 or int(authority.get_slice(":", 1)) > 65535):
		return ""
	if authority.is_empty() or authority.begins_with(".") or authority.ends_with("."):
		return ""
	if endpoint.get_slice("://", 1).find("/") < 0:
		endpoint += "/v1"
	return endpoint


func is_busy() -> bool:
	return _request != null or _stream != null


func discover(endpoint: String, secret: String) -> bool:
	return _start(&"models", endpoint, secret, "/models", HTTPClient.METHOD_GET, "")


func chat(endpoint: String, secret: String, model: String, messages: Array[Dictionary], max_tokens: int, timeout_seconds: int = 1200, streaming: bool = false) -> bool:
	if model.strip_edges().is_empty() or model.length() > 512:
		return false
	var payload: Dictionary = {"model": model, "messages": messages, "stream": false}
	# Official OpenAI Chat Completions reasoning models require the newer field;
	# LM Studio and most local compatible servers implement max_tokens.
	var base: String = normalize_endpoint(endpoint)
	var token_field: String = "max_completion_tokens" if base.begins_with("https://api.openai.com/") else "max_tokens"
	payload[token_field] = clampi(max_tokens, 128, 4096)
	if streaming:
		payload["stream"] = true
		return _start_stream(base, secret, JSON.stringify(payload), timeout_seconds)
	return _start(&"chat", endpoint, secret, "/chat/completions", HTTPClient.METHOD_POST, JSON.stringify(payload), timeout_seconds)


func cancel() -> void:
	if _stream != null:
		var stream_node: NotLightAiStream = _stream
		_stream = null
		stream_node.cancel()
		stream_node.queue_free()
	if _request == null:
		return
	var old: HTTPRequest = _request
	_request = null
	_kind = &""
	old.cancel_request()
	old.queue_free()


func _exit_tree() -> void:
	cancel()


func _start(kind: StringName, endpoint: String, secret: String, path: String, method: HTTPClient.Method, body: String, timeout_seconds: int = 1200) -> bool:
	var base: String = normalize_endpoint(endpoint)
	if is_busy() or base.is_empty() or secret.contains("\n") or secret.contains("\r") or secret.length() > 4096:
		return false
	var headers: PackedStringArray = PackedStringArray(["Content-Type: application/json", "Accept: application/json"])
	if not secret.is_empty():
		headers.append("Authorization: Bearer " + secret)
	var request_node: HTTPRequest = HTTPRequest.new()
	request_node.use_threads = true
	request_node.timeout = 20.0 if kind == &"models" else float(clampi(timeout_seconds, 60, 3600))
	request_node.body_size_limit = MAX_RESPONSE_BYTES
	if kind == &"models":
		request_node.body_size_limit = MAX_MODELS_RESPONSE_BYTES
	request_node.max_redirects = 0
	add_child(request_node)
	_request = request_node
	_kind = kind
	request_node.request_completed.connect(_on_completed.bind(request_node))
	var start_error: Error = request_node.request(base + path, headers, method, body)
	if start_error != OK:
		cancel()
		return false
	return true


func _on_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, source: HTTPRequest) -> void:
	if source != _request:
		return
	var kind: StringName = _kind
	_request = null
	_kind = &""
	source.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS:
		if result == HTTPRequest.RESULT_TIMEOUT:
			failed.emit(kind, NotLightL10n.text("ai.error.timeout"), 0)
		else:
			failed.emit(kind, NotLightL10n.text("ai.error.transport", {"code": result}), 0)
		return
	if response_code < 200 or response_code >= 300:
		# Do not display raw provider errors (may contain secrets or user data).
		failed.emit(kind, http_error(response_code), response_code)
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if parsed is not Dictionary:
		failed.emit(kind, NotLightL10n.text("ai.error.response"), response_code)
		return
	completed.emit(kind, parsed as Dictionary)


static func model_ids(payload: Dictionary, free_only: bool = false) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	var rows: Variant = payload.get("data", [])
	if rows is not Array:
		return result
	for row: Variant in rows:
		if row is Dictionary:
			var value: Variant = row.get("id", "")
			if value is String and not value.is_empty() and value.length() <= 512 and not result.has(value):
				if free_only and value != "openrouter/free" and not value.ends_with(":free"):
					continue
				result.append(value)
				if result.size() >= 200:
					break
	return result


static func assistant_text(payload: Dictionary) -> String:
	var choices: Variant = payload.get("choices", [])
	if choices is not Array or choices.is_empty() or choices[0] is not Dictionary:
		return ""
	var message: Variant = choices[0].get("message", {})
	if message is not Dictionary:
		return ""
	var content: Variant = message.get("content", "")
	return content if content is String else ""


static func http_error(code: int) -> String:
	match code:
		401, 403:
			return NotLightL10n.text("ai.error.auth", {"code": code})
		429:
			return NotLightL10n.text("ai.error.rate")
		402:
			return NotLightL10n.text("ai.error.payment")
	return NotLightL10n.text("ai.error.http", {"code": code})


func _start_stream(base: String, secret: String, body: String, timeout_seconds: int) -> bool:
	if is_busy() or base.is_empty() or secret.contains("\n") or secret.contains("\r") or secret.length() > 4096:
		return false
	var stream_node: NotLightAiStream = NotLightAiStream.new()
	add_child(stream_node)
	_stream = stream_node
	stream_node.partial_answer.connect(_on_stream_partial.bind(stream_node))
	stream_node.finished.connect(_on_stream_finished.bind(stream_node))
	if not stream_node.start(base, secret, body, timeout_seconds):
		cancel()
		return false
	return true


func _on_stream_partial(answer: String, source: NotLightAiStream) -> void:
	if source == _stream:
		partial_answer.emit(answer)


func _on_stream_finished(answer: String, error_key: String, code: int, source: NotLightAiStream) -> void:
	if source != _stream:
		return
	_stream = null
	source.queue_free()
	if not error_key.is_empty():
		if not answer.is_empty():
			partial_answer.emit(answer)
		failed.emit(&"chat", http_error(code) if code > 0 else NotLightL10n.text(error_key), code)
	else:
		completed.emit(&"chat", {"choices": [{"message": {"content": answer}, "finish_reason": source.finish_reason()}]})


static func was_limited(payload: Dictionary) -> bool:
	var choices: Variant = payload.get("choices", [])
	return choices is Array and not choices.is_empty() and choices[0] is Dictionary and choices[0].get("finish_reason") == "length"
