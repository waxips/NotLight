# SPDX-License-Identifier: GPL-3.0-or-later
class_name LatexInsertionPlan
extends RefCounted

var text: String = ""
var caret_offset: int = 0


static func make(insert_text: String, offset: int) -> LatexInsertionPlan:
	var plan: LatexInsertionPlan = LatexInsertionPlan.new()
	plan.text = insert_text
	plan.caret_offset = clampi(offset, 0, insert_text.length())
	return plan
