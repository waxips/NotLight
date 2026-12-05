# SPDX-License-Identifier: GPL-3.0-or-later
class_name AppActionRouter
extends RefCounted

# v39: the router is intentionally a stable, thin boundary for contextual/motor
# invocations. Conventional UI and application hotkeys remain first-class peers
# and may call the same semantic screen/domain actions through their normal paths.
# Domain-specific contextual dispatch lives in registered AppActionHandler
# implementations. New families such as Feed or Formula Recognition should
# register a handler instead of extending one central match statement.
var _registry: AppActionHandlerRegistry


func _init() -> void:
	_registry = AppActionHandlerRegistry.new()
	_register_builtin_handlers()


func execute(
	invocation: AppActionInvocation,
	hub_screen: HubScreen = null,
	board_screen: BoardScreen = null
) -> AppActionResult:
	if _registry == null:
		return AppActionResult.failure("pie.error.action_unavailable")
	var environment: AppActionEnvironment = AppActionEnvironment.from_screens(hub_screen, board_screen)
	return execute_in_environment(invocation, environment)


func execute_in_environment(invocation: AppActionInvocation, environment: AppActionEnvironment) -> AppActionResult:
	if _registry == null:
		return AppActionResult.failure("pie.error.action_unavailable")
	return _registry.execute(invocation, environment)


func register_handler(handler: AppActionHandler, prepend: bool = false) -> bool:
	return _registry != null and _registry.register_handler(handler, prepend)


func registered_handler_ids() -> PackedStringArray:
	return _registry.handler_ids() if _registry != null else PackedStringArray()


func _register_builtin_handlers() -> void:
	_registry.register_handler(HubActionHandler.new())
	_registry.register_handler(VideoFeedActionHandler.new())
	_registry.register_handler(VideoExtractActionHandler.new())
	_registry.register_handler(LibraryActionHandler.new())
	_registry.register_handler(ResourceGraphActionHandler.new())
	_registry.register_handler(ResourcePreviewActionHandler.new())
	_registry.register_handler(ModulesActionHandler.new())
	_registry.register_handler(NotesActionHandler.new())
	_registry.register_handler(SettingsActionHandler.new())
	_registry.register_handler(HandwritingActionHandler.new())
	_registry.register_handler(FormulaActionHandler.new())
	_registry.register_handler(BoardActionHandler.new())
