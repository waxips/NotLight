# SPDX-License-Identifier: GPL-3.0-or-later
class_name InteractionSurfaceProvider
extends RefCounted

# Adapter boundary between a concrete UI surface and the shared interaction
# layer. A surface owns context construction/presentation; it does not own the
# semantic action implementation.
func provider_id() -> StringName:
	return &"base"


func supports(_screen: Control) -> bool:
	return false


func is_interaction_available(_screen: Control) -> bool:
	return false


func build_context(_screen: Control, _screen_position: Vector2) -> InteractionContext:
	return null


func build_action_environment(_screen: Control) -> AppActionEnvironment:
	return null


func present_action_result(_screen: Control, _result: AppActionResult) -> void:
	pass
