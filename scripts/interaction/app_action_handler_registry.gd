# SPDX-License-Identifier: GPL-3.0-or-later
class_name AppActionHandlerRegistry
extends RefCounted

var _handlers: Array[AppActionHandler] = []
var _handler_ids: Dictionary = {}


func register_handler(handler: AppActionHandler, prepend: bool = false) -> bool:
	if handler == null:
		return false
	var id: StringName = handler.handler_id()
	if id == &"" or _handler_ids.has(id):
		push_error(NotLightL10n.text("interaction.registry.duplicate_handler", {"id": String(id)}))
		return false
	_handler_ids[id] = true
	if prepend:
		_handlers.push_front(handler)
	else:
		_handlers.append(handler)
	return true


func execute(invocation: AppActionInvocation, environment: AppActionEnvironment) -> AppActionResult:
	if invocation == null or invocation.context == null or environment == null:
		return AppActionResult.failure("pie.error.action_unavailable")
	for handler: AppActionHandler in _handlers:
		if handler != null and handler.handles(invocation.action_id):
			return handler.execute(invocation, environment)
	return AppActionResult.failure("pie.error.action_unavailable")


func handler_ids() -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for handler: AppActionHandler in _handlers:
		if handler != null:
			result.append(String(handler.handler_id()))
	return result
