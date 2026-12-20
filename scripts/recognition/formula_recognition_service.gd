# SPDX-License-Identifier: GPL-3.0-or-later
class_name FormulaRecognitionService
extends Node

signal backend_status_changed
signal recognition_started(request_id: String)
signal recognition_status(request_id: String, status_key: String)
signal recognition_succeeded(request_id: String, result: FormulaRecognitionResult)
signal recognition_failed(request_id: String, message_key: String, detail: String)
signal recognition_cancelled(request_id: String)

const CACHE_ROOT: String = "user://notlight/cache/formula_recognition"
const REQUEST_TIMEOUT_MSEC: int = 240000
const MAX_IMAGE_PIXELS: int = 40_000_000
const MAX_IMAGE_DIMENSION: int = 12000
const MAX_PNG_BYTES: int = 64 * 1024 * 1024
const IDLE_PROVIDER_POLL_SECONDS: float = 0.25

var _cache: FormulaRecognitionCache = FormulaRecognitionCache.new()
var _provider: FormulaRecognitionProvider = PaddleFormulaRecognitionProvider.new()
var _active_request: FormulaRecognitionRequest
var _active_cache_key: String = ""
var _active_started_msec: int = 0
var _submitted: bool = false
var _request_serial: int = 0
var _idle_poll_accumulator: float = 0.0
var _last_status_request_id: String = ""
var _last_status_key: String = ""


func _ready() -> void:
	add_to_group("optional_ocr")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CACHE_ROOT))
	_cache.setup()
	set_process(false)


func _exit_tree() -> void:
	_provider.shutdown()
	_cleanup_active_request()


func _process(delta: float) -> void:
	if _active_request == null and _provider.is_ready():
		_idle_poll_accumulator += delta
		if _idle_poll_accumulator < IDLE_PROVIDER_POLL_SECONDS:
			return
		_idle_poll_accumulator = 0.0
	var events: Array[Dictionary] = _provider.poll_events()
	for event: Dictionary in events:
		_handle_provider_event(event)
	if _active_request != null:
		if Time.get_ticks_msec() - _active_started_msec > REQUEST_TIMEOUT_MSEC:
			_fail_active("formula.ocr.error.timeout", _provider_diagnostic())
			return
		if _provider.is_ready() and not _submitted:
			_set_status(_active_request.request_id, "formula.ocr.status.recognizing")
			if not _provider.submit(_active_request.request_id, _active_request.image_png):
				_fail_active("formula.ocr.error.sidecar_write", _provider_diagnostic())
				return
			_submitted = true
	set_process(_active_request != null or _provider.is_ready())


func runtime_installed() -> bool:
	var optional: NotLightOptionalFeatures = NotLightOptionalFeatures.runtime()
	return (optional == null or not optional.busy("ocr")) and _provider.runtime_available()


func backend_status_text() -> String:
	var missing_key: String = PaddleFormulaTools.missing_component_key()
	if not missing_key.is_empty():
		return NotLightL10n.text(missing_key)
	if _provider.is_ready():
		return NotLightL10n.text("formula.ocr.backend.ready", {"model": PaddleFormulaTools.MODEL_NAME})
	return NotLightL10n.text("formula.ocr.backend.installed", {"model": PaddleFormulaTools.MODEL_NAME})


func status_key_for_request(request_id: String) -> String:
	return _last_status_key if request_id == _last_status_request_id else ""


func request_image(image: Image) -> String:
	if image == null or image.is_empty():
		return ""
	if image.get_width() > MAX_IMAGE_DIMENSION or image.get_height() > MAX_IMAGE_DIMENSION:
		return ""
	if image.get_width() * image.get_height() > MAX_IMAGE_PIXELS:
		return ""
	cancel_active(false)
	_request_serial += 1
	var request_id: String = "ocr-%d-%d" % [int(Time.get_unix_time_from_system()), _request_serial]
	var request: FormulaRecognitionRequest = FormulaRecognitionRequest.from_image(image, request_id)
	if request == null or not request.is_valid() or request.image_png.size() > MAX_PNG_BYTES:
		return ""
	var signature: Dictionary = _provider.provider_signature()
	var cache_key: String = request.cache_key(signature)
	if cache_key.is_empty():
		return ""
	var cached: FormulaRecognitionResult = _cache.lookup(cache_key, request_id, signature)
	if cached != null:
		recognition_started.emit(request_id)
		_set_status(request_id, "formula.ocr.status.cache_hit")
		call_deferred("_emit_cached_result", request_id, cached)
		return request_id
	if not runtime_installed():
		recognition_started.emit(request_id)
		_set_status(request_id, "formula.ocr.status.preparing")
		call_deferred("_emit_missing_runtime", request_id)
		return request_id
	_active_request = request
	_active_cache_key = cache_key
	_active_started_msec = Time.get_ticks_msec()
	_submitted = false
	_idle_poll_accumulator = 0.0
	recognition_started.emit(request_id)
	_set_status(request_id, "formula.ocr.status.loading_model")
	if not _provider.ensure_started():
		# Keep failure delivery asynchronous. request_image() returns the request id to
		# the UI before terminal signals fire, so callers can install their modal state
		# without racing a synchronous provider-start failure.
		call_deferred("_fail_active_if_request", request_id, "formula.ocr.error.backend_start", _provider_diagnostic())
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
	_cleanup_active_request()
	if emit_signal:
		recognition_cancelled.emit(request_id)
	set_process(false)


func _emit_cached_result(request_id: String, result: FormulaRecognitionResult) -> void:
	if result == null:
		return
	result.request_id = request_id
	recognition_succeeded.emit(request_id, result)


func _emit_missing_runtime(request_id: String) -> void:
	var key: String = PaddleFormulaTools.missing_component_key()
	recognition_failed.emit(request_id, "optional.need_ocr" if key.is_empty() else key, "")


func _set_status(request_id: String, status_key: String) -> void:
	_last_status_request_id = request_id
	_last_status_key = status_key
	recognition_status.emit(request_id, status_key)


func _handle_provider_event(event: Dictionary) -> void:
	var event_type: String = str(event.get("type", ""))
	match event_type:
		"startup_status", "status":
			var status_request_id: String = str(event.get("request_id", ""))
			if event_type == "startup_status":
				status_request_id = _active_request.request_id if _active_request != null else ""
			if _active_request != null and status_request_id == _active_request.request_id:
				var status_key: String = str(event.get("status_key", ""))
				if not status_key.is_empty():
					_set_status(status_request_id, status_key)
		"ready":
			backend_status_changed.emit()
		"result":
			if _active_request == null or str(event.get("request_id", "")) != _active_request.request_id:
				return
			var latex: String = FormulaStore.normalize_source(str(event.get("latex", "")))
			if latex.is_empty():
				_fail_active("formula.ocr.error.empty_result", str(event.get("detail", "")))
				return
			var signature: Dictionary = _provider.provider_signature()
			var result: FormulaRecognitionResult = FormulaRecognitionResult.new()
			result.request_id = _active_request.request_id
			result.latex = latex
			result.provider_id = str(signature.get("provider_id", ""))
			result.model_name = str(signature.get("model_name", ""))
			result.paddlex_version = str(signature.get("paddlex_version", ""))
			result.runtime_contract = str(signature.get("runtime_contract", ""))
			result.model_revision = str(signature.get("model_revision", ""))
			result.weights_sha256 = str(signature.get("weights_sha256", ""))
			result.preprocess_version = str(signature.get("preprocess_version", ""))
			result.source_sha256 = _active_request.source_sha256
			result.elapsed_msec = maxi(0, int(event.get("elapsed_msec", Time.get_ticks_msec() - _active_started_msec)))
			result.inference_passes = maxi(1, int(event.get("inference_passes", 1)))
			result.stabilized_retry = bool(event.get("stabilized_retry", false))
			_cache.store(_active_cache_key, result)
			var request_id: String = _active_request.request_id
			_cleanup_active_request()
			recognition_succeeded.emit(request_id, result)
			set_process(_provider.is_ready())
		"error":
			if _active_request != null and str(event.get("request_id", "")) == _active_request.request_id:
				_fail_active("formula.ocr.error.recognition_failed", str(event.get("detail", "")))
		"startup_error", "startup_timeout", "protocol_error", "provider_exit":
			if _active_request != null:
				_fail_active("formula.ocr.error.backend_failed", str(event.get("detail", "")))
			else:
				backend_status_changed.emit()
				set_process(false)


func _fail_active_if_request(request_id: String, message_key: String, detail: String) -> void:
	if _active_request == null or _active_request.request_id != request_id:
		return
	_fail_active(message_key, detail)


func _fail_active(message_key: String, detail: String) -> void:
	var request_id: String = _active_request.request_id if _active_request != null else ""
	_provider.cancel_active()
	_cleanup_active_request()
	if not request_id.is_empty():
		recognition_failed.emit(request_id, message_key, detail.left(8192))
	backend_status_changed.emit()
	set_process(false)


func _provider_diagnostic() -> String:
	if _provider is PaddleFormulaRecognitionProvider:
		return (_provider as PaddleFormulaRecognitionProvider).diagnostic_text()
	return ""


func _cleanup_active_request() -> void:
	_active_request = null
	_active_cache_key = ""
	_active_started_msec = 0
	_submitted = false
	_idle_poll_accumulator = 0.0

func prepare_optional_change() -> bool:
	if _active_request != null: return false
	_provider.shutdown()
	set_process(false)
	return true

func refresh_optional_runtime() -> void:
	backend_status_changed.emit()
