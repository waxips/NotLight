from __future__ import annotations

import json
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
SIDECAR = ROOT / "tools/python_compute/sidecar/notlight_math_compute_sidecar.py"


def read(relative: str) -> str:
    return (ROOT / relative).read_text(encoding="utf-8")


def number(value: str) -> dict:
    return {"type": "number", "value": value}


def symbol(name: str) -> dict:
    return {"type": "symbol", "name": name}


def add(*args: dict) -> dict:
    return {"type": "add", "args": list(args)}


def mul(*args: dict) -> dict:
    return {"type": "mul", "args": list(args)}


def power(base: dict, exponent: dict) -> dict:
    return {"type": "pow", "base": base, "exponent": exponent}


def equation(left: dict, right: dict) -> dict:
    return {"type": "relation", "op": "eq", "left": left, "right": right}


def document(expression: dict) -> dict:
    return document_many([expression])


def document_many(expressions: list[dict]) -> dict:
    return {
        "schema": "notlight.math",
        "version": 1,
        "domain": "real",
        "expressions": expressions,
    }


def run_requests(requests: list[dict]) -> list[dict]:
    proc = subprocess.Popen(
        [sys.executable, str(SIDECAR), "--serve", "--protocol-version", "1"],
        cwd=ROOT,
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        encoding="utf-8",
    )
    assert proc.stdin is not None
    assert proc.stdout is not None
    ready = json.loads(proc.stdout.readline())
    assert ready["type"] == "ready"
    assert ready["protocol_version"] == 1
    assert ready["network"] == "disabled"
    results: list[dict] = []
    for request in requests:
        proc.stdin.write(json.dumps(request, ensure_ascii=False, separators=(",", ":")) + "\n")
        proc.stdin.flush()
        results.append(json.loads(proc.stdout.readline()))
    proc.stdin.close()
    assert proc.wait(timeout=10) == 0
    return results


def request(request_id: str, operation: str, math: dict, solve_symbol: str = "") -> dict:
    return {
        "type": "request",
        "protocol_version": 1,
        "request_id": request_id,
        "operation": operation,
        "math": math,
        "symbol": solve_symbol,
    }


def test_math_contract_v1_is_bounded_language_neutral_and_real_domain() -> None:
    contract = read("scripts/math/math_contract_v1.gd")
    assert 'const SCHEMA: String = "notlight.math"' in contract
    assert "const VERSION: int = 1" in contract
    assert 'const DEFAULT_DOMAIN: String = "real"' in contract
    assert "const MAX_NODES: int = 1024" in contract
    assert "const MAX_DEPTH: int = 48" in contract
    for node in ("number", "symbol", "constant", "add", "mul", "div", "pow", "neg", "function", "relation", "logic"):
        assert f'"{node}"' in contract
    assert "python" not in contract.lower()
    assert "sympy" not in contract.lower()


def test_formula_storage_preserves_optional_semantic_math_beside_latex() -> None:
    store = read("scripts/core/formula_store.gd")
    parser = read("scripts/interaction/plain_math_parser.gd")
    editor = read("scripts/ui/formula_editor_panel.gd")
    command = read("scripts/core/create_formula_command.gd")
    assert "var math_documents: Array[Dictionary]" in store
    assert 'result["math"] = math_documents[index].duplicate(true)' in store
    assert "MathContractV1.make_document" in parser
    assert "MathContractV1.relation" in parser
    assert "interpretation.math" in read("scripts/ui/board_screen.gd")
    assert "_opened_math" in editor
    assert "math_document" in command


def test_plain_math_power_precedence_is_school_math_correct_by_grammar_shape() -> None:
    parser = read("scripts/interaction/plain_math_parser.gd")
    # Product consumes unary; unary falls through to power; power starts at the
    # postfix layer and postfix then starts at primary.  This preserves school
    # precedence (-x^2 -> -(x^2)) while also allowing x!, x!^2 and x^-2.
    assert "var left: PlainMathNode = _parse_unary()" in parser
    power_block = parser.split("func _parse_power()", 1)[1].split("func _parse_postfix()", 1)[0]
    postfix_block = parser.split("func _parse_postfix()", 1)[1].split("func _parse_unary()", 1)[0]
    unary_block = parser.split("func _parse_unary()", 1)[1].split("func _parse_primary()", 1)[0]
    assert "var base: PlainMathNode = _parse_postfix()" in power_block
    assert "var exponent: PlainMathNode = _parse_unary()" in power_block
    assert "var node: PlainMathNode = _parse_primary()" in postfix_block
    assert "PlainMathToken.Kind.BANG" in postfix_block
    assert "return _parse_power()" in unary_block


def test_school_math_contract_supports_systems_conditions_and_common_school_functions() -> None:
    contract = read("scripts/math/math_contract_v1.gd")
    parser = read("scripts/interaction/plain_math_parser.gd")
    docs = read("docs/MATH_CONTRACT_V1.md")
    assert "func all_relations" in contract
    assert "func all_equations" in contract
    assert 'const NODE_LOGIC: String = "logic"' in contract
    for name in ("factorial", "binomial", "min", "max"):
        assert f'"{name}"' in contract
    assert 'return count == 1 or count == 2' in contract  # log(value[, base])
    assert 'replace(":", "/")' in parser
    assert 'replace(",", ".")' in parser
    assert "PlainMathToken.Kind.SEMICOLON" in parser
    assert "MathContractV1.logic(MathContractV1.LOGIC_AND, relation_nodes)" in parser
    assert "func all_relation_conditions" in contract
    assert "complete secondary-school mathematics range" in docs
    assert "Multiple relations are a first-class representation" in docs


def test_compute_sidecar_never_parses_raw_user_python_or_sympy_source() -> None:
    sidecar = read("tools/python_compute/sidecar/notlight_math_compute_sidecar.py")
    assert "SUPPORTED_OPERATIONS" in sidecar
    assert "_to_sympy(node" in sidecar
    assert "disable_network()" in sidecar
    assert 'sys.stdout.reconfigure(encoding="utf-8"' in sidecar
    assert 'sys.stderr.reconfigure(encoding="utf-8"' in sidecar
    assert sidecar.index("disable_network()") < sidecar.index("import sympy as sp")
    assert "sympify(" not in sidecar
    assert "parse_expr(" not in sidecar
    assert "eval(" not in sidecar


def test_compute_sidecar_runs_minimal_school_math_vertical_slice() -> None:
    x = symbol("x")
    requests = [
        request("solve", "solve", document(equation(add(mul(number("2"), x), number("5")), number("17"))), "x"),
        request("expand", "expand", document(mul(add(x, number("2")), add(x, {"type": "neg", "arg": number("3")})))),
        request("factor", "factor", document(add(power(x, number("2")), mul({"type": "neg", "arg": number("5")}, x), number("6")))),
        request("evaluate", "evaluate", document({"type": "function", "name": "sin", "args": [{"type": "div", "numerator": {"type": "constant", "name": "pi"}, "denominator": number("4")}] })),
        request("simplify", "simplify", document(add(x, x))),
    ]
    results = run_requests(requests)
    assert [item["ok"] for item in results] == [True] * 5
    assert results[0]["representations"]["plain"] == "x = 6"
    assert "x^{2}" in results[1]["representations"]["latex"]
    assert "x - 3" in results[2]["representations"]["latex"] and "x - 2" in results[2]["representations"]["latex"]
    assert results[3]["representations"]["latex"] == r"\frac{\sqrt{2}}{2}"
    assert results[4]["representations"]["plain"] == "2*x"
    for item in results:
        assert item["math"]["schema"] == "notlight.math"
        assert item["math"]["version"] == 1


def test_compute_sidecar_solves_school_systems_and_inequalities_structurally() -> None:
    x = symbol("x")
    y = symbol("y")
    system = document_many([
        equation(add(x, y), number("3")),
        equation(add(x, {"type": "neg", "arg": y}), number("1")),
    ])
    inequality_system = document_many([
        {"type": "relation", "op": "gt", "left": x, "right": number("1")},
        {"type": "relation", "op": "lt", "left": x, "right": number("3")},
    ])
    chained_inequality = document({
        "type": "logic",
        "op": "and",
        "args": [
            {"type": "relation", "op": "lt", "left": number("1"), "right": x},
            {"type": "relation", "op": "lt", "left": x, "right": number("3")},
        ],
    })
    log_base_two = document({"type": "function", "name": "log", "args": [number("8"), number("2")]})
    choose_five_two = document({"type": "function", "name": "binomial", "args": [number("5"), number("2")]})
    trig_equation = document(equation({"type": "function", "name": "sin", "args": [x]}, number("0")))
    results = run_requests([
        request("system", "solve", system),
        request("ineq-system", "solve", inequality_system),
        request("ineq-chain", "solve", chained_inequality),
        request("log-base", "evaluate", log_base_two),
        request("binomial", "evaluate", choose_five_two),
        request("trig-periodic", "solve", trig_equation, "x"),
    ])
    system_result, inequality_result, chained_result, log_result, binomial_result, trig_result = results
    assert system_result["ok"] is True
    assert system_result["result_kind"] == "finite_system_solutions"
    assert system_result["solutions"]["schema"] == "notlight.math.solutions"
    assert system_result["solutions"]["symbols"] == ["x", "y"]
    assignments = system_result["solutions"]["branches"][0]["assignments"]
    assert assignments == [
        {"symbol": "x", "value": number("2")},
        {"symbol": "y", "value": number("1")},
    ]
    assert system_result["representations"]["latex"].startswith(r"\begin{cases}")
    assert inequality_result["ok"] is True and inequality_result["result_kind"] == "condition"
    assert inequality_result["solutions"]["condition"]["type"] == "logic"
    assert chained_result["ok"] is True and chained_result["result_kind"] == "condition"
    assert chained_result["solutions"]["condition"]["type"] == "logic"
    assert log_result["representations"]["plain"] == "3"
    assert binomial_result["representations"]["plain"] == "10"
    assert trig_result["ok"] is True and trig_result["result_kind"] == "periodic_families"
    assert trig_result["solutions"]["kind"] == "periodic_families"
    assert 1 <= len(trig_result["solutions"]["families"]) <= 2
    for family in trig_result["solutions"]["families"]:
        assert family["parameter_domain"] == "integers"
        assert family["parameter"] in {"n", "k"}
        assert isinstance(family["value"], dict)


def test_compute_sidecar_covers_representative_school_equation_families() -> None:
    x = symbol("x")
    minus_one = {"type": "neg", "arg": number("1")}
    requests = [
        request(
            "quadratic",
            "solve",
            document(equation(add(power(x, number("2")), mul({"type": "neg", "arg": number("5")}, x), number("6")), number("0"))),
            "x",
        ),
        request(
            "absolute",
            "solve",
            document(equation({"type": "function", "name": "abs", "args": [add(x, minus_one)]}, number("2"))),
            "x",
        ),
        request(
            "radical",
            "solve",
            document(equation({"type": "function", "name": "sqrt", "args": [add(x, number("1"))]}, number("3"))),
            "x",
        ),
        request("exponential", "solve", document(equation(power(number("2"), x), number("8"))), "x"),
        request(
            "logarithmic",
            "solve",
            document(equation({"type": "function", "name": "log", "args": [x, number("2")]}, number("3"))),
            "x",
        ),
        request(
            "rational",
            "solve",
            document(equation({"type": "div", "numerator": number("1"), "denominator": add(x, minus_one)}, number("2"))),
            "x",
        ),
    ]
    results = run_requests(requests)
    assert all(item["ok"] is True for item in results)
    assert results[0]["representations"]["plain"].splitlines() == ["x = 2", "x = 3"]
    assert results[1]["representations"]["plain"].splitlines() == ["x = -1", "x = 3"]
    assert results[2]["representations"]["plain"] == "x = 8"
    assert results[3]["representations"]["plain"] == "x = 3"
    assert results[4]["representations"]["plain"] == "x = 8"
    assert results[5]["representations"]["plain"] == "x = 3/2"


def test_compute_sidecar_fails_closed_for_out_of_contract_requests() -> None:
    x = symbol("x")
    y = symbol("y")
    results = run_requests([
        request("multi", "solve", document(equation(add(x, y), number("3")))),
        request("eval-symbol", "evaluate", document(add(x, number("1")))),
        request("bad-domain", "simplify", {**document(add(x, number("1"))), "domain": "complex"}),
    ])
    assert results[0]["ok"] is False and results[0]["error_code"] == "solve_requires_one_unknown"
    assert results[1]["ok"] is False and results[1]["error_code"] == "evaluate_requires_constant_expression"
    assert results[2]["ok"] is False and results[2]["error_code"] == "unsupported_domain"


def test_python_compute_runtime_is_separate_pinned_and_has_no_system_fallback() -> None:
    tools = read("scripts/math/python_compute_tools.gd")
    installer = read("tools/python_compute/windows/INSTALL_RUNTIME.ps1")
    runtime_lock_text = read("tools/python_compute/windows/COMPUTE_RUNTIME_LOCK.json")
    runtime_lock = json.loads(runtime_lock_text)
    setup = read("tools/setup_windows_dependencies.ps1")
    release_setup = read("tools/release/SETUP_WINDOWS_DEPENDENCIES.ps1")
    standalone = read("INSTALL_PYTHON_COMPUTE_WINDOWS.bat")
    checker = read("CHECK_PYTHON_COMPUTE_WINDOWS.bat")
    assert 'const PYTHON_VERSION: String = "3.13.15"' in tools
    assert 'const SYMPY_VERSION: String = "1.14.0"' in tools
    assert 'const MPMATH_VERSION: String = "1.3.0"' in tools
    assert "PATH/system-Python fallback" in tools
    assert "paddle_formula" not in tools.lower()

    assert runtime_lock["schema"] == "notlight.python-compute-runtime-lock"
    assert runtime_lock["version"] == 1
    python_spec = runtime_lock["python"]
    assert python_spec == {
        "version": "3.13.15",
        "distribution": "windows-embeddable-x64",
        "filename": "python-3.13.15-embed-amd64.zip",
        "url": "https://www.python.org/ftp/python/3.13.15/python-3.13.15-embed-amd64.zip",
        "sha256": "d1f04d990aee1253d8569e8e5104e30fa9f5fa830899f14843448872d936a2cf",
        "size_bytes": 11009825,
        "pth_file": "python313._pth",
    }
    packages = {item["name"]: item for item in runtime_lock["packages"]}
    assert packages["sympy"]["version"] == "1.14.0"
    assert packages["sympy"]["sha256"] == "e091cc3e99d2141a0ba2847328f5479b05d94a6635cb96148ccb3f34671bd8f5"
    assert packages["mpmath"]["version"] == "1.3.0"
    assert packages["mpmath"]["sha256"] == "a0b2b9fe80bbcd81a6647ff13108738cfb482d481d826cc0e02f5b35e5c88d2c"

    # The official release-page SHA belongs to *-embed-amd64.zip. The
    # similarly named *-embeddable-amd64.zip is a different byte stream.
    assert "python-3.13.15-embeddable-amd64.zip" not in runtime_lock_text
    assert "COMPUTE_RUNTIME_LOCK.json" in installer
    assert "Get-VerifiedFile" in installer
    assert "size_bytes" in installer
    assert "Downloading ($Attempt/3)" in installer
    assert "AllowedDownloadHosts" in installer
    assert 'Move-Item -LiteralPath $StagePythonDir -Destination $PythonDir' in installer
    assert "$OldPythonMoved" in installer and "$NewPythonCommitted" in installer
    assert "never delete that still-live runtime" in installer
    assert "WriteAllText($ReadyMarker" in installer
    assert "& $CheckerPath" in installer
    assert "lock_sha256" in installer
    assert "pip install" not in installer.lower()
    assert "--self-test" in installer
    assert "tools\\python_compute\\windows\\INSTALL_RUNTIME.ps1" in setup
    assert "tools\\python_compute\\windows\\INSTALL_RUNTIME.ps1" in release_setup
    # Source setup launches a fresh native PowerShell process; LASTEXITCODE
    # now belongs to that process rather than an unrelated executable.
    assert "& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $ComputeInstaller" in setup
    assert 'if ($LASTEXITCODE -ne 0) { throw "Python Compute Runtime setup failed." }' in setup
    assert r'& "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $ComputeInstaller' in release_setup
    assert 'if ($LASTEXITCODE -ne 0) { throw "Python Compute Runtime setup failed." }' in release_setup
    # v40_93 moved OCR out of first-run bootstrap into opt-in Settings.
    assert "INSTALL_CPU_RUNTIME.ps1" not in release_setup
    optional_worker = read("tools/optional_features_windows.ps1")
    assert "tools\\paddle_formula\\windows" in optional_worker
    assert "Join-Path $paddle 'INSTALL_CPU_RUNTIME.ps1'" in optional_worker
    assert "INSTALL_COMPUTE_RUNTIME.bat" in standalone
    assert "does NOT change PATH" in standalone
    assert "CHECK_RUNTIME.ps1" in checker


def test_compute_service_owns_runtime_boundary_and_board_owns_durable_commit() -> None:
    service = read("scripts/math/math_computation_service.gd")
    provider = read("scripts/math/sympy_math_computation_provider.gd")
    board = read("scripts/ui/board_screen.gd")
    root = read("scripts/app/app_root.gd")
    assert "var _provider: MathComputationProvider = SympyMathComputationProvider.new()" in service
    assert "SidecarProcessRunner.new()" in provider
    assert "MathComputeWireV1.encode_request(request)" in provider
    assert "MathComputeWireV1.encode_request(request)" in provider
    assert "MathComputationService.new()" in root
    assert "func action_formula_compute(operation: StringName) -> bool:" in board
    assert "UpdateFormulaCommand.new(entity_id, before, after)" in board
    assert "_create_formula_record_at(record, _formula_compute_target_world)" in board
    assert "SympyMathComputationProvider" not in read("scripts/ui/formula_context_toolbar.gd")
    assert "sympy" not in read("scripts/ui/formula_context_toolbar.gd").lower()


def test_all_five_compute_actions_share_one_semantic_owner_and_pie_branch() -> None:
    ids = read("scripts/interaction/app_action_id.gd")
    handler = read("scripts/interaction/handlers/formula_action_handler.gd")
    toolbar = read("scripts/ui/formula_context_toolbar.gd")
    actions = json.loads(read("config/pie/actions.json"))["actions"]
    by_id = {item["id"]: item for item in actions}
    expected = ["formula.solve", "formula.simplify", "formula.factor", "formula.expand", "formula.evaluate"]
    assert by_id["group.formula.compute"]["children"] == expected
    for token in ("FORMULA_SIMPLIFY", "FORMULA_SOLVE", "FORMULA_FACTOR", "FORMULA_EXPAND", "FORMULA_EVALUATE"):
        assert token in ids
        assert token in handler
    assert "compute_requested.emit" in toolbar
    assert "board.action_formula_compute" in handler


def test_compute_result_ui_is_transient_confirm_then_commit() -> None:
    panel = read("scripts/ui/formula_computation_result_panel.gd")
    board = read("scripts/ui/board_screen.gd")
    assert "Computing locally" not in panel  # UI text comes from localization, not hard-coded English.
    assert 'theme_type_variation = "FloatingPanel"' in panel
    assert "place_requested" in panel and "replace_requested" in panel and "cancel_requested" in panel
    assert "formula.compute.pending" in panel
    assert "_formula_compute_panel.show_pending" in board
    assert "_formula_compute_panel.show_result" in board
    assert "result.operation != MathComputationOperation.SOLVE" in board


def test_public_bootstrap_strips_private_compute_runtime_but_keeps_installer_contract() -> None:
    maker = read("tools/make_windows_bootstrap_release.ps1")
    packager = read("tools/package_export_runtime_windows.ps1")
    validator = read("tools/validate_windows_bootstrap_release.py")
    preset = read("export_presets.cfg")
    assert '"tools\\python_compute\\windows\\python"' in maker
    assert '"tools\\python_compute\\windows\\.NOTLIGHT_COMPUTE_RUNTIME_READY.json"' in maker
    assert "tools\\python_compute\\sidecar" in packager
    assert "COMPUTE_RUNTIME_LOCK.json" in packager
    assert "COMPUTE_RUNTIME_LOCK.txt" in packager
    assert '"tools/python_compute/windows/python"' in validator
    assert '"tools/python_compute/sidecar/notlight_math_compute_sidecar.py"' in validator
    assert "tools/python_compute/windows/*" in preset


def test_compute_localization_exists_in_all_core_locales() -> None:
    keys = {
        "formula.compute.group",
        "formula.compute.solve",
        "formula.compute.simplify",
        "formula.compute.factor",
        "formula.compute.expand",
        "formula.compute.evaluate",
        "formula.compute.pending",
        "formula.compute.place",
        "formula.compute.replace",
        "formula.compute.error.runtime_missing",
        "formula.compute.error.timeout",
    }
    for locale in ("ru", "uk", "en", "be"):
        data = json.loads(read(f"localization/core/{locale}.json"))
        strings = data["strings"]
        assert keys <= strings.keys(), locale
