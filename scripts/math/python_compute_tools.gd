# SPDX-License-Identifier: GPL-3.0-or-later
class_name PythonComputeTools
extends RefCounted

const PROVIDER_ID: String = "sympy"
const PYTHON_VERSION: String = "3.13.15"
const SYMPY_VERSION: String = "1.14.0"
const MPMATH_VERSION: String = "1.3.0"
const PROTOCOL_VERSION: int = 1
const SIDECAR_BUILD_ID: String = "v40_51-odd-root-arithmetic-wire"
const ROOT_WIRE_ENCODING: String = "v1-sqrt-arithmetic-indexed-root"
const RUNTIME_CONTRACT: String = "notlight-python-compute-v1"
const READY_MARKER_FILE: String = ".NOTLIGHT_COMPUTE_RUNTIME_READY.json"
const READY_MARKER_SCHEMA: String = "notlight.python-compute-runtime-ready"
const READY_MARKER_VERSION: int = 1
const WINDOWS_RELATIVE_ROOT: String = "tools/python_compute/windows"
const SIDECAR_RELATIVE_PATH: String = "tools/python_compute/sidecar/notlight_math_compute_sidecar.py"
const WINDOWS_LOCAL_PYTHON_RELATIVE_PATH: String = WINDOWS_RELATIVE_ROOT + "/python/python.exe"


static func python_path() -> String:
	# Intentionally no PATH/system-Python fallback. The computation capability is
	# reproducible only when its own pinned runtime is present.
	for root: String in _runtime_roots():
		var candidate: String = root.path_join("python").path_join("python.exe")
		if FileAccess.file_exists(candidate):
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
	return not python_path().is_empty() and not sidecar_path().is_empty() and runtime_ready()


static func runtime_ready() -> bool:
	for root: String in _runtime_roots():
		if _ready_marker_valid(root.path_join(READY_MARKER_FILE)):
			return true
	return false


static func missing_component_key() -> String:
	if python_path().is_empty():
		return "formula.compute.error.runtime_missing"
	if sidecar_path().is_empty():
		return "formula.compute.error.sidecar_missing"
	if not runtime_ready():
		return "formula.compute.error.runtime_unverified"
	return ""


static func serve_arguments() -> PackedStringArray:
	var sidecar: String = sidecar_path()
	if sidecar.is_empty():
		return PackedStringArray()
	return PackedStringArray([
		"-E",
		"-s",
		sidecar,
		"--serve",
		"--protocol-version", str(PROTOCOL_VERSION),
	])


static func provider_signature() -> Dictionary:
	return {
		"provider_id": PROVIDER_ID,
		"runtime_contract": RUNTIME_CONTRACT,
		"python": PYTHON_VERSION,
		"sympy": SYMPY_VERSION,
		"mpmath": MPMATH_VERSION,
		"protocol_version": PROTOCOL_VERSION,
		"sidecar_build": SIDECAR_BUILD_ID,
		"root_wire": ROOT_WIRE_ENCODING,
		"math_contract_version": MathContractV1.VERSION,
	}


static func runtime_signature_compatible(runtime: Dictionary) -> bool:
	# Runtime compatibility is a semantic protocol contract, not a build-string
	# equality check. Older compatible sidecars from the same protocol generation
	# may omit diagnostic build fields; they remain safe when the pinned provider
	# and dependency versions match. This prevents a harmless packaging/cache drift
	# from disabling every computation action.
	return (
		not runtime.is_empty()
		and str(runtime.get("provider", "")) == PROVIDER_ID
		and int(runtime.get("protocol_version", -1)) == PROTOCOL_VERSION
		and str(runtime.get("python", "")) == PYTHON_VERSION
		and str(runtime.get("sympy", "")) == SYMPY_VERSION
		and str(runtime.get("mpmath", "")) == MPMATH_VERSION
	)


static func runtime_build_is_current(runtime: Dictionary) -> bool:
	return (
		str(runtime.get("sidecar_build", "")) == SIDECAR_BUILD_ID
		and str(runtime.get("root_wire", "")) == ROOT_WIRE_ENCODING
	)


static func _runtime_roots() -> PackedStringArray:
	var roots: PackedStringArray = PackedStringArray()
	var project_root: String = ProjectSettings.globalize_path("res://" + WINDOWS_RELATIVE_ROOT)
	if not project_root.is_empty():
		roots.append(project_root)
	var app_root: String = OS.get_executable_path().get_base_dir().path_join(WINDOWS_RELATIVE_ROOT)
	if not app_root.is_empty() and not roots.has(app_root):
		roots.append(app_root)
	return roots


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
		and str(marker.get("backend", "")) == PROVIDER_ID
		and str(marker.get("python", "")) == PYTHON_VERSION
		and str(marker.get("sympy", "")) == SYMPY_VERSION
		and str(marker.get("mpmath", "")) == MPMATH_VERSION
		and int(marker.get("protocol_version", -1)) == PROTOCOL_VERSION
		and int(marker.get("math_contract_version", -1)) == MathContractV1.VERSION
		and str(marker.get("network", "")) == "blocked"
		and str(marker.get("isolation", "")) == "embeddable-no-site-no-system-python"
		and not str(marker.get("smoke", "")).strip_edges().is_empty()
	)
