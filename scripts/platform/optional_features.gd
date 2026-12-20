# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightOptionalFeatures
extends Node

signal changed
const IDS: Array[String] = ["ocr", "seshat"]
var _pids: Dictionary = {}
var _elapsed: float = 0.0
var _was_busy: Dictionary = {}

# The autoload name is a project-level registration, not a compile-time
# dependency. CLI SceneTree scripts can compile before autoload globals exist.
static func runtime() -> NotLightOptionalFeatures:
	if OS.get_thread_caller_id() != OS.get_main_thread_id():
		return null
	var loop: MainLoop = Engine.get_main_loop()
	if not loop is SceneTree or (loop as SceneTree).root == null:
		return null
	return (loop as SceneTree).root.get_node_or_null("OptionalFeatures") as NotLightOptionalFeatures


func _ready() -> void:
	set_process(OS.has_feature("windows"))

func root_path() -> String:
	return ProjectSettings.globalize_path("res://").simplify_path() if OS.has_feature("editor") else OS.get_executable_path().get_base_dir()

func job_path(id: String, suffix: String) -> String:
	return root_path().path_join("tools/optional_jobs/" + id + suffix)

func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path).strip_edges() if FileAccess.file_exists(path) else ""

func busy(id: String) -> bool:
	var pid: int = int(_pids.get(id, -1))
	if pid > 0 and OS.is_process_running(pid): return true
	if _read(job_path(id,".status")).begins_with("running:"):
		var saved: int = _read(job_path(id,".pid")).to_int()
		return saved > 0 and OS.is_process_running(saved)
	return false

func status(id: String) -> String:
	if busy(id): return "running"
	var value: String = _read(job_path(id,".status"))
	return "failed" if value.begins_with("running:") else value

func log_tail(id: String) -> String:
	var f: FileAccess = FileAccess.open(job_path(id,".log"),FileAccess.READ)
	if f == null: return ""
	f.seek(maxi(0,f.get_length()-4096))
	var tail: String = f.get_buffer(mini(4096,f.get_length())).get_string_from_utf8().strip_edges()
	var lines: PackedStringArray = tail.split("\n",false)
	return lines[-1].strip_edges().left(230) if not lines.is_empty() else ""

func local_files(id: String) -> bool:
	var base: String = root_path()
	if id == "ocr":
		var folder: String = base.path_join("tools/paddle_formula/windows")
		for name: String in ["python","model","cache"]:
			if DirAccess.dir_exists_absolute(folder.path_join(name)): return true
		return FileAccess.file_exists(folder.path_join(PaddleFormulaTools.READY_MARKER_FILE))
	return DirAccess.dir_exists_absolute(base.path_join("tools/runtimes/seshat"))

func _service(id: String) -> Node:
	return get_tree().get_first_node_in_group("optional_"+id)

func available(id: String) -> bool:
	if busy(id): return false
	if id == "ocr": return PaddleFormulaTools.candidate_available()
	var service: Node = _service(id)
	if service != null: return bool(service.call("is_runtime_available"))
	return false

func start(id: String, operation: String) -> bool:
	if not OS.has_feature("windows") or not IDS.has(id) or operation not in ["install","remove"] or busy(id): return false
	var service: Node = _service(id)
	if service != null and not bool(service.call("prepare_optional_change")): return false
	var script: String = root_path().path_join("tools/optional_features_windows.ps1")
	var powershell: String = OS.get_environment("SystemRoot").path_join("System32/WindowsPowerShell/v1.0/powershell.exe")
	if not FileAccess.file_exists(script) or not FileAccess.file_exists(powershell): return false
	var pid: int = OS.create_process(powershell,PackedStringArray(["-NoProfile","-NonInteractive","-ExecutionPolicy","Bypass","-File",script,"-Tool",id,"-Operation",operation]),false)
	if pid <= 0: return false
	_pids[id] = pid
	changed.emit()
	return true

func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed < 0.5: return
	_elapsed = 0.0
	for id: String in IDS:
		var running: bool = busy(id)
		if (_pids.has(id) or bool(_was_busy.get(id,false))) and not running:
			_pids.erase(id)
			var service: Node = _service(id)
			if service != null: service.call("refresh_optional_runtime")
		_was_busy[id] = running
	changed.emit()
