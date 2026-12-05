# SPDX-License-Identifier: GPL-3.0-or-later
class_name InteractionSurfaceProviderRegistry
extends RefCounted

var _providers: Array[InteractionSurfaceProvider] = []
var _provider_ids: Dictionary = {}


func register_provider(provider: InteractionSurfaceProvider, prepend: bool = false) -> bool:
	if provider == null:
		return false
	var id: StringName = provider.provider_id()
	if id == &"" or _provider_ids.has(id):
		push_error(NotLightL10n.text("interaction.registry.duplicate_surface_provider", {"id": String(id)}))
		return false
	_provider_ids[id] = true
	if prepend:
		_providers.push_front(provider)
	else:
		_providers.append(provider)
	return true


func provider_for(screen: Control) -> InteractionSurfaceProvider:
	if screen == null:
		return null
	for provider: InteractionSurfaceProvider in _providers:
		if provider != null and provider.supports(screen):
			return provider
	return null


func provider_ids() -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for provider: InteractionSurfaceProvider in _providers:
		if provider != null:
			result.append(String(provider.provider_id()))
	return result
