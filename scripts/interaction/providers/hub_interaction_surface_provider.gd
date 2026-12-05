# SPDX-License-Identifier: GPL-3.0-or-later
class_name HubInteractionSurfaceProvider
extends InteractionSurfaceProvider


func provider_id() -> StringName:
	return &"hub"


func supports(screen: Control) -> bool:
	return screen is HubScreen


func is_interaction_available(screen: Control) -> bool:
	var hub: HubScreen = screen as HubScreen
	return hub != null and hub.is_global_interaction_available()


func build_context(screen: Control, screen_position: Vector2) -> InteractionContext:
	var hub: HubScreen = screen as HubScreen
	return hub.build_interaction_context(screen_position) if hub != null else null


func build_action_environment(screen: Control) -> AppActionEnvironment:
	var hub: HubScreen = screen as HubScreen
	return AppActionEnvironment.from_screens(hub, null) if hub != null else null


func present_action_result(screen: Control, result: AppActionResult) -> void:
	var hub: HubScreen = screen as HubScreen
	if hub == null or result == null or result.message_key.is_empty():
		return
	hub.show_action_message(result.message_key, result.message_values, not result.succeeded)
