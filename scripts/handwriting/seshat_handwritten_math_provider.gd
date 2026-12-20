# SPDX-License-Identifier: GPL-3.0-or-later
class_name SeshatHandwrittenMathProvider
extends HandwrittenMathRecognitionProvider

const CACHE_ROOT: String = "user://notlight/cache/handwritten_seshat"
const TIMEOUT_MSEC: int = 30000
const OUTPUT_LIMIT_BYTES: int = 256 * 1024

var _config: SeshatRuntimeConfig = SeshatRuntimeConfig.new()
var _runner: SidecarProcessRunner = SidecarProcessRunner.new()
var _active_request_id: String = ""
var _started_msec: int = 0
var _input_path: String = ""
var _config_path: String = ""


func _init() -> void:
	_config.load_from_disk()
	var resolved_root: String = SeshatRuntimeLocator.new().resolve(_config)
	if not resolved_root.is_empty() and resolved_root != _config.runtime_root:
		_config.runtime_root = resolved_root
		_config.save_to_disk()


func provider_id() -> StringName:
	return &"handwritten.seshat"


func is_runtime_available() -> bool:
	return _config.is_valid_runtime()


func runtime_root() -> String:
	return _config.runtime_root


func runtime_root_validation_error(path: String) -> StringName:
	return _config.validation_error_key(path)


func set_runtime_root(path: String) -> bool:
	var clean_path: String = SeshatRuntimeConfig.normalize_root(path)
	if not _config.validation_error_key(clean_path).is_empty():
		return false
	var previous_root: String = _config.runtime_root
	_config.runtime_root = clean_path
	if _config.save_to_disk():
		return true
	_config.runtime_root = previous_root
	return false


func begin(request_id: String, expression: InkExpression) -> bool:
	if request_id.is_empty() or expression == null or expression.is_empty() or not is_runtime_available():
		return false
	close()
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CACHE_ROOT)) != OK:
		return false
	var suffix: String = "%s_%d" % [request_id, Time.get_ticks_msec()]
	var bridge: String = SeshatRuntimeConfig.windows_bridge_path()
	_input_path = CACHE_ROOT.path_join("ink_%s.scgink" % suffix)
	_config_path = CACHE_ROOT.path_join("config_%s.txt" % suffix)
	if not bridge.is_empty():
		# The parent owns the transient ASCII-named input, including cancellation cleanup.
		_input_path = _config.runtime_root.path_join(".notlight-ink-%d-%d.scgink" % [OS.get_process_id(), Time.get_ticks_usec()])
		_config_path = ""
	if not _write_text(_input_path, expression.to_scgink()):
		_cleanup_files()
		return false
	var executable: String = _config.executable_path()
	var args: PackedStringArray
	if not bridge.is_empty():
		executable = OS.get_environment("SystemRoot").path_join("System32/WindowsPowerShell/v1.0/powershell.exe")
		args = PackedStringArray(["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File", bridge, "-RuntimeRoot", _config.runtime_root, "-InputPath", ProjectSettings.globalize_path(_input_path)])
	else:
		if not _write_absolute_config(_config.config_path(), _config_path, _config.runtime_root):
			_cleanup_files()
			return false
		args = PackedStringArray(["-c", ProjectSettings.globalize_path(_config_path), "-i", ProjectSettings.globalize_path(_input_path)])
	if not _runner.start(executable, args, TIMEOUT_MSEC, OUTPUT_LIMIT_BYTES):
		_cleanup_files()
		return false
	_active_request_id = request_id
	_started_msec = Time.get_ticks_msec()
	return true


func poll() -> Dictionary:
	if _active_request_id.is_empty():
		return {"finished": false}
	var state: Dictionary = _runner.poll()
	if not bool(state.get("finished", false)):
		return state
	var request_id: String = _active_request_id
	var elapsed: int = Time.get_ticks_msec() - _started_msec
	_active_request_id = ""
	_started_msec = 0
	_cleanup_files()
	if bool(state.get("cancelled", false)):
		return {"finished": true, "cancelled": true, "request_id": request_id}
	if bool(state.get("timed_out", false)):
		return {"finished": true, "request_id": request_id, "error_key": "handwriting.error.timeout"}
	if int(state.get("exit_code", -1)) != 0:
		return {
			"finished": true,
			"request_id": request_id,
			"error_key": "handwriting.error.recognition_failed",
			"diagnostic": _failure_diagnostic(state),
		}
	# Upstream Seshat prints diagnostics before the recognition and documents the
	# last non-empty stdout line as the LaTeX result. Keep that detail inside this
	# provider so the rest of NotLight only receives a typed recognition result.
	var latex: String = _last_nonempty_line(str(state.get("stdout", "")))
	latex = FormulaStore.normalize_source(latex).strip_edges()
	if latex.is_empty():
		return {"finished": true, "request_id": request_id, "error_key": "handwriting.error.empty_result"}
	return {"finished": true, "request_id": request_id, "latex": latex, "elapsed_msec": elapsed}


func cancel() -> void:
	_runner.cancel()


func close() -> void:
	_runner.close()
	_active_request_id = ""
	_started_msec = 0
	_cleanup_files()


func _write_absolute_config(source_path: String, destination_path: String, root: String) -> bool:
	var file: FileAccess = FileAccess.open(source_path, FileAccess.READ)
	if file == null:
		return false
	var source_text: String = file.get_as_text()
	file.close()
	var output: PackedStringArray = PackedStringArray()
	for raw_line: String in source_text.replace("\r", "").split("\n", false):
		output.append(_rewrite_config_line(raw_line, root))
	return _write_text(destination_path, "\n".join(output) + "\n")


func _rewrite_config_line(raw_line: String, root: String) -> String:
	var trimmed: String = raw_line.strip_edges()
	if trimmed.is_empty() or trimmed.begins_with("#"):
		return raw_line
	var marker_index: int = raw_line.find("Config/")
	if marker_index < 0:
		return raw_line
	var path_end: int = marker_index
	while path_end < raw_line.length():
		var character: String = raw_line.substr(path_end, 1)
		if character == " " or character == "\t":
			break
		path_end += 1
	var relative_path: String = raw_line.substr(marker_index, path_end - marker_index)
	var absolute_path: String = root.path_join(relative_path).replace("\\", "/")
	return raw_line.substr(0, marker_index) + absolute_path + raw_line.substr(path_end)


func _write_text(path: String, text: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	var stored: bool = file.store_string(text)
	file.flush()
	var write_error: Error = file.get_error()
	file.close()
	return stored and write_error == OK


func _last_nonempty_line(text: String) -> String:
	var lines: PackedStringArray = text.replace("\r", "").split("\n", false)
	for index: int in range(lines.size() - 1, -1, -1):
		var line: String = lines[index].strip_edges()
		if not line.is_empty():
			return line
	return ""


func _failure_diagnostic(state: Dictionary) -> String:
	var stderr_text: String = str(state.get("stderr", "")).strip_edges()
	if not stderr_text.is_empty():
		return stderr_text
	# Seshat commonly writes useful diagnostics to stdout as well. On failure use
	# the captured text instead of reporting a blank error panel.
	return str(state.get("stdout", "")).strip_edges()


func _cleanup_files() -> void:
	var transient_paths: PackedStringArray = PackedStringArray([_input_path, _config_path])
	for path: String in transient_paths:
		if not path.is_empty() and FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_input_path = ""
	_config_path = ""
