# SPDX-License-Identifier: GPL-3.0-or-later
class_name FormulaTextInterpretation
extends RefCounted

enum Kind {
	NONE,
	LATEX,
	PLAIN_MATH,
}

var recognized: bool = false
var source: String = ""
var latex: String = ""
var kind: Kind = Kind.NONE
var multiline: bool = false
var math: Dictionary = {}


static func rejected(source_text: String) -> FormulaTextInterpretation:
	var result: FormulaTextInterpretation = FormulaTextInterpretation.new()
	result.source = source_text
	return result


static func accepted(
	source_text: String,
	latex_text: String,
	interpretation_kind: Kind,
	is_multiline: bool = false,
	math_document: Dictionary = {}
) -> FormulaTextInterpretation:
	var result: FormulaTextInterpretation = FormulaTextInterpretation.new()
	result.recognized = true
	result.source = source_text
	result.latex = latex_text
	result.kind = interpretation_kind
	result.multiline = is_multiline
	result.math = MathContractV1.normalize_document(math_document) if not math_document.is_empty() else {}
	return result


func has_semantic_math() -> bool:
	return MathContractV1.is_valid_document(math)
