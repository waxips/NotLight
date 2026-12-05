# SPDX-License-Identifier: GPL-3.0-or-later
class_name LatexClipboardHeuristics
extends RefCounted

const MAX_CANDIDATE_LENGTH: int = 12000
const STRONG_TOKENS: PackedStringArray = [
	"\\frac", "\\sqrt", "\\sum", "\\prod", "\\int", "\\lim", "\\begin{",
	"\\alpha", "\\beta", "\\gamma", "\\theta", "\\lambda", "\\pi", "\\infty",
	"\\cdot", "\\times", "\\left", "\\right", "\\overline", "\\vec", "\\mathrm",
]


static func looks_like_formula(source: String) -> bool:
	var text: String = source.strip_edges()
	if text.is_empty() or text.length() > MAX_CANDIDATE_LENGTH:
		return false
	if (text.begins_with("$$") and text.ends_with("$$")) or (text.begins_with("\\[") and text.ends_with("\\]")):
		return true
	if text.begins_with("$") and text.ends_with("$") and text.length() > 2:
		return true
	var score: int = 0
	for token: String in STRONG_TOKENS:
		if text.contains(token):
			score += 3
	if text.contains("^"):
		score += 1
	if text.contains("_"):
		score += 1
	if text.contains("{") and text.contains("}"):
		score += 1
	if text.contains("\\"):
		score += 1
	if text.contains("=") and (text.contains("^") or text.contains("_") or text.contains("\\")):
		score += 1
	# Ordinary prose with a stray slash/underscore should not interrupt paste.
	var word_count: int = text.split(" ", false).size()
	if word_count > 18 and score < 5:
		return false
	return score >= 3


static func normalized_source(source: String) -> String:
	var text: String = source.strip_edges()
	if text.begins_with("$$") and text.ends_with("$$") and text.length() >= 4:
		return text.substr(2, text.length() - 4).strip_edges()
	if text.begins_with("\\[") and text.ends_with("\\]") and text.length() >= 4:
		return text.substr(2, text.length() - 4).strip_edges()
	if text.begins_with("\\(") and text.ends_with("\\)") and text.length() >= 4:
		return text.substr(2, text.length() - 4).strip_edges()
	if text.begins_with("$") and text.ends_with("$") and text.length() >= 2:
		return text.substr(1, text.length() - 2).strip_edges()
	return text
