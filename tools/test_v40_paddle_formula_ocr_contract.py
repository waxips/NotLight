from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def test_formula_ocr_has_provider_neutral_service_boundary() -> None:
    service = read("scripts/recognition/formula_recognition_service.gd")
    provider = read("scripts/recognition/formula_recognition_provider.gd")
    paddle = read("scripts/recognition/paddle_formula_recognition_provider.gd")
    assert "class_name FormulaRecognitionService" in service
    assert "var _provider: FormulaRecognitionProvider" in service
    assert "class_name FormulaRecognitionProvider" in provider
    assert "class_name PaddleFormulaRecognitionProvider" in paddle
    assert "extends FormulaRecognitionProvider" in paddle


def test_clipboard_ocr_is_memory_only_and_does_not_import_resource() -> None:
    board = read("scripts/ui/board_screen.gd")
    request = read("scripts/recognition/formula_recognition_request.gd")
    sidecar = read("tools/paddle_formula/sidecar/notlight_formula_ocr_sidecar.py")
    action_start = board.index("func action_recognize_formula_clipboard")
    action_end = board.index("\nfunc action_import_image", action_start)
    action_body = board[action_start:action_end]
    assert "ClipboardService.read_image()" in action_body
    assert "formula_recognition.request_image(image)" in action_body
    assert "AssetLibraryService" not in action_body
    assert "asset_library" not in action_body
    assert "save_png_to_buffer()" in request
    provider = read("scripts/recognition/paddle_formula_recognition_provider.gd")
    assert "StreamPeerTCP" in provider
    assert "put_partial_data" in provider
    assert "_pending_write.append_array(image_png)" in provider
    assert "_recv_exact_socket" in sidecar
    assert "server.bind((\"127.0.0.1\", 0))" in sidecar
    assert "cv2.imdecode" in sidecar
    assert "tempfile" not in sidecar


def test_normal_board_paste_remains_separate_from_ocr_hotkey() -> None:
    board = read("scripts/ui/board_screen.gd")
    assert "command_modifier and key_event.alt_pressed and key_event.keycode == KEY_V" in board
    assert "action_recognize_formula_clipboard" in board
    assert "if command_modifier and key_event.keycode == KEY_V:" in board
    assert "_paste_from_system_clipboard()" in board


def test_paddle_runtime_is_application_local_and_requires_no_system_python() -> None:
    tools = read("scripts/media/paddle_formula_tools.gd")
    installer = read("tools/paddle_formula/windows/INSTALL_CPU_RUNTIME.ps1")
    bat = read("tools/paddle_formula/windows/INSTALL_FORMULA_OCR.bat")
    assert 'root.path_join("python").path_join("tools").path_join("python.exe")' in tools
    assert "api.nuget.org/v3-flatcontainer/python/" in installer
    assert 'pythonVersion = "3.10.11"' in installer
    assert "pythonNugetSha256" in installer
    assert "PADDLE_PDX_CACHE_HOME" in installer
    assert "$env:TEMP = $tempRoot" in installer
    assert "PrependPath" not in installer
    assert "InstallAllUsers" not in installer
    assert "Get-Command python" not in installer
    assert "INSTALL_CPU_RUNTIME.ps1" in bat


def test_runtime_checker_loads_the_real_pinned_model() -> None:
    checker = read("tools/paddle_formula/windows/CHECK_RUNTIME.ps1")
    sidecar = read("tools/paddle_formula/sidecar/notlight_formula_ocr_sidecar.py")
    assert "--startup-self-test" in checker
    assert "PP-FormulaNet_plus-S" in checker
    assert "build_model(args)" in sidecar
    assert 'parser.add_argument("--startup-self-test"' in sidecar


def test_paddle_model_and_packages_are_pinned() -> None:
    tools = read("scripts/media/paddle_formula_tools.gd")
    downloader = read("tools/paddle_formula/windows/DOWNLOAD_MODEL.ps1")
    assert 'PADDLEPADDLE_VERSION: String = "3.0.0"' in tools
    assert 'PADDLEX_VERSION: String = "3.0.3"' in tools
    assert "PADDLEOCR_VERSION" not in tools
    assert 'MODEL_NAME: String = "PP-FormulaNet_plus-S"' in tools
    assert "3d46f557e3a1752f4bf81202395af3b5ecfadfd2" in tools
    assert "e464f94412feaa98f8791eacc84684f887b3569e30e80c52b8112e9cf7d4069b" in tools
    assert "3d46f557e3a1752f4bf81202395af3b5ecfadfd2" in downloader
    lock = read("tools/paddle_formula/windows/FORMULA_RUNTIME_LOCK.txt")
    assert "paddlex[ocr]==3.0.3" in lock
    assert "scipy==1.15.3" in lock
    assert "Get-FileHash -Algorithm SHA256" in downloader


def test_formula_ocr_reuses_existing_formula_editor_and_renderer() -> None:
    board = read("scripts/ui/board_screen.gd")
    editor = read("scripts/ui/formula_editor_panel.gd")
    assert "open_recognized_draft" in board
    assert "apply_recognized_source" in board
    assert "FormulaRenderService" in editor
    assert "recognize_clipboard_requested" in editor
    assert "is_recognized_draft" in editor


def test_ui_hotkey_and_motor_action_are_all_available() -> None:
    actions = json.loads(read("config/pie/actions.json"))
    board_handler = read("scripts/interaction/handlers/board_action_handler.gd")
    editor = read("scripts/ui/formula_editor_panel.gd")
    board = read("scripts/ui/board_screen.gd")
    assert any(item.get("id") == "board.recognize_formula_clipboard" for item in actions["actions"])
    assert "BOARD_RECOGNIZE_FORMULA_CLIPBOARD" in board_handler
    assert "Ctrl+Alt+V" in read("localization/core/ru.json")
    assert "recognize_clipboard_requested" in editor
    # OCR review uses the normal Formula Editor Pie: ↑ is Apply and ↓ is Cancel.
    # A second dedicated decision pie would steal the same Space gesture and make
    # the normal Formula Pie unavailable.
    assert "FormulaOcrDecisionPie" not in board
    contexts = json.loads(read("config/pie/contexts.json"))
    formula_context = next(item for item in contexts["contexts"] if item["surface"] == "formula_editor")
    slots = {item["action"]: item["slot"] for item in formula_context["items"]}
    assert slots["formula.apply"] == 0
    assert slots["formula.cancel"] == 4


def test_export_and_bootstrap_include_setup_but_exclude_heavy_runtime() -> None:
    preset = read("export_presets.cfg")
    packager = read("tools/package_export_runtime_windows.ps1")
    release = read("tools/release/SETUP_WINDOWS_DEPENDENCIES.ps1")
    maker = read("tools/make_windows_bootstrap_release.ps1")
    assert "tools/paddle_formula/windows/*" in preset
    assert "INSTALL_FORMULA_OCR.bat" in packager
    assert "INSTALL_CPU_RUNTIME.ps1" in packager
    assert "tools\\paddle_formula\\windows\\python\\tools\\python.exe" not in release
    assert "tools\\paddle_formula\\windows\\python" in maker
    assert "PP-FormulaNet_plus-S" not in release


def test_sidecar_uses_direct_public_paddlex_formula_predictor_and_blocks_network() -> None:
    sidecar = read("tools/paddle_formula/sidecar/notlight_formula_ocr_sidecar.py")
    assert "from paddlex import create_predictor" in sidecar
    assert "from paddleocr" not in sidecar
    assert "model_dir=str(model_dir)" in sidecar
    assert 'device="cpu"' in sidecar
    assert "model.predict(input=image, batch_size=1)" in sidecar
    assert 'os.environ["PADDLE_PDX_EAGER_INIT"] = "0"' in sidecar
    assert 'os.environ["PADDLE_PDX_LOCAL_FONT_FILE_PATH"]' in sidecar
    assert "_block_outbound_network()" in sidecar
    assert "socket.socket.connect = blocked_connect" in sidecar
    assert "--expected-paddlex" in sidecar
    assert "--expected-paddleocr" not in sidecar


def test_provider_start_failure_is_deferred_until_ui_has_request_id() -> None:
    service = read("scripts/recognition/formula_recognition_service.gd")
    assert 'call_deferred("_fail_active_if_request", request_id' in service
    assert "func _fail_active_if_request(request_id: String, message_key: String, detail: String)" in service
    assert "const REQUEST_TIMEOUT_MSEC: int = 240000" in service
    assert "const STARTUP_TIMEOUT_MSEC: int = 180000" in read(
        "scripts/recognition/paddle_formula_recognition_provider.gd"
    )


def test_windows_runtime_checker_tolerates_native_stderr_on_powershell_51() -> None:
    checker = read("tools/paddle_formula/windows/CHECK_RUNTIME.ps1")
    installer = read("tools/paddle_formula/windows/INSTALL_CPU_RUNTIME.ps1")
    native = read("tools/paddle_formula/windows/NATIVE_PROCESS.ps1")
    assert ". $nativeProcessHelpers" in checker
    assert ". $nativeProcessHelpers" in installer
    assert "System.Diagnostics.ProcessStartInfo" in native
    assert "System.Diagnostics.Process" in native
    assert "$info.RedirectStandardOutput = $CaptureOutput" in native
    assert "$info.RedirectStandardError = $CaptureOutput" in native
    assert "ReadToEndAsync()" in native
    assert "Process.ExitCode" in native or "$process.ExitCode" in native
    assert "& $Executable" not in native
    assert "2> $stderrPath" not in checker
    assert "2> $stderrPath" not in installer
    assert "startup.ExitCode" in checker
    assert "startup.Text" in checker


def test_windows_setup_keeps_large_temporary_files_beside_notlight() -> None:
    source_setup = read("tools/setup_windows_dependencies.ps1")
    release_setup = read("tools/release/SETUP_WINDOWS_DEPENDENCIES.ps1")
    assert "[System.IO.Path]::GetTempPath()" not in source_setup
    assert "[System.IO.Path]::GetTempPath()" not in release_setup
    assert 'Join-Path $Root (".notlight-setup-temp-"' in source_setup
    assert 'Join-Path $Root (".notlight-setup-temp-"' in release_setup


def test_formula_model_download_is_idempotent_after_verified_install() -> None:
    downloader = read("tools/paddle_formula/windows/DOWNLOAD_MODEL.ps1")
    assert "function Test-ExistingModelReady" in downloader
    assert 'schema -ne "notlight.paddle-formula-model"' in downloader
    assert "if (Test-ExistingModelReady)" in downloader
    assert 'Write-Host "Pinned model is already present and verified' in downloader


def test_public_release_validator_rejects_heavy_ocr_runtime() -> None:
    validator = read("tools/validate_windows_bootstrap_release.py")
    assert '"tools/paddle_formula/windows/python"' in validator
    assert '"tools/paddle_formula/windows/model"' in validator
    assert '"tools/paddle_formula/windows/cache"' in validator
    assert '"tools/paddle_formula/sidecar/notlight_formula_ocr_sidecar.py"' in validator
    assert "optional_on_demand" in validator
    assert "downloaded_on_first_run" in validator



def test_v40_2_installer_uses_paddlex_ocr_without_ie_and_locks_formula_critical_packages() -> None:
    installer = read("tools/paddle_formula/windows/INSTALL_CPU_RUNTIME.ps1")
    checker = read("tools/paddle_formula/windows/CHECK_RUNTIME.ps1")
    lock = read("tools/paddle_formula/windows/FORMULA_RUNTIME_LOCK.txt")
    assert "paddlex[ocr]==3.0.3" in lock
    lock_requirements = [line.strip().lower() for line in lock.splitlines() if line.strip() and not line.lstrip().startswith("#")]
    assert not any(line.startswith("paddleocr") for line in lock_requirements)
    assert "paddlex[ocr,ie" not in lock
    assert "paddlex[ocr,multimodal" not in lock
    assert '"-r", $runtimeLockPath' in installer
    assert "runtime_lock_sha256" in installer
    assert '$numpyVersion = "1.26.4"' in installer
    assert '$tokenizersVersion = "0.21.2"' in installer
    assert '$pypdfium2Version = "4.30.1"' in installer
    assert '$ftfyVersion = "6.3.1"' in installer
    assert "numpy==1.26.4" in lock
    assert "tokenizers==0.21.2" in lock
    assert "pypdfium2==4.30.1" in lock
    assert "ftfy==6.3.1" in lock
    assert "huggingface-hub==0.33.1" in lock
    assert "opencv-contrib-python==4.10.0.84" in lock
    assert "scikit-learn==1.7.0" in lock
    assert "scipy==1.15.3" in lock
    probe = read("tools/paddle_formula/sidecar/notlight_formula_runtime_probe.py")
    assert '"paddleocr"' in probe and '"langchain"' in probe and '"openai"' in probe
    assert "pip check" in installer
    for package, version in (("numpy", "1.26.4"), ("tokenizers", "0.21.2"), ("pypdfium2", "4.30.1"), ("ftfy", "6.3.1")):
        assert package in checker
        assert version in checker
    assert "forbidden_installed" in probe


def test_v40_2_runtime_schema_migrates_broken_v40_1_python_but_preserves_model() -> None:
    installer = read("tools/paddle_formula/windows/INSTALL_CPU_RUNTIME.ps1")
    assert "$runtimeVersion = 5" in installer
    assert '$runtimeBackend = "paddlex-direct-formula-predictor"' in installer
    assert "Test-RuntimeManifestCurrent" in installer
    assert "Migrating Formula OCR runtime to the v40.4 dependency contract" in installer
    assert "Remove-PrivatePythonRuntime" in installer
    migration = installer[installer.index("function Remove-PrivatePythonRuntime"):installer.index("$manifestCurrent")]
    assert 'Remove-Item -LiteralPath $pythonRoot' in migration
    assert 'Remove-Item -LiteralPath $modelRoot' not in migration
    assert "already-downloaded PP-FormulaNet model and download cache are preserved" in installer


def test_v40_2_startup_check_runs_real_offline_inference_not_just_import() -> None:
    sidecar = read("tools/paddle_formula/sidecar/notlight_formula_ocr_sidecar.py")
    checker = read("tools/paddle_formula/windows/CHECK_RUNTIME.ps1")
    assert "def make_smoke_image()" in sidecar
    assert '"x + 1 = 2"' in sidecar
    assert "smoke_formula = predict_one(model, make_smoke_image())" in sidecar
    assert '"smoke_formula": smoke_formula' in sidecar
    assert "running one real offline inference smoke-test" in checker
    assert "startupReady.smoke_formula" in checker
    assert "unexpectedNetworkPattern" in checker
    assert "bcebos" in checker


def test_v40_2_paddlex_font_download_is_prevented_before_import() -> None:
    sidecar = read("tools/paddle_formula/sidecar/notlight_formula_ocr_sidecar.py")
    env_index = sidecar.index('os.environ["PADDLE_PDX_LOCAL_FONT_FILE_PATH"]')
    network_index = sidecar.index("_block_outbound_network()", env_index)
    import_index = sidecar.index("from paddlex import create_predictor", network_index)
    assert env_index < network_index < import_index
    assert '"segoeui.ttf", "arial.ttf", "calibri.ttf", "tahoma.ttf"' in sidecar


def test_v40_2_public_bootstrap_marker_forces_dependency_contract_upgrade() -> None:
    release_setup = read("tools/release/SETUP_WINDOWS_DEPENDENCIES.ps1")
    maker = read("tools/make_windows_bootstrap_release.ps1")
    assert '.notlight-runtime-v8.json' in release_setup
    assert "schema_version = 8" in release_setup
    assert "schema_version = 8" in maker
    assert "INSTALL_CPU_RUNTIME.ps1" not in release_setup
    assert "optional_on_demand" in maker


def test_paddleocr_is_documented_as_upstream_reference_not_runtime_component() -> None:
    components = json.loads(read("THIRD_PARTY_COMPONENTS.json"))
    entries = components["components"]
    assert not any(item.get("id") == "paddleocr" for item in entries)
    paddlex = next(item for item in entries if item.get("id") == "paddlex")
    assert "direct optional local formula-recognition predictor backend" == paddlex["role"]
    source_info = read("tools/paddle_formula/SOURCE_INFO.md")
    assert "PaddleOCR Python package: **not installed**" in source_info
    assert "paddlex[ocr]==3.0.3" in source_info


def test_v40_2_cache_identity_tracks_direct_runtime_contract() -> None:
    tools = read("scripts/media/paddle_formula_tools.gd")
    provider = read("scripts/recognition/paddle_formula_recognition_provider.gd")
    result = read("scripts/recognition/formula_recognition_result.gd")
    service = read("scripts/recognition/formula_recognition_service.gd")
    assert 'RUNTIME_CONTRACT: String = "paddlex-direct-formula-v6-stabilized-loopback"' in tools
    assert '"runtime_contract": PaddleFormulaTools.RUNTIME_CONTRACT' in provider
    assert 'var runtime_contract: String = ""' in result
    assert 'record.get("runtime_contract", "")' in result
    assert 'result.runtime_contract = str(signature.get("runtime_contract", ""))' in service


def test_v40_2_powershell_scripts_avoid_ambiguous_query_string_interpolation() -> None:
    import re
    for rel in (
        "tools/paddle_formula/windows/INSTALL_CPU_RUNTIME.ps1",
        "tools/paddle_formula/windows/DOWNLOAD_MODEL.ps1",
        "tools/paddle_formula/windows/CHECK_RUNTIME.ps1",
    ):
        text = read(rel)
        assert re.search(r"\$[A-Za-z_][A-Za-z0-9_]*\?", text) is None, rel


def test_v40_2_ready_marker_is_written_only_after_real_inference_validation() -> None:
    checker = read("tools/paddle_formula/windows/CHECK_RUNTIME.ps1")
    inference = checker.index("running one real offline inference smoke-test")
    formula_check = checker.index("startupReady.smoke_formula", inference)
    marker_write = checker.index("Set-Content -LiteralPath $readyMarker", formula_check)
    assert inference < formula_check < marker_write
    assert "version = 5" in checker[formula_check:marker_write]


def test_godot_refuses_unverified_or_obsolete_formula_runtime() -> None:
    tools = read("scripts/media/paddle_formula_tools.gd")
    assert "and runtime_ready()" in tools
    assert 'READY_MARKER_SCHEMA: String = "notlight.paddle-formula-runtime-ready"' in tools
    assert "READY_MARKER_VERSION: int = 5" in tools
    assert 'marker.get("smoke_formula", "")' in tools
    assert 'return "formula.ocr.backend.runtime_unverified"' in tools


def test_v40_2_manifest_current_requires_every_locked_formula_dependency() -> None:
    installer = read("tools/paddle_formula/windows/INSTALL_CPU_RUNTIME.ps1")
    block = installer[installer.index("function Test-RuntimeManifestCurrent"):installer.index("function Remove-PrivatePythonRuntime")]
    for field in ("numpy", "tokenizers", "pypdfium2", "ftfy", "paddleocr_installed"):
        assert f"$info.{field}" in block


def test_v40_2_bootstrap_downloads_are_atomic_verified_and_retryable() -> None:
    installer = read("tools/paddle_formula/windows/INSTALL_CPU_RUNTIME.ps1")
    block = installer[installer.index("function Get-VerifiedFile"):installer.index("function Expand-ZipFile")]
    assert '[int]$Attempts = 3' in block
    assert '$Destination + ".part"' in block
    assert 'Get-FileHash -Algorithm SHA256' in block
    assert 'Move-Item -Force -LiteralPath $part -Destination $Destination' in block
    assert 'Start-Sleep -Seconds $delaySeconds' in block


def test_v40_2_private_pip_ignores_user_config_and_never_builds_native_packages() -> None:
    installer = read("tools/paddle_formula/windows/INSTALL_CPU_RUNTIME.ps1")
    assert '$env:PIP_CONFIG_FILE = "NUL"' in installer
    assert '$env:PIP_INDEX_URL = "https://pypi.org/simple"' in installer
    assert installer.count("--only-binary=:all:") >= 3
    assert '"--index-url", "https://www.paddlepaddle.org.cn/packages/stable/cpu/"' in installer


def test_v40_2_private_python_isolated_from_user_python_environment() -> None:
    tools = read("scripts/media/paddle_formula_tools.gd")
    installer = read("tools/paddle_formula/windows/INSTALL_CPU_RUNTIME.ps1")
    checker = read("tools/paddle_formula/windows/CHECK_RUNTIME.ps1")
    assert '\t\t"-E",\n\t\t"-s",\n\t\tsidecar,' in tools
    assert "Remove-Item Env:PYTHONHOME" in installer
    assert "Remove-Item Env:PYTHONPATH" in installer
    assert '@("-E", "-s", "-m", "pip"' in installer
    assert '@("-E", "-s", $sidecar, "--protocol-self-test")' in checker


def test_v40_2_checker_rejects_stale_manifest_before_model_startup() -> None:
    checker = read("tools/paddle_formula/windows/CHECK_RUNTIME.ps1")
    manifest_check = checker.index("$expectedManifestFields")
    python_probe = checker.index("$pythonInfoResult")
    assert manifest_check < python_probe
    for field in ("python_version", "paddlepaddle", "paddlex", "numpy", "tokenizers", "pypdfium2", "ftfy"):
        assert field in checker[manifest_check:python_probe]
    assert "paddleocr_installed" in checker[manifest_check:python_probe]


def test_v40_3_installer_never_passes_python_source_through_dash_c() -> None:
    installer = read("tools/paddle_formula/windows/INSTALL_CPU_RUNTIME.ps1")
    checker = read("tools/paddle_formula/windows/CHECK_RUNTIME.ps1")
    probe = read("tools/paddle_formula/sidecar/notlight_formula_runtime_probe.py")
    assert "notlight_formula_runtime_probe.py" in installer
    assert "notlight_formula_runtime_probe.py" in checker
    assert '"-c"' not in installer
    assert '"-c"' not in checker
    assert "python -c" not in installer.replace("`python -c`", "")
    assert "inspect-packages" in probe
    assert "verify-packages" in probe
    assert "FORBIDDEN_PACKAGES" in probe


def test_v40_3_runtime_probe_self_test_runs_without_third_party_packages() -> None:
    import subprocess, sys
    probe = ROOT / "tools/paddle_formula/sidecar/notlight_formula_runtime_probe.py"
    result = subprocess.run([sys.executable, str(probe), "self-test"], capture_output=True, text=True, check=False)
    assert result.returncode == 0, result.stderr
    payload = json.loads(result.stdout.strip().splitlines()[-1])
    assert payload["ok"] is True


def test_v40_3_release_validator_requires_runtime_probe() -> None:
    validator = read("tools/validate_windows_bootstrap_release.py")
    assert '"tools/paddle_formula/sidecar/notlight_formula_runtime_probe.py"' in validator


def test_v40_4_all_python_processes_bypass_powershell_native_pipeline() -> None:
    import re
    installer = read("tools/paddle_formula/windows/INSTALL_CPU_RUNTIME.ps1")
    checker = read("tools/paddle_formula/windows/CHECK_RUNTIME.ps1")
    native = read("tools/paddle_formula/windows/NATIVE_PROCESS.ps1")
    assert "Invoke-NotLightNativeCaptured" in installer
    assert "Invoke-NotLightNativePassthrough" in installer
    assert "Invoke-NotLightNativeCaptured" in checker
    assert re.search(r"&\s+\$python(?:Exe)?\b", installer) is None
    assert re.search(r"&\s+\$python(?:Exe)?\b", checker) is None
    assert "2>&1" not in native
    assert "NativeCommandError" in native
    assert "UseShellExecute = $false" in native


def test_v40_4_native_process_argument_marshalling_handles_windows_paths() -> None:
    native = read("tools/paddle_formula/windows/NATIVE_PROCESS.ps1")
    assert "ConvertTo-NotLightWindowsProcessArgument" in native
    assert "ConvertTo-NotLightWindowsProcessArguments" in native
    assert "CommandLineToArgvW-compatible rules" in native
    assert "$backslashCount * 2" in native
    assert "$info.Arguments = ConvertTo-NotLightWindowsProcessArguments" in native


def test_v40_4_release_validator_requires_native_process_helper() -> None:
    validator = read("tools/validate_windows_bootstrap_release.py")
    assert '"tools/paddle_formula/windows/NATIVE_PROCESS.ps1"' in validator


def test_v40_4_installer_self_tests_native_argument_roundtrip_before_paddle_install() -> None:
    installer = read("tools/paddle_formula/windows/INSTALL_CPU_RUNTIME.ps1")
    probe = read("tools/paddle_formula/sidecar/notlight_formula_runtime_probe.py")
    assert '"value with spaces"' in installer
    assert "quote\"inside" in installer
    assert '"trailing slash\\"' in installer
    assert '"argv-roundtrip"' in installer
    assert 'sub.add_parser("argv-roundtrip")' in probe
    assert '_cmd_argv_roundtrip' in probe
    roundtrip = installer.index('"argv-roundtrip"')
    paddle = installer.index('Write-Host "Pinning NumPy')
    assert roundtrip < paddle


def test_v40_4_export_runtime_copies_every_formula_installer_contract_file() -> None:
    package = read("tools/package_export_runtime_windows.ps1")
    validator = read("tools/validate_windows_bootstrap_release.py")
    for name in ("NATIVE_PROCESS.ps1", "FORMULA_RUNTIME_LOCK.txt"):
        assert f'"{name}"' in package
        assert f'"tools/paddle_formula/windows/{name}"' in validator
