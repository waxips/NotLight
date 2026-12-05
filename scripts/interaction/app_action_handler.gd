# SPDX-License-Identifier: GPL-3.0-or-later
class_name AppActionHandler
extends RefCounted

# Small typed boundary for one semantic action family. Implementations own
# domain dispatch only; they do not know whether an invocation came from Pie,
# a conventional button, a keyboard shortcut, or a gesture.
func handler_id() -> StringName:
	return &"base"


func handles(_action_id: StringName) -> bool:
	return false


func execute(_invocation: AppActionInvocation, _environment: AppActionEnvironment) -> AppActionResult:
	return AppActionResult.failure("pie.error.action_unavailable")


func _bool_result(succeeded: bool) -> AppActionResult:
	return AppActionResult.success() if succeeded else AppActionResult.failure("pie.error.action_unavailable")
