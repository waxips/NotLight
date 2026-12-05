# SPDX-License-Identifier: GPL-3.0-or-later
class_name AppActionResult
extends RefCounted

var succeeded: bool = true
var message_key: String = ""
var message_values: Dictionary = {}


static func success(localized_message_key: String = "", values: Dictionary = {}) -> AppActionResult:
	var result: AppActionResult = AppActionResult.new()
	result.succeeded = true
	result.message_key = localized_message_key
	result.message_values = values.duplicate(true)
	return result


static func failure(localized_message_key: String, values: Dictionary = {}) -> AppActionResult:
	var result: AppActionResult = AppActionResult.new()
	result.succeeded = false
	result.message_key = localized_message_key
	result.message_values = values.duplicate(true)
	return result
