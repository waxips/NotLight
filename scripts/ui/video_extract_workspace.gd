# SPDX-License-Identifier: GPL-3.0-or-later
class_name VideoExtractWorkspace
extends Control

signal closed
signal place_resource_requested(resource_id: String)
signal info_requested(message: String)
signal error_requested(message: String)

const SCRUB_PREVIEW_INTERVAL_MSEC: int = 42


enum MotorTarget {
	NONE,
	FRAME_POSITION,
	CLIP_START,
	CLIP_END,
}

var extract_service: VideoExtractService
var media: VideoMediaService
var _editor: VideoExtractEditor
var _motor_overlay: GestureValueOverlay
var _motor_target: MotorTarget = MotorTarget.NONE
var _motor_original_value: float = 0.0
var _request_in_flight: bool = false
var _pending_promotion_artifact_id: String = ""
var _pending_promotion_purpose: String = ""
var _preview_request_serial: int = 0
var _latest_preview_request_id: int = 0
var _preview_dispatch_timer: Timer
var _preview_pending_timestamp: float = 0.0
var _preview_pending: bool = false
var _last_preview_dispatch_msec: int = 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_editor()
	_build_motor_overlay()
	_build_preview_dispatch_timer()


func configure(video_extract: VideoExtractService, video_media: VideoMediaService) -> void:
	_disconnect_service()
	extract_service = video_extract
	media = video_media
	_connect_service()
	if _editor != null:
		_editor.configure(media)


func open_editor(
	mode: VideoExtractEditor.Mode,
	asset_id: String,
	display_name: String,
	source_path: String,
	metadata: Dictionary,
	position_seconds: float,
	can_place: bool
) -> bool:
	if _editor == null or extract_service == null or not extract_service.is_available():
		return false
	if not _pending_promotion_artifact_id.is_empty() or _request_in_flight:
		return false
	return _editor.open_editor(mode, asset_id, display_name, source_path, metadata, position_seconds, can_place)


func close_editor() -> void:
	if _editor != null:
		_editor.close_editor()


func is_open() -> bool:
	return _editor != null and _editor.is_open()


func can_use_global_pie() -> bool:
	return is_open() and (_motor_overlay == null or not _motor_overlay.is_open())


func apply_interaction_context(context: InteractionContext) -> void:
	if context == null or not is_open():
		return
	context.surface = InteractionContext.Surface.EXTRACT_EDITOR
	context.extract_mode = int(_editor.get_mode())
	context.extract_can_execute = _editor.can_execute()
	context.extract_preview_playing = _editor.is_preview_playing()
	context.extract_has_result = _editor.has_result()
	context.extract_can_place_result = _editor.can_place_result()


func action_adjust_position() -> bool:
	if not is_open() or _editor.get_duration() <= 0.0 or _motor_overlay == null:
		return false
	_motor_target = MotorTarget.FRAME_POSITION
	_motor_original_value = _editor.get_current_position()
	_motor_overlay.open_media_time("extract.motor.position", _editor.get_duration(), _motor_original_value, 0.05)
	return true


func action_adjust_start() -> bool:
	if not is_open() or _editor.get_mode() != VideoExtractEditor.Mode.CLIP or _motor_overlay == null:
		return false
	_motor_target = MotorTarget.CLIP_START
	_motor_original_value = _editor.get_clip_start()
	var maximum: float = maxf(0.0, _editor.get_clip_end() - VideoExtractEditor.MIN_CLIP_SECONDS)
	_motor_overlay.open_media_time("extract.motor.start", maximum, _motor_original_value, 0.05)
	return true


func action_adjust_end() -> bool:
	if not is_open() or _editor.get_mode() != VideoExtractEditor.Mode.CLIP or _motor_overlay == null:
		return false
	_motor_target = MotorTarget.CLIP_END
	_motor_original_value = _editor.get_clip_end()
	var minimum: float = minf(_editor.get_duration(), _editor.get_clip_start() + VideoExtractEditor.MIN_CLIP_SECONDS)
	_motor_overlay.open_media_time_range("extract.motor.end", minimum, _editor.get_duration(), _motor_original_value, 0.05)
	return true


func action_toggle_playback() -> bool:
	return is_open() and _editor.toggle_preview_playback()


func action_execute() -> bool:
	return is_open() and _editor.execute_current()


func action_save_result() -> bool:
	return is_open() and _editor.save_result()


func action_place_result() -> bool:
	return is_open() and _editor.place_result()


func action_edit_result_again() -> bool:
	return is_open() and _editor.edit_result_again()


func action_close() -> bool:
	if not is_open():
		return false
	_editor.close_editor()
	return true


func _build_editor() -> void:
	_editor = VideoExtractEditor.new()
	_editor.name = "VideoExtractEditor"
	_editor.configure(media)
	_editor.closed.connect(_on_editor_closed)
	_editor.frame_extract_requested.connect(_on_frame_extract_requested)
	_editor.clip_extract_requested.connect(_on_clip_extract_requested)
	_editor.save_requested.connect(_on_save_requested)
	_editor.place_requested.connect(_on_place_requested)
	_editor.motor_value_requested.connect(_on_motor_value_requested)
	_editor.artifact_discard_requested.connect(_on_artifact_discard_requested)
	_editor.source_preview_requested.connect(_on_source_preview_requested)
	add_child(_editor)


func _build_motor_overlay() -> void:
	_motor_overlay = GestureValueOverlay.new()
	_motor_overlay.name = "VideoExtractMotorGestureValueOverlay"
	_motor_overlay.z_index = 2700
	_motor_overlay.value_previewed.connect(_on_motor_value_previewed)
	_motor_overlay.value_committed.connect(_on_motor_value_committed)
	_motor_overlay.value_cancelled.connect(_on_motor_value_cancelled)
	add_child(_motor_overlay)


func _build_preview_dispatch_timer() -> void:
	_preview_dispatch_timer = Timer.new()
	_preview_dispatch_timer.one_shot = true
	_preview_dispatch_timer.timeout.connect(_flush_preview_request)
	add_child(_preview_dispatch_timer)


func _connect_service() -> void:
	if extract_service == null:
		return
	if not extract_service.extraction_progress.is_connected(_on_extraction_progress):
		extract_service.extraction_progress.connect(_on_extraction_progress)
	if not extract_service.extraction_completed.is_connected(_on_extraction_completed):
		extract_service.extraction_completed.connect(_on_extraction_completed)
	if not extract_service.extraction_failed.is_connected(_on_extraction_failed):
		extract_service.extraction_failed.connect(_on_extraction_failed)
	if not extract_service.promotion_completed.is_connected(_on_promotion_completed):
		extract_service.promotion_completed.connect(_on_promotion_completed)
	if not extract_service.promotion_failed.is_connected(_on_promotion_failed):
		extract_service.promotion_failed.connect(_on_promotion_failed)
	if not extract_service.preview_frame_ready.is_connected(_on_preview_frame_ready):
		extract_service.preview_frame_ready.connect(_on_preview_frame_ready)
	if not extract_service.preview_frame_failed.is_connected(_on_preview_frame_failed):
		extract_service.preview_frame_failed.connect(_on_preview_frame_failed)


func _disconnect_service() -> void:
	if extract_service == null:
		return
	if extract_service.extraction_progress.is_connected(_on_extraction_progress):
		extract_service.extraction_progress.disconnect(_on_extraction_progress)
	if extract_service.extraction_completed.is_connected(_on_extraction_completed):
		extract_service.extraction_completed.disconnect(_on_extraction_completed)
	if extract_service.extraction_failed.is_connected(_on_extraction_failed):
		extract_service.extraction_failed.disconnect(_on_extraction_failed)
	if extract_service.promotion_completed.is_connected(_on_promotion_completed):
		extract_service.promotion_completed.disconnect(_on_promotion_completed)
	if extract_service.promotion_failed.is_connected(_on_promotion_failed):
		extract_service.promotion_failed.disconnect(_on_promotion_failed)
	if extract_service.preview_frame_ready.is_connected(_on_preview_frame_ready):
		extract_service.preview_frame_ready.disconnect(_on_preview_frame_ready)
	if extract_service.preview_frame_failed.is_connected(_on_preview_frame_failed):
		extract_service.preview_frame_failed.disconnect(_on_preview_frame_failed)


func _on_editor_closed() -> void:
	if extract_service != null:
		extract_service.cancel_preview_requests()
	if _preview_dispatch_timer != null:
		_preview_dispatch_timer.stop()
	_preview_pending = false
	_last_preview_dispatch_msec = 0
	_latest_preview_request_id = 0
	if _request_in_flight and extract_service != null and extract_service.is_busy():
		extract_service.cancel_active(true)
	_request_in_flight = false
	if _motor_overlay != null and _motor_overlay.is_open():
		_motor_overlay.close_without_signal()
	_motor_target = MotorTarget.NONE
	if _editor != null and _editor.has_result() and _pending_promotion_artifact_id.is_empty():
		var artifact: TransientArtifact = _editor.get_artifact()
		if artifact != null and extract_service != null:
			extract_service.discard_artifact(artifact)
	closed.emit()


func _on_source_preview_requested(timestamp_seconds: float) -> void:
	if extract_service == null or _editor == null:
		return
	_preview_pending_timestamp = timestamp_seconds
	_preview_pending = true
	var now_msec: int = Time.get_ticks_msec()
	var elapsed_msec: int = now_msec - _last_preview_dispatch_msec
	if _last_preview_dispatch_msec == 0 or elapsed_msec >= SCRUB_PREVIEW_INTERVAL_MSEC:
		_flush_preview_request()
		return
	if _preview_dispatch_timer != null:
		_preview_dispatch_timer.wait_time = float(SCRUB_PREVIEW_INTERVAL_MSEC - elapsed_msec) / 1000.0
		_preview_dispatch_timer.start()


func _flush_preview_request() -> void:
	if not _preview_pending or extract_service == null or _editor == null or not is_open():
		return
	var timestamp_seconds: float = _preview_pending_timestamp
	_preview_pending = false
	_preview_request_serial += 1
	_latest_preview_request_id = _preview_request_serial
	_last_preview_dispatch_msec = Time.get_ticks_msec()
	if not extract_service.request_preview_frame(_editor.get_source_asset_id(), timestamp_seconds, _latest_preview_request_id):
		_latest_preview_request_id = 0


func _on_preview_frame_ready(request_id: int, timestamp_seconds: float, image: Image) -> void:
	if request_id != _latest_preview_request_id or not is_open():
		return
	_editor.show_source_preview(image, timestamp_seconds)


func _on_preview_frame_failed(request_id: int, _message: String) -> void:
	if request_id == _latest_preview_request_id:
		_latest_preview_request_id = 0


func _on_frame_extract_requested(asset_id: String, timestamp_seconds: float) -> void:
	if extract_service == null or _editor == null:
		return
	extract_service.cancel_preview_requests()
	_latest_preview_request_id = 0
	_request_in_flight = true
	_editor.set_busy(true, "extract.status.extracting_frame")
	if not extract_service.extract_frame(asset_id, timestamp_seconds):
		_request_in_flight = false
		_editor.set_busy(false)


func _on_clip_extract_requested(asset_id: String, start_seconds: float, end_seconds: float) -> void:
	if extract_service == null or _editor == null:
		return
	extract_service.cancel_preview_requests()
	_latest_preview_request_id = 0
	_request_in_flight = true
	_editor.set_busy(true, "extract.status.extracting_clip")
	if not extract_service.extract_clip(asset_id, start_seconds, end_seconds):
		_request_in_flight = false
		_editor.set_busy(false)


func _on_extraction_progress(progress: float) -> void:
	if _request_in_flight and is_open():
		_editor.set_progress(progress)


func _on_extraction_completed(artifact: TransientArtifact) -> void:
	if not _request_in_flight:
		return
	_request_in_flight = false
	if is_open():
		_editor.show_artifact(artifact)
	elif extract_service != null:
		extract_service.discard_artifact(artifact)


func _on_extraction_failed(message: String) -> void:
	if not _request_in_flight:
		return
	_request_in_flight = false
	if is_open():
		_editor.show_error(message)
	else:
		error_requested.emit(message)


func _on_save_requested(artifact: TransientArtifact, display_name: String) -> void:
	_start_promotion(artifact, display_name, "save")


func _on_place_requested(artifact: TransientArtifact, display_name: String) -> void:
	_start_promotion(artifact, display_name, "place")


func _start_promotion(artifact: TransientArtifact, display_name: String, purpose: String) -> void:
	if extract_service == null or artifact == null or not _pending_promotion_artifact_id.is_empty():
		return
	_pending_promotion_artifact_id = artifact.artifact_id
	_pending_promotion_purpose = purpose
	_editor.set_busy(true, "extract.status.saving")
	if not extract_service.promote_to_library(artifact, display_name, purpose):
		# A synchronous failure signal may already have cleared the pending state.
		if _pending_promotion_artifact_id == artifact.artifact_id:
			_pending_promotion_artifact_id = ""
			_pending_promotion_purpose = ""
		_editor.set_busy(false)


func _on_promotion_completed(artifact_id: String, resource_id: String, purpose: String) -> void:
	if artifact_id != _pending_promotion_artifact_id:
		return
	var requested_purpose: String = _pending_promotion_purpose
	_pending_promotion_artifact_id = ""
	_pending_promotion_purpose = ""
	if requested_purpose == "place" or purpose == "place":
		place_resource_requested.emit(resource_id)
	info_requested.emit(NotLightL10n.text("extract.feedback.saved"))
	if is_open():
		_editor.close_editor()


func _on_promotion_failed(artifact_id: String, message: String) -> void:
	if artifact_id != _pending_promotion_artifact_id:
		return
	_pending_promotion_artifact_id = ""
	_pending_promotion_purpose = ""
	if is_open():
		_editor.show_error(message)
	else:
		if extract_service != null:
			extract_service.discard_artifact_by_id(artifact_id)
		error_requested.emit(message)


func _on_artifact_discard_requested(artifact: TransientArtifact) -> void:
	if artifact != null and extract_service != null:
		extract_service.discard_artifact(artifact)


func _on_motor_value_requested(target: int) -> void:
	match target:
		VideoExtractEditor.MotorTarget.FRAME_POSITION:
			action_adjust_position()
		VideoExtractEditor.MotorTarget.CLIP_START:
			action_adjust_start()
		VideoExtractEditor.MotorTarget.CLIP_END:
			action_adjust_end()


func _on_motor_value_previewed(value: float) -> void:
	_apply_motor_value(value, false)


func _on_motor_value_committed(value: float) -> void:
	_apply_motor_value(value, true)
	_motor_target = MotorTarget.NONE


func _on_motor_value_cancelled(original_value: float) -> void:
	_apply_motor_value(original_value, true)
	_motor_target = MotorTarget.NONE


func _apply_motor_value(value: float, final_value: bool) -> void:
	if _editor == null:
		return
	match _motor_target:
		MotorTarget.FRAME_POSITION:
			_editor.set_motor_value(VideoExtractEditor.MotorTarget.FRAME_POSITION, value, final_value)
		MotorTarget.CLIP_START:
			_editor.set_motor_value(VideoExtractEditor.MotorTarget.CLIP_START, value, final_value)
		MotorTarget.CLIP_END:
			_editor.set_motor_value(VideoExtractEditor.MotorTarget.CLIP_END, value, final_value)
