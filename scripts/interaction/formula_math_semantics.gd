# SPDX-License-Identifier: GPL-3.0-or-later
class_name FormulaMathSemantics
extends RefCounted

# Resolves the semantic Math Contract document for a Formula record without
# mutating durable board state. Persisted semantic data wins. Legacy formulas
# created before Math Contract v1 are hydrated on demand when their source is
# unambiguously accepted by the strict school-math parser.

static func document_for_record(record: Dictionary) -> Dictionary:
	var stored: Dictionary = MathContractV1.normalize_document(record.get("math", {}))
	if MathContractV1.is_valid_document(stored):
		return stored
	return document_for_source(str(record.get("source_latex", "")))


static func document_for_source(source: String) -> Dictionary:
	var normalized_source: String = FormulaStore.normalize_source(source).strip_edges()
	if normalized_source.is_empty():
		return {}
	var interpretation: FormulaTextInterpretation = FormulaTextInputInterpreter.interpret(normalized_source)
	if interpretation.recognized and interpretation.has_semantic_math():
		return interpretation.math.duplicate(true)
	return {}


static func record_with_resolved_semantics(record: Dictionary) -> Dictionary:
	var resolved: Dictionary = FormulaStore.normalize_record(record)
	var math_document: Dictionary = document_for_record(resolved)
	if MathContractV1.is_valid_document(math_document):
		resolved["math"] = math_document
	return resolved
