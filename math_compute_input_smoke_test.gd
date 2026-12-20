# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree

var _failures: int = 0

# Godot-runtime smoke test for the Formula source -> Math Contract boundary.
# Run with the pinned engine when available:
#   godot --headless --path . --script res://tools/math_compute_input_smoke_test.gd
#
# This intentionally exercises the exact user-facing source formats rather than
# calling the Python provider directly. It catches the class of regression where
# a Formula still renders but never acquires semantic math.


func _initialize() -> void:
	_test_user_reported_latex_equations()
	_test_school_latex_families()
	_test_extended_school_semantics()
	_test_root_contract_semantics()
	_test_user_reported_multi_root_parser_contract()
	_test_system_document()
	_test_system_render_normalization()
	_test_root_json_round_trip()
	_test_board_editor_root_semantic_parity()
	_test_compute_result_protocol_round_trip()
	_test_parametric_system_result_without_math_document()
	_test_result_rejects_solution_kind_mismatch()
	_test_presentation_only_fails_closed()
	if _failures > 0:
		quit(1)
		return
	print("NotLight Formula source -> Math Contract v1 smoke test passed.")
	quit(0)


func _test_user_reported_latex_equations() -> void:
	var quadratic: FormulaTextInterpretation = _expect_semantic("x^{2} + 3x - 10 = 0")
	_check(quadratic.kind == FormulaTextInterpretation.Kind.LATEX, "quadratic LaTeX was not classified as LaTeX")
	_check(MathContractV1.is_single_equation(quadratic.math), "quadratic LaTeX did not become one equation")
	_check(_symbols_equal(quadratic.math, PackedStringArray(["x"])), "quadratic symbol recovery drifted")

	var arithmetic_equation: FormulaTextInterpretation = _expect_semantic("-4x + \\left(-4\\right) \\cdot 2 = -20")
	_check(MathContractV1.is_single_equation(arithmetic_equation.math), "\\left/\\right/\\cdot equation did not become one equation")
	_check(_symbols_equal(arithmetic_equation.math, PackedStringArray(["x"])), "arithmetic equation symbol recovery drifted")


func _test_school_latex_families() -> void:
	var samples: PackedStringArray = PackedStringArray([
		"\\frac{x^{2}-1}{x-1}=0",
		"\\sqrt{x+5}=3",
		"\\sqrt[3]{x}=2",
		"\\left|x-3\\right|=5",
		"\\log_{2} x = 3",
		"\\sin 30^{\\circ}=\\frac{1}{2}",
		"\\operatorname{ctg} x = 1",
		"x_{1}+x_{2}=5",
	])
	for source: String in samples:
		_expect_semantic(source)




func _test_extended_school_semantics() -> void:
	var samples: PackedStringArray = PackedStringArray([
		"\\sqrt{x+1}=3",
		"\\sqrt[3]{x}=-2",
		"\\frac12+\\frac14",
		"x^{2}-5x+6\\le0",
		"\\sin x=\\frac{1}{2}",
		"\\log_{2}x=3",
		"0,\\overline{3}",
		"C_{7}^{2}",
		"A_{5}^{2}",
		"f(x)+f(x)",
		"|2x-3|=5",
		"sin 2x = 1",
		"x>1 ∧ x<=4",
	])
	for source: String in samples:
		_expect_semantic(source)


func _test_root_contract_semantics() -> void:
	var cube_root: FormulaTextInterpretation = _expect_semantic("\\sqrt[3]{x}=-2")
	var cube_equation: Dictionary = MathContractV1.single_expression(cube_root.math)
	var cube_left: Dictionary = cube_equation.get("left", {}) as Dictionary
	_check(str(cube_left.get("type", "")) == MathContractV1.NODE_ROOT, "indexed LaTeX root did not become a first-class root node")
	_check(int(cube_left.get("degree", 0)) == 3, "indexed LaTeX root lost its integer degree")

	var square_root: FormulaTextInterpretation = _expect_semantic("\\sqrt{x+1}=3")
	var square_equation: Dictionary = MathContractV1.single_expression(square_root.math)
	var square_left: Dictionary = square_equation.get("left", {}) as Dictionary
	_check(str(square_left.get("type", "")) == MathContractV1.NODE_ROOT, "square root did not become a first-class root node")
	_check(int(square_left.get("degree", 0)) == 2, "square root lost degree 2")

	_expect_semantic("∛x=-2")
	_expect_semantic("∜x=2")
	_expect_semantic("³√x=-2")
	_expect_semantic("\\sqrt[5]{x+1}=2")
	_expect_semantic("\\sqrt{196}")
	_expect_semantic("\\sqrt[3]{-216}")
	_expect_semantic("\\sqrt[4]{81}")
	_expect_semantic("\\sqrt{x+7}=5")
	_expect_semantic("\\sqrt{x^{2}}=3")
	_expect_semantic("\\sqrt[3]{x^{3}}")
	_expect_semantic("\\sqrt[4]{x^{4}}")
	_expect_semantic("\\sqrt{x^{2}-5x+6}=0")


func _test_user_reported_multi_root_parser_contract() -> void:
	var source: String = "\\sqrt{x+1}+\\sqrt{x-2}=3"
	var interpretation: FormulaTextInterpretation = _expect_semantic(source)
	var equation: Dictionary = MathContractV1.single_expression(interpretation.math)
	_check(str(equation.get("type", "")) == MathContractV1.NODE_RELATION, "user-reported multi-root source did not become a relation")
	var left: Dictionary = equation.get("left", {}) as Dictionary
	_check(str(left.get("type", "")) == MathContractV1.NODE_ADD, "user-reported multi-root left side did not become an addition")
	var args_value: Variant = left.get("args", [])
	_check(args_value is Array, "user-reported multi-root addition has no argument array")
	var args: Array = args_value as Array
	_check(args.size() == 2, "user-reported multi-root source did not preserve both radicals")
	for raw_arg: Variant in args:
		_check(raw_arg is Dictionary, "user-reported multi-root argument is not a Math Contract node")
		var root_node: Dictionary = raw_arg as Dictionary
		_check(str(root_node.get("type", "")) == MathContractV1.NODE_ROOT, "user-reported multi-root source lost a first-class root node")
		_check(typeof(root_node.get("degree")) == TYPE_INT and int(root_node.get("degree", 0)) == 2, "user-reported square root lost strict degree 2")
	_check(_symbols_equal(interpretation.math, PackedStringArray(["x"])), "user-reported multi-root source recovered the wrong symbols")


func _test_compute_result_protocol_round_trip() -> void:
	var solved_math: Dictionary = MathContractV1.make_document([
		MathContractV1.relation(MathContractV1.RELATION_EQ, MathContractV1.symbol("x"), MathContractV1.number("3"))
	])
	var event: Dictionary = {
		"type": "result",
		"protocol_version": PythonComputeTools.PROTOCOL_VERSION,
		"request_id": "root-result-smoke",
		"operation": String(MathComputationOperation.SOLVE),
		"ok": true,
		"result_kind": "finite_solutions",
		"math": solved_math,
		"representations": {"latex": "x = 3", "plain": "x = 3"},
		"runtime": _runtime_identity(),
		"solutions": {
			"schema": "notlight.math.solutions",
			"version": 1,
			"kind": "finite_solutions",
			"symbols": ["x"],
			"branches": [{"assignments": [{"symbol": "x", "value": MathContractV1.number("3")}]}],
		},
	}
	var encoded: String = JSON.stringify(event)
	var decoded_value: Variant = JSON.parse_string(encoded)
	_check(decoded_value is Dictionary, "SymPy result JSON round-trip did not produce an object")
	var result: MathComputationResult = MathComputationResult.from_protocol(decoded_value as Dictionary)
	_check(result.ok, "NotLight rejected the finite root result returned by the sidecar")
	_check(result.request_id == "root-result-smoke" and result.operation == MathComputationOperation.SOLVE, "NotLight lost root result request identity")
	_check(result.latex == "x = 3" and result.plain == "x = 3", "NotLight lost root result representations")
	_check(result.document == solved_math, "NotLight changed the solved Math Contract while decoding the sidecar result")
	_check(str(result.solutions.get("kind", "")) == "finite_solutions", "NotLight lost the structured root solutions payload")
	var record: Dictionary = result.formula_record({})
	_check(not record.is_empty() and str(record.get("source_latex", "")) == "x = 3", "decoded root result could not become a Formula record")
	_check(MathContractV1.is_valid_document(record.get("math", {})), "decoded root result Formula record lost semantic math")


func _test_parametric_system_result_without_math_document() -> void:
	# A fully free system family has no finite relation document to store. The
	# structured solutions payload is still authoritative and must survive the
	# process boundary without inventing fake Math Contract expressions.
	var event: Dictionary = {
		"type": "result",
		"protocol_version": PythonComputeTools.PROTOCOL_VERSION,
		"request_id": "parametric-system-result-smoke",
		"operation": String(MathComputationOperation.SOLVE),
		"ok": true,
		"result_kind": "parametric_system_family",
		"math": {},
		"representations": {"latex": "\\mathbb{R}^{2}", "plain": "ℝ^2"},
		"runtime": _runtime_identity(),
		"solutions": {
			"schema": "notlight.math.solutions",
			"version": 1,
			"kind": "parametric_system_family",
			"symbols": ["x", "y"],
			"parameters": [
				{"symbol": "x", "domain": "real"},
				{"symbol": "y", "domain": "real"},
			],
			"branches": [{"assignments": [], "parameters": [
				{"symbol": "x", "domain": "real"},
				{"symbol": "y", "domain": "real"},
			]}],
		},
	}
	var result: MathComputationResult = MathComputationResult.from_protocol(event)
	_check(result.ok, "NotLight rejected a valid all-free parametric system family")
	_check(result.document.is_empty(), "all-free parametric system invented a Math Contract document")
	_check(str(result.solutions.get("kind", "")) == "parametric_system_family", "parametric system solutions payload was lost")
	var record: Dictionary = result.formula_record({})
	_check(not record.is_empty() and str(record.get("source_latex", "")) == "\\mathbb{R}^{2}", "parametric system result could not become a presentation Formula record")
	_check(not record.has("math"), "presentation-only parametric system Formula acquired fake semantic math")


func _test_result_rejects_solution_kind_mismatch() -> void:
	var event: Dictionary = {
		"type": "result",
		"protocol_version": PythonComputeTools.PROTOCOL_VERSION,
		"request_id": "solution-kind-mismatch-smoke",
		"operation": String(MathComputationOperation.SOLVE),
		"ok": true,
		"result_kind": "all_reals",
		"math": {},
		"representations": {"latex": "\\mathbb{R}", "plain": "ℝ"},
		"runtime": _runtime_identity(),
		"solutions": {
			"schema": "notlight.math.solutions",
			"version": 1,
			"kind": "empty_set",
			"symbols": ["x"],
			"branches": [],
		},
	}
	var result: MathComputationResult = MathComputationResult.from_protocol(event)
	_check(not result.ok and result.error_code == &"formula.compute.error.invalid_result", "result decoder accepted a solutions kind that disagrees with result_kind")


func _test_system_render_normalization() -> void:
	for source: String in [
		"\\left\\{\\begin{aligned}x+y&=3 \\\\ x-y&=1\\end{aligned}\\right.",
		"\\left\\{\\begin{aligned}x+y&=3 \\\\ x-y&=1\\end{aligned}\\right",
		"\\left\\{\\begin{aligned}x+y&=3 \\\\ x-y&=1\\end{aligned}",
	]:
		var plan: Dictionary = SchoolMathLatexRenderNormalizer.render_plan(source)
		_check(int(plan.get("system_rows", 0)) == 2, "two-equation system render plan lost its row count")
		var normalized: String = str(plan.get("source", ""))
		_check(normalized == "\\begin{cases}x+y & =3 \\\\ x-y & =1\\end{cases}", "system renderer did not canonicalize to native MiTeX cases")
		_check(normalized.begins_with("\\begin{cases}"), "system render plan does not delegate the mathematical brace to MiTeX")
		_check(not normalized.contains("\\left\\{") and not normalized.contains("\\right"), "system render plan still uses a synthetic left/right delimiter pair")
	_check(SchoolMathLatexRenderNormalizer.normalize_for_renderer("x^{2}+1") == "x^{2}+1", "render normalizer modified unrelated LaTeX")


func _test_root_json_round_trip() -> void:
	# Exercise the exact Godot -> Python compatibility codec. First-class NODE_ROOT
	# must stay inside NotLight. Degree-2 roots use function("sqrt"); indexed roots
	# use only baseline div/pow/number arithmetic, so root/sign/abs helper functions
	# are not required from the process validator.
	for source: String in [
		"\\sqrt{x+1}=3",
		"\\sqrt{x+1}+\\sqrt{x-2}=3",
		"\\sqrt[4]{x}=2",
	]:
		var interpreted: FormulaTextInterpretation = _expect_semantic(source)
		var request: MathComputationRequest = MathComputationRequest.make(
			"root-wire-smoke",
			MathComputationOperation.SOLVE,
			interpreted.math,
			"x"
		)
		_check(request.is_valid(), "root request became invalid before process-wire serialization: %s" % source)
		var encoded: PackedByteArray = MathComputeWireV1.encode_request(request)
		_check(not encoded.is_empty(), "root process-wire codec rejected a valid request: %s" % source)
		var decoded_value: Variant = JSON.parse_string(encoded.get_string_from_utf8())
		_check(decoded_value is Dictionary, "root request JSON round-trip did not produce an object: %s" % source)
		var decoded_request: Dictionary = decoded_value as Dictionary
		_check(not decoded_request.has("wire"), "compatibility codec unexpectedly added a second wire envelope")
		var wire_math_value: Variant = decoded_request.get("math", {})
		_check(wire_math_value is Dictionary, "root request lost Math Contract payload")
		var wire_math: Dictionary = wire_math_value as Dictionary
		_check(not MathContractV1.contains_node_type(wire_math, MathContractV1.NODE_ROOT), "first-class root leaked across the process compatibility boundary")
		var root_functions: Array[Dictionary] = []
		_collect_root_function_nodes(wire_math, root_functions)
		if source.contains("\\sqrt["):
			_check(root_functions.is_empty(), "indexed root leaked a sqrt/root function onto the compatibility wire")
			_check(not _contains_function_name(wire_math, "abs"), "indexed root leaked abs() onto the compatibility wire")
			_check(not _contains_function_name(wire_math, "sign"), "indexed root leaked sign() onto the compatibility wire")
		else:
			_check(not root_functions.is_empty(), "square root request lost the stable sqrt wire function")
			for root_function: Dictionary in root_functions:
				_check(str(root_function.get("name", "")) == "sqrt", "unexpected square-root wire function")
		var normalized_wire: Dictionary = MathContractV1.normalize_document(wire_math)
		_check(not normalized_wire.is_empty(), "root wire document became invalid after JSON round-trip")


func _test_board_editor_root_semantic_parity() -> void:
	# Simulate a Formula created before first-class NODE_ROOT. Durable semantic
	# payload must canonicalize to exactly the same AST as a fresh editor reparse.
	var legacy_math: Dictionary = MathContractV1.make_document([{
		"type": MathContractV1.NODE_FUNCTION,
		"name": "root",
		"args": [MathContractV1.symbol("x"), MathContractV1.number("4")],
	}])
	var legacy_record: Dictionary = {"source_latex": "\\sqrt[4]{x}", "math": legacy_math}
	var board_math: Dictionary = FormulaMathSemantics.document_for_record(legacy_record)
	var editor_math: Dictionary = FormulaMathSemantics.document_for_source("\\sqrt[4]{x}")
	_check(MathContractV1.is_valid_document(board_math), "legacy Board root semantics did not canonicalize")
	_check(MathContractV1.is_valid_document(editor_math), "editor root semantics did not parse")
	_check(board_math == editor_math, "Board and editor produced different Math Contract roots for the same Formula")




func _test_system_document() -> void:
	var system_source: String = "\\left\\{\\begin{aligned}x+y&=3 \\\\ x-y&=1\\end{aligned}\\right."
	var interpretation: FormulaTextInterpretation = _expect_semantic(system_source)
	_check(MathContractV1.expression_count(interpretation.math) == 2, "LaTeX system did not produce two Math Contract expressions")
	_check(MathContractV1.all_equations(interpretation.math), "LaTeX system rows are not equations")
	_check(_symbols_equal(interpretation.math, PackedStringArray(["x", "y"])), "system symbol recovery drifted")


func _test_presentation_only_fails_closed() -> void:
	# A TeX construct outside the bounded school algebra adapter may still render,
	# but must not acquire invented semantics or leak raw TeX into Python.
	var interpretation: FormulaTextInterpretation = FormulaTextInputInterpreter.interpret("\\int_0^1 x^2 \\, dx")
	_check(interpretation.recognized, "presentation-only LaTeX should remain a valid Formula")
	_check(not interpretation.has_semantic_math(), "unsupported integral was silently assigned fake Math Contract semantics")
	# matrix/piecewise presentation-only: these structures must never be flattened
	# into scalar rows because that would silently change the mathematics.
	var matrix_formula: FormulaTextInterpretation = FormulaTextInputInterpreter.interpret("\\begin{pmatrix}1&2\\\\3&4\\end{pmatrix}")
	_check(matrix_formula.recognized and not matrix_formula.has_semantic_math(), "matrix acquired invented scalar semantics")
	var piecewise: FormulaTextInterpretation = FormulaTextInputInterpreter.interpret("f(x)=\\begin{cases}x&x>0\\\\-x&x\\le0\\end{cases}")
	_check(piecewise.recognized and not piecewise.has_semantic_math(), "piecewise Formula acquired invented system semantics")
	var geometry_label: FormulaTextInterpretation = FormulaTextInputInterpreter.interpret("AB=5")
	_check(not geometry_label.recognized and not geometry_label.has_semantic_math(), "geometry-like AB label was silently treated as A*B")
	_check(FormulaTextInputInterpreter.interpret("A*B=5").has_semantic_math(), "explicit product of uppercase variables rejected")
	var ambiguous_inverse: FormulaTextInterpretation = FormulaTextInputInterpreter.interpret("\\sin^{-1}x=\\frac{1}{2}")
	_check(ambiguous_inverse.recognized and not ambiguous_inverse.has_semantic_math(), "ambiguous inverse-trig notation was assigned a guessed meaning")


func _contains_function_name(value: Variant, function_name: String) -> bool:
	if value is Dictionary:
		var dictionary: Dictionary = value as Dictionary
		if str(dictionary.get("type", "")) == MathContractV1.NODE_FUNCTION and str(dictionary.get("name", "")) == function_name:
			return true
		for child: Variant in dictionary.values():
			if _contains_function_name(child, function_name):
				return true
	elif value is Array:
		for child: Variant in value as Array:
			if _contains_function_name(child, function_name):
				return true
	return false


func _collect_root_function_nodes(value: Variant, roots: Array[Dictionary]) -> void:
	if value is Dictionary:
		var dictionary: Dictionary = value as Dictionary
		if str(dictionary.get("type", "")) == MathContractV1.NODE_FUNCTION and str(dictionary.get("name", "")) in ["sqrt", "root"]:
			roots.append(dictionary)
		for child: Variant in dictionary.values():
			_collect_root_function_nodes(child, roots)
	elif value is Array:
		for child: Variant in value as Array:
			_collect_root_function_nodes(child, roots)


func _runtime_identity() -> Dictionary:
	return {
		"provider": PythonComputeTools.PROVIDER_ID,
		"protocol_version": PythonComputeTools.PROTOCOL_VERSION,
		"python": PythonComputeTools.PYTHON_VERSION,
		"sympy": PythonComputeTools.SYMPY_VERSION,
		"mpmath": PythonComputeTools.MPMATH_VERSION,
		"sidecar_build": PythonComputeTools.SIDECAR_BUILD_ID,
		"root_wire": PythonComputeTools.ROOT_WIRE_ENCODING,
	}


func _expect_semantic(source: String) -> FormulaTextInterpretation:
	var interpretation: FormulaTextInterpretation = FormulaTextInputInterpreter.interpret(source)
	_check(interpretation.recognized, "Formula source was rejected: %s" % source)
	_check(interpretation.has_semantic_math(), "Formula source rendered but did not acquire Math Contract semantics: %s" % source)
	_check(MathContractV1.is_valid_document(interpretation.math), "Formula source produced an invalid Math Contract document: %s" % source)
	return interpretation


func _symbols_equal(document: Dictionary, expected: PackedStringArray) -> bool:
	var actual: PackedStringArray = MathContractV1.symbols_for_document(document)
	if actual.size() != expected.size():
		return false
	for index: int in range(actual.size()):
		if actual[index] != expected[index]:
			return false
	return true


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
