# SPDX-License-Identifier: GPL-3.0-or-later
class_name InteractionConfigCatalog
extends RefCounted

static var _repository: InteractionConfigRepository


static func reload_definitions() -> bool:
	var candidate: InteractionConfigRepository = InteractionConfigRepository.new()
	var loaded: bool = candidate.load_definitions()
	# Same fail-safe policy as Pie definitions: malformed experiments never throw
	# away an already valid motor language during a running session.
	if loaded or _repository == null:
		_repository = candidate
	return loaded


static func pie_motor() -> PieMotorConfig:
	var repository: InteractionConfigRepository = _definitions()
	return repository.pie_motor() if repository != null and repository.is_loaded() else PieMotorConfig.new()


static func decision_motor() -> DecisionGestureConfig:
	var repository: InteractionConfigRepository = _definitions()
	return repository.decision_motor() if repository != null and repository.is_loaded() else DecisionGestureConfig.new()


static func gesture_bindings() -> InteractionGestureBindings:
	var repository: InteractionConfigRepository = _definitions()
	return repository.gesture_bindings() if repository != null and repository.is_loaded() else InteractionGestureBindings.new()


static func feel_profile_values(profile_key: StringName) -> Dictionary:
	var repository: InteractionConfigRepository = _definitions()
	return repository.feel_profile_values(profile_key) if repository != null and repository.is_loaded() else {}


static func definition_errors() -> PackedStringArray:
	var repository: InteractionConfigRepository = _definitions()
	return repository.errors() if repository != null else PackedStringArray()


static func _definitions() -> InteractionConfigRepository:
	if _repository == null:
		reload_definitions()
	return _repository
