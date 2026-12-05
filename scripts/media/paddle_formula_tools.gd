# SPDX-License-Identifier: GPL-3.0-or-later
class_name PaddleFormulaTools
extends RefCounted

const PROVIDER_ID: String = "paddle_formula"
const PYTHON_VERSION: String = "3.10.11"
const PADDLEPADDLE_VERSION: String = "3.0.0"
const PADDLEX_VERSION: String = "3.0.3"
const RUNTIME_CONTRACT: String = "paddlex-direct-formula-v6-stabilized-loopback"
const MODEL_NAME: String = "PP-FormulaNet_plus-S"
const MODEL_REVISION: String = "3d46f557e3a1752f4bf81202395af3b5ecfadfd2"
const MODEL_WEIGHTS_SHA256: String = "e464f94412feaa98f8791eacc84684f887b3569e30e80c52b8112e9cf7d4069b"
const PROTOCOL_VERSION: int = 2
const PREPROCESS_VERSION: String = "notlight-clipboard-png-v3-stabilized"
const READY_MARKER_FILE: String = ".NOTLIGHT_RUNTIME_READY.json"
const READY_MARKER_SCHEMA: String = "notlight.paddle-formula-runtime-ready"
const READY_MARKER_VERSION: int = 5

const WINDOWS_RELATIVE_ROOT: String = "tools/paddle_formula/windows"
const SIDECAR_RELATIVE_PATH: String = "tools/paddle_formula/sidecar/notlight_formula_ocr_sidecar.py"
const MODEL_RELATIVE_PATH: String = WINDOWS_RELATIVE_ROOT + "/model/" + MODEL_NAME
const WINDOWS_LOCAL_PYTHON_RELATIVE_PATH: String = WINDOWS_RELATIVE_ROOT + "/python/tools/python.exe"
const REQUIRED_MODEL_FILES: PackedStringArray = [
	"config.json",
	"inference.json",
	"inference.pdiparams",
	"inference.yml",
]


static func python_path() -> String:
	var override: String = OS.get_environment("NOTLIGHT_PADDLE_FORMULA_PYTHON").strip_edges()
	if not override.is_empty() and FileAccess.file_exists(override):
		return override
	for root: String in _runtime_roots():
		var candidate: String = root.path_join("python").path_join("tools").path_join("python.exe")
		if FileAccess.file_exists(candidate):
			return candidate
	return ""


static func model_path() -> String:
	var override: String = OS.get_environment("NOTLIGHT_PADDLE_FORMULA_MODEL").strip_edges()
	if _model_directory_valid(override):
		return override
	for root: String in _runtime_roots():
		var candidate: String = root.path_join("model").path_join(MODEL_NAME)
		if _model_directory_valid(candidate):
			return candidate
	return ""


static func sidecar_path() -> String:
	var project_candidate: String = ProjectSettings.globalize_path("res://" + SIDECAR_RELATIVE_PATH)
	if FileAccess.file_exists(project_candidate):
		return project_candidate
	var exported_candidate: String = OS.get_executable_path().get_base_dir().path_join(SIDECAR_RELATIVE_PATH)
	if FileAccess.file_exists(exported_candidate):
		return exported_candidate
	return ""


static func candidate_available() -> bool:
	return not python_path().is_empty() and not model_path().is_empty() and not sidecar_path().is_empty() and runtime_ready()


static func runtime_ready() -> bool:
	for root: String in _runtime_roots():
		if _ready_marker_valid(root.path_join(READY_MARKER_FILE)):
			return true
	return false


static func missing_component_key() -> String:
	if python_path().is_empty():
		return "formula.ocr.backend.python_missing"
	if model_path().is_empty():
		return "formula.ocr.backend.model_missing"
	if sidecar_path().is_empty():
		return "formula.ocr.backend.sidecar_missing"
	if not runtime_ready():
		return "formula.ocr.backend.runtime_unverified"
	return ""


static func serve_arguments() -> PackedStringArray:
	var sidecar: String = sidecar_path()
	var model: String = model_path()
	if sidecar.is_empty() or model.is_empty():
		return PackedStringArray()
	return PackedStringArray([
		"-E",
		"-s",
		sidecar,
		"--serve",
		"--model-dir", model,
		"--model-name", MODEL_NAME,
		"--expected-paddle", PADDLEPADDLE_VERSION,
		"--expected-paddlex", PADDLEX_VERSION,
		"--weights-sha256", MODEL_WEIGHTS_SHA256,
		"--protocol-version", str(PROTOCOL_VERSION),
	])


static func _runtime_roots() -> PackedStringArray:
	var roots: PackedStringArray = PackedStringArray()
	var project_root: String = ProjectSettings.globalize_path("res://" + WINDOWS_RELATIVE_ROOT)
	if not project_root.is_empty():
		roots.append(project_root)
	var app_root: String = OS.get_executable_path().get_base_dir().path_join(WINDOWS_RELATIVE_ROOT)
	if not app_root.is_empty() and not roots.has(app_root):
		roots.append(app_root)
	return roots


static func _model_directory_valid(directory_path: String) -> bool:
	if directory_path.is_empty() or not DirAccess.dir_exists_absolute(directory_path):
		return false
	for file_name: String in REQUIRED_MODEL_FILES:
		if not FileAccess.file_exists(directory_path.path_join(file_name)):
			return false
	return true


static func _ready_marker_valid(marker_path: String) -> bool:
	if not FileAccess.file_exists(marker_path):
		return false
	var file: FileAccess = FileAccess.open(marker_path, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is not Dictionary:
		return false
	var marker: Dictionary = parsed as Dictionary
	return (
		str(marker.get("schema", "")) == READY_MARKER_SCHEMA
		and int(marker.get("version", -1)) == READY_MARKER_VERSION
		and str(marker.get("backend", "")) == "paddlex-direct-formula-predictor"
		and str(marker.get("python", "")) == PYTHON_VERSION
		and str(marker.get("paddlepaddle", "")) == PADDLEPADDLE_VERSION
		and str(marker.get("paddlex", "")) == PADDLEX_VERSION
		and str(marker.get("model", "")) == MODEL_NAME
		and str(marker.get("weights_sha256", "")).to_lower() == MODEL_WEIGHTS_SHA256
		and str(marker.get("network", "")) == "blocked"
		and not str(marker.get("smoke_formula", "")).strip_edges().is_empty()
	)
