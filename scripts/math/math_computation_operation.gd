# SPDX-License-Identifier: GPL-3.0-or-later
class_name MathComputationOperation
extends RefCounted

const SIMPLIFY: StringName = &"simplify"
const SOLVE: StringName = &"solve"
const FACTOR: StringName = &"factor"
const EXPAND: StringName = &"expand"
const EVALUATE: StringName = &"evaluate"

const ALL: Array[StringName] = [SIMPLIFY, SOLVE, FACTOR, EXPAND, EVALUATE]


static func is_supported(operation: StringName) -> bool:
	return ALL.has(operation)




static func available(operation: StringName, document: Dictionary) -> bool:
	if not is_supported(operation) or not MathContractV1.is_valid_document(document):
		return false
	if operation == SOLVE:
		if MathContractV1.contains_node_type(document, MathContractV1.NODE_CALL):
			return false
		if not MathContractV1.all_relation_conditions(document):
			return false
		var symbol_count: int = MathContractV1.symbols_for_document(document).size()
		if symbol_count <= 0:
			return false
		if MathContractV1.expression_count(document) == 1:
			return symbol_count == 1
		# A multi-line school-math document is a system.  One-variable relation
		# systems (including inequalities) and multi-variable equality systems
		# have unambiguous Solve semantics without asking the UI to know SymPy.
		return symbol_count == 1 or (MathContractV1.all_equations(document) and symbol_count <= 8)
	if operation == EVALUATE:
		if MathContractV1.contains_node_type(document, MathContractV1.NODE_CALL):
			return false
		var expression: Dictionary = MathContractV1.single_expression(document)
		return (
			not expression.is_empty()
			and str(expression.get("type", "")) != MathContractV1.NODE_RELATION
			and MathContractV1.symbols_for_document(document).is_empty()
		)
	return true


static func preferred(document: Dictionary) -> StringName:
	if available(SOLVE, document):
		return SOLVE
	if available(EVALUATE, document):
		return EVALUATE
	if available(SIMPLIFY, document):
		return SIMPLIFY
	return &""

static func label_key(operation: StringName) -> String:
	match operation:
		SIMPLIFY:
			return "formula.compute.simplify"
		SOLVE:
			return "formula.compute.solve"
		FACTOR:
			return "formula.compute.factor"
		EXPAND:
			return "formula.compute.expand"
		EVALUATE:
			return "formula.compute.evaluate"
	return "formula.compute.title"
