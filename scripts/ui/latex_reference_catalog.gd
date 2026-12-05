# SPDX-License-Identifier: GPL-3.0-or-later
class_name LatexReferenceCatalog
extends RefCounted


static func entries() -> Array[LatexReferenceEntry]:
	# Keep this catalog data-only. The same entries feed ordinary click UI,
	# spatial hover selection and semantic Pie insertion.
	return [
		LatexReferenceEntry.make(&"fraction", "formula.reference.fraction", "\\frac{a}{b}", "\\frac{a+b}{c}", "\\frac{{{caret}}}{}", "\\frac{{{selection}}}{{{caret}}}"),
		LatexReferenceEntry.make(&"sqrt", "formula.reference.sqrt", "\\sqrt{x}", "\\sqrt{x+1}", "\\sqrt{{{caret}}}", "\\sqrt{{{selection}}}{{caret}}"),
		LatexReferenceEntry.make(&"nth_root", "formula.reference.nth_root", "\\sqrt[n]{x}", "\\sqrt[3]{x+1}", "\\sqrt[{{{caret}}}]{}", "\\sqrt[{{{caret}}}]{{{selection}}}"),
		LatexReferenceEntry.make(&"power", "formula.reference.power", "x^{n}", "x^{2}", "^{{{caret}}}", "{{selection}}^{{{caret}}}"),
		LatexReferenceEntry.make(&"subscript", "formula.reference.subscript", "x_{i}", "x_{i}", "_{{{caret}}}", "{{selection}}_{{{caret}}}"),
		LatexReferenceEntry.make(&"supersub", "formula.reference.supersub", "x_{i}^{n}", "a_{n}^{2}", "_{}^{{{caret}}}", "{{selection}}_{}^{{{caret}}}"),
		LatexReferenceEntry.make(&"sum", "formula.reference.sum", "\\sum_{i=1}^{n}", "\\sum_{i=1}^{n} i", "\\sum_{{{caret}}}^{} ", "\\sum_{{{caret}}}^{} {{selection}}"),
		LatexReferenceEntry.make(&"product", "formula.reference.product", "\\prod_{i=1}^{n}", "\\prod_{i=1}^{n} i", "\\prod_{{{caret}}}^{} ", "\\prod_{{{caret}}}^{} {{selection}}"),
		LatexReferenceEntry.make(&"integral", "formula.reference.integral", "\\int_{a}^{b}", "\\int_{0}^{1} x^2 \\, dx", "\\int_{{{caret}}}^{} ", "\\int_{{{caret}}}^{} {{selection}}"),
		LatexReferenceEntry.make(&"double_integral", "formula.reference.double_integral", "\\iint_{D}", "\\iint_D f(x,y) \\, dA", "\\iint_{{{caret}}} ", "\\iint_{{{caret}}} {{selection}}"),
		LatexReferenceEntry.make(&"limit", "formula.reference.limit", "\\lim_{x \\to a}", "\\lim_{x \\to 0} \\frac{\\sin x}{x}", "\\lim_{{{caret}}} ", "\\lim_{{{caret}}} {{selection}}"),
		LatexReferenceEntry.make(&"derivative", "formula.reference.derivative", "\\frac{d}{dx}", "\\frac{d}{dx} f(x)", "\\frac{d}{d{{{caret}}}} ", "\\frac{d}{dx} {{selection}}{{caret}}"),
		LatexReferenceEntry.make(&"partial", "formula.reference.partial", "\\frac{\\partial}{\\partial x}", "\\frac{\\partial f}{\\partial x}", "\\frac{\\partial}{\\partial {{{caret}}}} ", "\\frac{\\partial}{\\partial x} {{selection}}{{caret}}"),
		LatexReferenceEntry.make(&"parentheses", "formula.reference.parentheses", "\\left( x \\right)", "\\left( x+1 \\right)", "\\left( {{{caret}}} \\right)", "\\left( {{selection}} \\right){{caret}}"),
		LatexReferenceEntry.make(&"brackets", "formula.reference.brackets", "\\left[ x \\right]", "\\left[ x+1 \\right]", "\\left[ {{{caret}}} \\right]", "\\left[ {{selection}} \\right]{{caret}}"),
		LatexReferenceEntry.make(&"braces", "formula.reference.braces", "\\left\\{ x \\right\\}", "\\left\\{ x+1 \\right\\}", "\\left\\{ {{{caret}}} \\right\\}", "\\left\\{ {{selection}} \\right\\}{{caret}}"),
		LatexReferenceEntry.make(&"absolute", "formula.reference.absolute", "\\left|x\\right|", "\\left|x-3\\right|", "\\left|{{{caret}}}\\right|", "\\left|{{selection}}\\right|{{caret}}"),
		LatexReferenceEntry.make(&"norm", "formula.reference.norm", "\\left\\|x\\right\\|", "\\left\\|v\\right\\|", "\\left\\|{{{caret}}}\\right\\|", "\\left\\|{{selection}}\\right\\|{{caret}}"),
		LatexReferenceEntry.make(&"cases", "formula.reference.cases", "\\begin{cases}...\\end{cases}", "\\begin{cases}x & x>0 \\\\ -x & x<0\\end{cases}", "\\begin{cases}{{{caret}}} \\\\  \\end{cases}", "\\begin{cases}{{selection}}{{caret}} \\\\  \\end{cases}"),
		LatexReferenceEntry.make(&"matrix", "formula.reference.matrix", "\\begin{matrix}a&b\\\\c&d\\end{matrix}", "\\begin{matrix}a&b\\\\c&d\\end{matrix}", "\\begin{matrix}{{{caret}}} &  \\\\  &  \\end{matrix}", "\\begin{matrix}{{selection}}{{caret}} &  \\\\  &  \\end{matrix}"),
		LatexReferenceEntry.make(&"pmatrix", "formula.reference.pmatrix", "\\begin{pmatrix}a&b\\\\c&d\\end{pmatrix}", "\\begin{pmatrix}1&0\\\\0&1\\end{pmatrix}", "\\begin{pmatrix}{{{caret}}} &  \\\\  &  \\end{pmatrix}", "\\begin{pmatrix}{{selection}}{{caret}} &  \\\\  &  \\end{pmatrix}"),
		LatexReferenceEntry.make(&"determinant", "formula.reference.determinant", "\\begin{vmatrix}a&b\\\\c&d\\end{vmatrix}", "\\begin{vmatrix}a&b\\\\c&d\\end{vmatrix}", "\\begin{vmatrix}{{{caret}}} &  \\\\  &  \\end{vmatrix}", "\\begin{vmatrix}{{selection}}{{caret}} &  \\\\  &  \\end{vmatrix}"),
		LatexReferenceEntry.make(&"aligned", "formula.reference.aligned", "\\begin{aligned}...\\end{aligned}", "\\begin{aligned}x+1 &= 2 \\\\ x &= 1\\end{aligned}", "\\begin{aligned}{{{caret}}} &=  \\\\  &=  \\end{aligned}", "\\begin{aligned}{{selection}}{{caret}} \\\\  \\end{aligned}"),
		LatexReferenceEntry.make(&"text", "formula.reference.text", "\\text{text}", "x \\text{ if } x>0", "\\text{{{caret}}}", "\\text{{{selection}}}{{caret}}"),
		LatexReferenceEntry.make(&"vector", "formula.reference.vector", "\\vec{v}", "\\vec{F}=m\\vec{a}", "\\vec{{{caret}}}", "\\vec{{{selection}}}{{caret}}"),
		LatexReferenceEntry.make(&"hat", "formula.reference.hat", "\\hat{x}", "\\hat{x}", "\\hat{{{caret}}}", "\\hat{{{selection}}}{{caret}}"),
		LatexReferenceEntry.make(&"overline", "formula.reference.overline", "\\overline{x}", "\\overline{AB}", "\\overline{{{caret}}}", "\\overline{{{selection}}}{{caret}}"),
		LatexReferenceEntry.make(&"sin", "formula.reference.sin", "\\sin x", "\\sin^2 x + \\cos^2 x = 1", "\\sin {{{caret}}}", "\\sin {{selection}}{{caret}}"),
		LatexReferenceEntry.make(&"log", "formula.reference.log", "\\log_{b} x", "\\log_{2} 8 = 3", "\\log_{{{caret}}} ", "\\log_{{{caret}}} {{selection}}"),
		LatexReferenceEntry.make(&"ln", "formula.reference.ln", "\\ln x", "\\ln e = 1", "\\ln {{{caret}}}", "\\ln {{selection}}{{caret}}"),
		LatexReferenceEntry.make(&"alpha", "formula.reference.alpha", "\\alpha", "\\alpha + \\beta", "\\alpha{{caret}}", "\\alpha {{selection}}{{caret}}"),
		LatexReferenceEntry.make(&"beta", "formula.reference.beta", "\\beta", "\\alpha + \\beta", "\\beta{{caret}}", "\\beta {{selection}}{{caret}}"),
		LatexReferenceEntry.make(&"gamma", "formula.reference.gamma", "\\gamma", "\\gamma = \\frac{1}{\\sqrt{1-v^2/c^2}}", "\\gamma{{caret}}", "\\gamma {{selection}}{{caret}}"),
		LatexReferenceEntry.make(&"delta", "formula.reference.delta", "\\Delta", "\\Delta x", "\\Delta{{caret}}", "\\Delta {{selection}}{{caret}}"),
		LatexReferenceEntry.make(&"theta", "formula.reference.theta", "\\theta", "\\sin \\theta", "\\theta{{caret}}", "\\theta {{selection}}{{caret}}"),
		LatexReferenceEntry.make(&"lambda", "formula.reference.lambda", "\\lambda", "E = \\frac{hc}{\\lambda}", "\\lambda{{caret}}", "\\lambda {{selection}}{{caret}}"),
		LatexReferenceEntry.make(&"pi", "formula.reference.pi", "\\pi", "e^{i\\pi}+1=0", "\\pi{{caret}}", "\\pi {{selection}}{{caret}}"),
		LatexReferenceEntry.make(&"sigma", "formula.reference.sigma", "\\sigma", "\\sigma^2", "\\sigma{{caret}}", "\\sigma {{selection}}{{caret}}"),
		LatexReferenceEntry.make(&"omega", "formula.reference.omega", "\\omega", "E=\\hbar\\omega", "\\omega{{caret}}", "\\omega {{selection}}{{caret}}"),
		LatexReferenceEntry.make(&"infinity", "formula.reference.infinity", "\\infty", "\\lim_{x\\to\\infty} \\frac{1}{x}=0", "\\infty{{caret}}", "\\infty {{selection}}{{caret}}"),
		LatexReferenceEntry.make(&"approx", "formula.reference.approx", "a \\approx b", "\\pi \\approx 3.14159", " \\approx {{{caret}}}", "{{selection}} \\approx {{{caret}}}"),
		LatexReferenceEntry.make(&"neq", "formula.reference.neq", "a \\ne b", "x \\ne 0", " \\ne {{{caret}}}", "{{selection}} \\ne {{{caret}}}"),
		LatexReferenceEntry.make(&"inequalities", "formula.reference.inequalities", "a \\le b,\\; a \\ge b", "0 \\le x \\le 1", " \\le {{{caret}}}", "{{selection}} \\le {{{caret}}}"),
		LatexReferenceEntry.make(&"arrow", "formula.reference.arrow", "a \\to b", "x \\to 0", " \\to {{{caret}}}", "{{selection}} \\to {{{caret}}}"),
		LatexReferenceEntry.make(&"implies", "formula.reference.implies", "A \\Rightarrow B", "x>2 \\Rightarrow x^2>4", " \\Rightarrow {{{caret}}}", "{{selection}} \\Rightarrow {{{caret}}}"),
	]


static func by_id(entry_id: StringName) -> LatexReferenceEntry:
	for entry: LatexReferenceEntry in entries():
		if entry.entry_id == entry_id:
			return entry
	return null
