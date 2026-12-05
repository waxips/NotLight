# SPDX-License-Identifier: GPL-3.0-or-later
class_name HandwrittenMathRecognitionResult
extends RefCounted

var request_id: String = ""
var latex: String = ""
var provider_id: StringName = &""
var elapsed_msec: int = 0
var diagnostic: String = ""


func is_valid() -> bool:
	return not request_id.is_empty() and not latex.strip_edges().is_empty()
