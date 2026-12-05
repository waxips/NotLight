# SPDX-License-Identifier: GPL-3.0-or-later
class_name FormulaTextInputInterpreter
extends RefCounted


static func interpret(source: String) -> FormulaTextInterpretation:
	# Prefer the compact school-math language because it gives us both a canonical
	# render representation and Math Contract semantics without a TeX translation.
	var plain: FormulaTextInterpretation = PlainMathParser.parse(source)
	if plain.recognized:
		return plain

	# Formula objects are also routinely authored/pasted/recognized as LaTeX.
	# Recover semantics for the bounded school-math subset before falling back to
	# presentation-only LaTeX.  This keeps render syntax and compute syntax from
	# becoming two disconnected worlds.
	var school_latex: FormulaTextInterpretation = SchoolMathLatexParser.parse(source)
	if school_latex.recognized:
		return school_latex

	if LatexClipboardHeuristics.looks_like_formula(source):
		return FormulaTextInterpretation.accepted(
			source,
			LatexClipboardHeuristics.normalized_source(source),
			FormulaTextInterpretation.Kind.LATEX,
			source.contains("\n")
		)
	return FormulaTextInterpretation.rejected(source)
