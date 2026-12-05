# SPDX-License-Identifier: GPL-3.0-or-later
class_name VideoExtractService
extends Node

signal extraction_started(mode: int)
signal extraction_progress(progress: float)
signal extraction_completed(artifact: TransientArtifact)
signal extraction_failed(message: String)
signal promotion_completed(artifact_id: String, resource_id: String, purpose: String)
signal promotion_failed(artifact_id: String, message: String)
signal preview_frame_ready(request_id: int, timestamp_seconds: float, image: Image)
signal preview_frame_failed(request_id: int, message: String)

const TEMP_ROOT: String = "user://notlight/transient/video_extract"
const FRAME_TIMEOUT_MSEC: int = 60_000
const CLIP_TIMEOUT_MIN_MSEC: int = 120_000
const CLIP_TIMEOUT_MAX_MSEC: int = 7_200_000
const OUTPUT_CAPTURE_BYTES: int = 128 * 1024
const MIN_CLIP_SECONDS: float = 0.10
const PREVIEW_FRAME_TIMEOUT_MSEC: int = 20_000
const PREVIEW_SUPERSEDE_AFTER_MSEC: int = 110
const PREVIEW_SUPERSEDE_DISTANCE_SECONDS: float = 0.08
const PREVIEW_CACHE_QUANTUM_SECONDS: float = 0.04
const PREVIEW_CACHE_CAPACITY: int = 18
const PREVIEW_CACHE_MAX_DIMENSION: int = 960

enum ExtractMode {
	FRAME,
	CLIP,
}

enum JobPhase {
	NONE,
	EXTRACT,
	VERIFY,
}

var library: AssetLibraryService
var media: VideoMediaService
var _runner: SidecarProcessRunner = SidecarProcessRunner.new()
var _preview_runner: SidecarProcessRunner = SidecarProcessRunner.new()
var _phase: JobPhase = JobPhase.NONE
var _mode: ExtractMode = ExtractMode.FRAME
var _source_asset_id: String = ""
var _source_path: String = ""
var _output_path: String = ""
var _parameters: Dictionary = {}
var _source_metadata: Dictionary = {}
var _clip_duration: float = 0.0
var _clip_pixel_format: String = "yuv420p"
var _clip_timeout_msec: int = CLIP_TIMEOUT_MIN_MSEC
var _progress_buffer: String = ""
var _artifacts: Dictionary = {}
var _promotion_jobs: Dictionary = {}
var _cancel_silently: bool = false
var _preview_active: bool = false
var _preview_request_id: int = 0
var _preview_timestamp: float = 0.0
var _preview_output_path: String = ""
var _preview_pending: Dictionary = {}
var _preview_started_msec: int = 0
var _preview_cache_key: String = ""
var _preview_cache: Dictionary = {}
var _preview_cache_order: PackedStringArray = PackedStringArray()


func _exit_tree() -> void:
	_runner.close()
	_preview_runner.close()
	_cleanup_preview_output()
	var artifact_ids: Array = _artifacts.keys()
	for artifact_id_value: Variant in artifact_ids:
		discard_artifact_by_id(str(artifact_id_value))


func configure(asset_library: AssetLibraryService, video_media: VideoMediaService) -> void:
	if library != null:
		if library.import_job_finished.is_connected(_on_import_job_finished):
			library.import_job_finished.disconnect(_on_import_job_finished)
		if library.import_job_failed.is_connected(_on_import_job_failed):
			library.import_job_failed.disconnect(_on_import_job_failed)
	library = asset_library
	media = video_media
	if library != null:
		if not library.import_job_finished.is_connected(_on_import_job_finished):
			library.import_job_finished.connect(_on_import_job_finished)
		if not library.import_job_failed.is_connected(_on_import_job_failed):
			library.import_job_failed.connect(_on_import_job_failed)
	_ensure_temp_root()


func is_available() -> bool:
	return library != null and media != null and FFmpegTools.is_ffmpeg_available() and FFmpegTools.is_ffprobe_available()


func is_busy() -> bool:
	return _phase != JobPhase.NONE


func extract_frame(asset_id: String, timestamp_seconds: float) -> bool:
	if not _prepare_job(asset_id, ExtractMode.FRAME):
		return false
	var duration: float = maxf(0.0, float(_source_metadata.get("duration", 0.0)))
	var timestamp: float = maxf(0.0, timestamp_seconds)
	if duration > 0.0:
		timestamp = minf(timestamp, maxf(0.0, duration - 0.001))
	_parameters = {"timestamp": timestamp}
	_output_path = _new_output_path("png")
	var arguments: PackedStringArray = PackedStringArray([
		"-hide_banner", "-loglevel", "error",
		"-ss", _format_seconds(timestamp),
		"-i", _native_path(_source_path),
		"-map", "0:v:0",
		"-frames:v", "1",
		"-an", "-sn", "-dn",
		"-y", _native_path(_output_path),
	])
	return _start_extract(arguments, FRAME_TIMEOUT_MSEC)


func extract_clip(asset_id: String, start_seconds: float, end_seconds: float) -> bool:
	if end_seconds - start_seconds < MIN_CLIP_SECONDS:
		extraction_failed.emit(NotLightL10n.text("extract.error.range"))
		return false
	if not _prepare_job(asset_id, ExtractMode.CLIP):
		return false
	var source_duration: float = maxf(0.0, float(_source_metadata.get("duration", 0.0)))
	var start_value: float = maxf(0.0, start_seconds)
	var end_value: float = end_seconds
	if source_duration > 0.0:
		start_value = minf(start_value, maxf(0.0, source_duration - MIN_CLIP_SECONDS))
		end_value = minf(end_value, source_duration)
	if end_value - start_value < MIN_CLIP_SECONDS:
		_reset_job()
		extraction_failed.emit(NotLightL10n.text("extract.error.range"))
		return false
	_clip_duration = end_value - start_value
	_parameters = {"start": start_value, "end": end_value, "duration": _clip_duration}
	_output_path = _new_output_path("mp4")
	_clip_pixel_format = _preferred_clip_pixel_format()
	_clip_timeout_msec = clampi(int(60_000.0 + _clip_duration * 10_000.0), CLIP_TIMEOUT_MIN_MSEC, CLIP_TIMEOUT_MAX_MSEC)
	return _start_extract(_build_clip_arguments(start_value, _clip_duration, _clip_pixel_format), _clip_timeout_msec)


func request_preview_frame(asset_id: String, timestamp_seconds: float, request_id: int) -> bool:
	if not is_available() or request_id <= 0:
		return false
	var clean_id: String = asset_id.strip_edges()
	var record: Dictionary = library.get_asset(clean_id)
	if clean_id.is_empty() or record.is_empty() or int(record.get("kind", AssetKinds.OTHER)) != AssetKinds.VIDEO:
		return false
	var source_path: String = media.resolve_playback_path(clean_id, VideoMediaService.VARIANT_ORIGINAL)
	if source_path.is_empty() or not FileAccess.file_exists(source_path):
		return false
	var metadata: Dictionary = media.get_cached_metadata(clean_id)
	var duration: float = maxf(0.0, float(metadata.get("duration", 0.0)))
	var timestamp: float = maxf(0.0, timestamp_seconds)
	if duration > 0.0:
		timestamp = minf(timestamp, maxf(0.0, duration - 0.001))
	# A 50 ms preview quantum is below normal human scrubbing precision while making
	# nearby back-and-forth motion reusable. Exact Frame extraction remains untouched:
	# this cache exists only for the transient editor preview surface.
	timestamp = snappedf(timestamp, PREVIEW_CACHE_QUANTUM_SECONDS)
	if duration > 0.0:
		timestamp = minf(timestamp, maxf(0.0, duration - 0.001))
	var cache_key: String = _preview_key(clean_id, timestamp)
	var cached_value: Variant = _preview_cache.get(cache_key)
	if cached_value is Image:
		_touch_preview_cache_key(cache_key)
		preview_frame_ready.emit(request_id, timestamp, cached_value as Image)
		return true
	var request: Dictionary = {
		"asset_id": clean_id,
		"source_path": source_path,
		"timestamp": timestamp,
		"request_id": request_id,
		"cache_key": cache_key,
	}
	if _preview_active:
		# Coalesce rapid scrub events, but do not let a slow stale frame monopolize the
		# preview lane. Normal FFmpeg frame probes are allowed to finish; after a bounded
		# age a materially newer timestamp supersedes the old process. The workspace
		# throttles dispatches, so this stays bounded instead of spawning per mouse event.
		_preview_pending = request
		var preview_age_msec: int = Time.get_ticks_msec() - _preview_started_msec
		if preview_age_msec >= PREVIEW_SUPERSEDE_AFTER_MSEC and absf(timestamp - _preview_timestamp) >= PREVIEW_SUPERSEDE_DISTANCE_SECONDS:
			_preview_runner.cancel()
		set_process(true)
		return true
	return _start_preview_request(request)


func cancel_preview_requests() -> void:
	_preview_pending = {}
	if _preview_active:
		_preview_runner.cancel()
	else:
		_cleanup_preview_output()


func _start_preview_request(request: Dictionary) -> bool:
	var source_path: String = str(request.get("source_path", ""))
	var request_id: int = int(request.get("request_id", 0))
	var timestamp: float = float(request.get("timestamp", 0.0))
	var cache_key: String = str(request.get("cache_key", ""))
	if source_path.is_empty() or request_id <= 0:
		return false
	_cleanup_preview_output()
	_preview_output_path = _new_preview_output_path(request_id)
	var preview_filter: String = "scale='min(%d,iw)':'min(%d,ih)':force_original_aspect_ratio=decrease" % [PREVIEW_CACHE_MAX_DIMENSION, PREVIEW_CACHE_MAX_DIMENSION]
	var arguments: PackedStringArray = PackedStringArray([
		"-hide_banner", "-loglevel", "error",
		"-ss", _format_seconds(timestamp),
		"-i", _native_path(source_path),
		"-map", "0:v:0",
		"-frames:v", "1",
		"-vf", preview_filter,
		"-q:v", "5",
		"-an", "-sn", "-dn",
		"-y", _native_path(_preview_output_path),
	])
	if not _preview_runner.start(FFmpegTools.ffmpeg_path(), arguments, PREVIEW_FRAME_TIMEOUT_MSEC, OUTPUT_CAPTURE_BYTES):
		_cleanup_preview_output()
		return false
	_preview_active = true
	_preview_request_id = request_id
	_preview_timestamp = timestamp
	_preview_cache_key = cache_key
	_preview_started_msec = Time.get_ticks_msec()
	set_process(true)
	return true


func _poll_preview() -> void:
	if not _preview_active:
		return
	var result: Dictionary = _preview_runner.poll()
	if not bool(result.get("finished", false)):
		return
	var request_id: int = _preview_request_id
	var timestamp: float = _preview_timestamp
	var cancelled: bool = bool(result.get("cancelled", false))
	var success: bool = not cancelled and not bool(result.get("timed_out", false)) and int(result.get("exit_code", -1)) == 0
	var image: Image = null
	if success and FileAccess.file_exists(_preview_output_path):
		var loaded: Image = Image.new()
		if loaded.load(_preview_output_path) == OK and not loaded.is_empty():
			_resize_preview_image(loaded)
			image = loaded
			if not _preview_cache_key.is_empty():
				_store_preview_cache(_preview_cache_key, loaded)
	_preview_runner.close()
	_preview_active = false
	_cleanup_preview_output()
	_preview_request_id = 0
	_preview_timestamp = 0.0
	_preview_cache_key = ""
	_preview_started_msec = 0
	if image != null:
		preview_frame_ready.emit(request_id, timestamp, image)
	elif not cancelled:
		var detail: String = str(result.get("stderr", "")).strip_edges()
		preview_frame_failed.emit(request_id, detail)
	if not _preview_pending.is_empty():
		var next_request: Dictionary = _preview_pending
		_preview_pending = {}
		_start_preview_request(next_request)


func _preview_key(asset_id: String, timestamp_seconds: float) -> String:
	return "%s@%.2f" % [asset_id, timestamp_seconds]


func _touch_preview_cache_key(cache_key: String) -> void:
	var existing_index: int = _preview_cache_order.find(cache_key)
	if existing_index >= 0:
		_preview_cache_order.remove_at(existing_index)
	_preview_cache_order.append(cache_key)


func _store_preview_cache(cache_key: String, image: Image) -> void:
	if cache_key.is_empty() or image == null or image.is_empty():
		return
	_preview_cache[cache_key] = image
	_touch_preview_cache_key(cache_key)
	while _preview_cache_order.size() > PREVIEW_CACHE_CAPACITY:
		var oldest_key: String = _preview_cache_order[0]
		_preview_cache_order.remove_at(0)
		_preview_cache.erase(oldest_key)


func _resize_preview_image(image: Image) -> void:
	if image == null or image.is_empty():
		return
	var width: int = image.get_width()
	var height: int = image.get_height()
	var longest_edge: int = maxi(width, height)
	if longest_edge <= PREVIEW_CACHE_MAX_DIMENSION:
		return
	var factor: float = float(PREVIEW_CACHE_MAX_DIMENSION) / float(longest_edge)
	var preview_width: int = maxi(1, int(round(float(width) * factor)))
	var preview_height: int = maxi(1, int(round(float(height) * factor)))
	image.resize(preview_width, preview_height, Image.INTERPOLATE_BILINEAR)


func _cleanup_preview_output() -> void:
	if not _preview_output_path.is_empty() and FileAccess.file_exists(_preview_output_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_preview_output_path))
	_preview_output_path = ""


func _new_preview_output_path(request_id: int) -> String:
	_ensure_temp_root()
	return TEMP_ROOT.path_join("preview_%d_%d.jpg" % [request_id, Time.get_ticks_usec()])


func cancel_active(silent: bool = false) -> void:
	if _phase == JobPhase.NONE:
		return
	_cancel_silently = silent
	_runner.cancel()


func discard_artifact_by_id(artifact_id: String) -> bool:
	var artifact: TransientArtifact = _artifacts.get(artifact_id) as TransientArtifact
	return discard_artifact(artifact) if artifact != null else false


func discard_artifact(artifact: TransientArtifact) -> bool:
	if artifact == null:
		return false
	var artifact_id: String = artifact.artifact_id
	var path: String = artifact.file_path
	_artifacts.erase(artifact_id)
	if not path.is_empty() and FileAccess.file_exists(path):
		return DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK
	return true


func promote_to_library(artifact: TransientArtifact, display_name: String, purpose: String = "save") -> bool:
	if artifact == null or not artifact.is_valid() or library == null or not library.is_available():
		return false
	var jobs: PackedStringArray = library.import_files(PackedStringArray([artifact.file_path]))
	if jobs.is_empty():
		promotion_failed.emit(artifact.artifact_id, library.get_last_error())
		return false
	var job_id: String = jobs[0]
	_promotion_jobs[job_id] = {
		"artifact_id": artifact.artifact_id,
		"display_name": display_name.strip_edges(),
		"purpose": purpose,
	}
	return true


func _process(_delta: float) -> void:
	if _phase != JobPhase.NONE:
		_poll_extract_job()
	if _preview_active:
		_poll_preview()
	if _phase == JobPhase.NONE and not _preview_active and _preview_pending.is_empty():
		set_process(false)


func _poll_extract_job() -> void:
	var result: Dictionary = _runner.poll()
	if _phase == JobPhase.EXTRACT and _mode == ExtractMode.CLIP:
		_collect_progress()
	if not bool(result.get("finished", false)):
		return
	if bool(result.get("cancelled", false)):
		_fail_active(NotLightL10n.text("extract.error.cancelled"), not _cancel_silently)
		return
	if bool(result.get("timed_out", false)):
		_fail_active(NotLightL10n.text("extract.error.timeout"))
		return
	if int(result.get("exit_code", -1)) != 0:
		var detail: String = str(result.get("stderr", "")).strip_edges()
		if _phase == JobPhase.EXTRACT and _mode == ExtractMode.CLIP and _should_retry_clip_geometry(detail):
			_retry_clip_with_exact_geometry()
			return
		_fail_active(NotLightL10n.text("extract.error.ffmpeg", {"detail": detail if not detail.is_empty() else str(result.get("exit_code", -1))}))
		return
	if _phase == JobPhase.EXTRACT:
		if not FileAccess.file_exists(_output_path) or _file_size(_output_path) <= 0:
			_fail_active(NotLightL10n.text("extract.error.output"))
			return
		_start_verification()
		return
	_finish_verified(str(result.get("stdout", "")))


func _prepare_job(asset_id: String, mode: ExtractMode) -> bool:
	if is_busy():
		extraction_failed.emit(NotLightL10n.text("extract.error.busy"))
		return false
	if not is_available():
		extraction_failed.emit(NotLightL10n.text("extract.error.unavailable"))
		return false
	var clean_id: String = asset_id.strip_edges()
	var record: Dictionary = library.get_asset(clean_id)
	if clean_id.is_empty() or record.is_empty() or int(record.get("kind", AssetKinds.OTHER)) != AssetKinds.VIDEO:
		extraction_failed.emit(NotLightL10n.text("extract.error.source"))
		return false
	_source_path = media.resolve_playback_path(clean_id, VideoMediaService.VARIANT_ORIGINAL)
	if _source_path.is_empty() or not FileAccess.file_exists(_source_path):
		extraction_failed.emit(NotLightL10n.text("extract.error.source"))
		return false
	_source_asset_id = clean_id
	# Extraction itself must stay fully sidecar-driven. A cold metadata cache is
	# acceptable here: ffprobe verification fills output dimensions afterwards,
	# while callers that already display the video normally have cached metadata.
	_source_metadata = media.get_cached_metadata(clean_id)
	_mode = mode
	_clip_duration = 0.0
	_clip_pixel_format = "yuv420p"
	_clip_timeout_msec = CLIP_TIMEOUT_MIN_MSEC
	_progress_buffer = ""
	return true


func _build_clip_arguments(start_seconds: float, duration_seconds: float, pixel_format: String) -> PackedStringArray:
	return PackedStringArray([
		"-hide_banner", "-loglevel", "error",
		"-ss", _format_seconds(start_seconds),
		"-i", _native_path(_source_path),
		"-t", _format_seconds(duration_seconds),
		"-map", "0:v:0",
		"-map", "0:a?",
		"-sn", "-dn",
		"-c:v", "libx264",
		"-preset", "fast",
		"-crf", "18",
		"-pix_fmt", pixel_format,
		"-c:a", "aac",
		"-b:a", "192k",
		"-movflags", "+faststart",
		"-progress", "pipe:1",
		"-nostats",
		"-y", _native_path(_output_path),
	])


func _preferred_clip_pixel_format() -> String:
	var width: int = int(_source_metadata.get("width", 0))
	var height: int = int(_source_metadata.get("height", 0))
	if (width > 0 and width % 2 != 0) or (height > 0 and height % 2 != 0):
		return "yuv444p"
	return "yuv420p"


func _should_retry_clip_geometry(stderr_text: String) -> bool:
	if _clip_pixel_format != "yuv420p":
		return false
	var detail: String = stderr_text.to_lower()
	return detail.contains("not divisible by 2") or detail.contains("width not divisible") or detail.contains("height not divisible")


func _retry_clip_with_exact_geometry() -> void:
	_runner.close()
	if not _output_path.is_empty() and FileAccess.file_exists(_output_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_output_path))
	_clip_pixel_format = "yuv444p"
	_progress_buffer = ""
	var start_seconds: float = float(_parameters.get("start", 0.0))
	if not _runner.start(FFmpegTools.ffmpeg_path(), _build_clip_arguments(start_seconds, _clip_duration, _clip_pixel_format), _clip_timeout_msec, OUTPUT_CAPTURE_BYTES):
		_fail_active(NotLightL10n.text("extract.error.launch"))
		return
	_phase = JobPhase.EXTRACT
	set_process(true)
	extraction_progress.emit(0.0)


func _start_extract(arguments: PackedStringArray, timeout_msec: int) -> bool:
	if not _runner.start(FFmpegTools.ffmpeg_path(), arguments, timeout_msec, OUTPUT_CAPTURE_BYTES):
		_fail_active(NotLightL10n.text("extract.error.launch"))
		return false
	_phase = JobPhase.EXTRACT
	set_process(true)
	extraction_started.emit(int(_mode))
	extraction_progress.emit(0.0)
	return true


func _start_verification() -> void:
	_runner.close()
	if not _runner.start(FFmpegTools.ffprobe_path(), FFmpegTools.probe_arguments(_output_path), 20_000, OUTPUT_CAPTURE_BYTES):
		_fail_active(NotLightL10n.text("extract.error.verify"))
		return
	_phase = JobPhase.VERIFY


func _finish_verified(probe_output: String) -> void:
	var verification: Dictionary = FFmpegTools.parse_probe_output(probe_output)
	if not bool(verification.get("ok", false)):
		_fail_active(str(verification.get("error", NotLightL10n.text("extract.error.verify"))))
		return
	var artifact: TransientArtifact = TransientArtifact.new()
	artifact.artifact_id = _make_artifact_id()
	artifact.kind = AssetKinds.IMAGE if _mode == ExtractMode.FRAME else AssetKinds.VIDEO
	artifact.file_path = _output_path
	artifact.source_resource_ids = PackedStringArray([_source_asset_id])
	artifact.operation_id = &"video.extract.frame" if _mode == ExtractMode.FRAME else &"video.extract.clip"
	artifact.parameters = _parameters.duplicate(true)
	artifact.tool_id = "ffmpeg"
	artifact.created_unix = int(Time.get_unix_time_from_system())
	artifact.metadata = verification.duplicate(true)
	artifact.metadata["source_width"] = int(_source_metadata.get("width", 0))
	artifact.metadata["source_height"] = int(_source_metadata.get("height", 0))
	artifact.metadata["byte_size"] = _file_size(_output_path)
	_artifacts[artifact.artifact_id] = artifact
	_reset_job(false)
	extraction_progress.emit(1.0)
	extraction_completed.emit(artifact)


func _collect_progress() -> void:
	var chunk: String = _runner.take_stdout_text()
	if chunk.is_empty():
		return
	_progress_buffer += chunk
	var lines: PackedStringArray = _progress_buffer.split("\n")
	_progress_buffer = lines[lines.size() - 1] if not _progress_buffer.ends_with("\n") else ""
	var line_count: int = lines.size() - (1 if not _progress_buffer.is_empty() else 0)
	for index: int in range(line_count):
		var line: String = lines[index].strip_edges()
		if line.begins_with("out_time_us=") and _clip_duration > 0.0:
			var out_us: float = float(line.trim_prefix("out_time_us="))
			extraction_progress.emit(clampf((out_us / 1_000_000.0) / _clip_duration, 0.0, 0.98))


func _fail_active(message: String, emit_failure: bool = true) -> void:
	var path: String = _output_path
	_reset_job()
	if not path.is_empty() and FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if emit_failure:
		extraction_failed.emit(message)


func _reset_job(close_runner: bool = true) -> void:
	if close_runner:
		_runner.close()
	_phase = JobPhase.NONE
	_source_asset_id = ""
	_source_path = ""
	_output_path = ""
	_parameters = {}
	_source_metadata = {}
	_clip_duration = 0.0
	_clip_pixel_format = "yuv420p"
	_clip_timeout_msec = CLIP_TIMEOUT_MIN_MSEC
	_progress_buffer = ""
	_cancel_silently = false
	set_process(false)


func _on_import_job_finished(job_id: String, asset_id: String, duplicate: bool) -> void:
	if not _promotion_jobs.has(job_id):
		return
	var state: Dictionary = _promotion_jobs[job_id] as Dictionary
	_promotion_jobs.erase(job_id)
	var artifact_id: String = str(state.get("artifact_id", ""))
	var artifact: TransientArtifact = _artifacts.get(artifact_id) as TransientArtifact
	if artifact != null:
		var record: Dictionary = library.get_asset(asset_id)
		var metadata: Dictionary = (record.get("metadata", {}) as Dictionary).duplicate(true)
		var provenance_entries: Array = metadata.get("provenance", []) as Array
		provenance_entries = provenance_entries.duplicate(true)
		provenance_entries.append(artifact.provenance_manifest())
		metadata["provenance"] = provenance_entries
		library.update_asset_metadata(asset_id, metadata)
		var display_name: String = str(state.get("display_name", "")).strip_edges()
		if not duplicate and not display_name.is_empty():
			library.rename_asset(asset_id, display_name)
		discard_artifact(artifact)
	promotion_completed.emit(artifact_id, asset_id, str(state.get("purpose", "save")))


func _on_import_job_failed(job_id: String, _source_path_value: String, message: String) -> void:
	if not _promotion_jobs.has(job_id):
		return
	var state: Dictionary = _promotion_jobs[job_id] as Dictionary
	_promotion_jobs.erase(job_id)
	promotion_failed.emit(str(state.get("artifact_id", "")), message)


func _ensure_temp_root() -> bool:
	var absolute: String = ProjectSettings.globalize_path(TEMP_ROOT)
	if DirAccess.dir_exists_absolute(absolute):
		return true
	return DirAccess.make_dir_recursive_absolute(absolute) == OK


func _new_output_path(extension: String) -> String:
	_ensure_temp_root()
	return TEMP_ROOT.path_join("%s.%s" % [_make_artifact_id(), extension])


func _make_artifact_id() -> String:
	return "%d_%d" % [Time.get_ticks_usec(), int(Time.get_unix_time_from_system() * 1000.0)]


func _format_seconds(value: float) -> String:
	return "%.6f" % maxf(0.0, value)


func _native_path(path: String) -> String:
	if path.begins_with("user://") or path.begins_with("res://"):
		return ProjectSettings.globalize_path(path)
	return path


func _file_size(path: String) -> int:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return 0
	var size_bytes: int = file.get_length()
	file.close()
	return size_bytes
