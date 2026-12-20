# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightSpatialContentCommand
extends BoardCommand

# The parent history sees a single reversible command. The new mini-board
# is created before originals are deleted; failure rolls back the creation.
var _plan: NotLightSpatialContentPlan
var _replace: bool
var _create: CreateModuleCommand
var _delete: DeleteEntitiesCommand
var created_entity_id: int = 0

func _init(plan: NotLightSpatialContentPlan, replace: bool, thumbnail: Image = null) -> void:
	label = NotLightL10n.text("transform.spatial_title")
	_plan = plan
	_replace = replace
	var state: Dictionary = plan.state_with_preview(thumbnail)
	var assets: PackedStringArray = BoardDocumentSchema.collect_asset_references(state.get("document", {}) as Dictionary)
	_create = CreateModuleCommand.new(plan.bounds, NotLightBoardSpaceContent.EMBEDDED_ID, 1, state, NotLightL10n.text("spaces.embedded"), assets)
	if replace:
		_delete = DeleteEntitiesCommand.new(plan.source_ids)

func execute(runtime: BoardRuntime) -> bool:
	if not _plan.is_current(runtime) or (_replace and not _plan.can_replace()) or not _plan.is_space_free(runtime, _create.bounds, _replace):
		return false
	runtime.begin_change_batch()
	if created_entity_id == 0:
		_create.z_order = runtime.model.get_max_z_order() + 1
	if not _create.execute(runtime):
		runtime.end_change_batch()
		return false
	if _replace and not _delete.execute(runtime):
		_create.undo(runtime)
		runtime.end_change_batch()
		return false
	created_entity_id = _create.created_entity_id
	_plan.child = null
	runtime.selection.set_single(created_entity_id)
	runtime.end_change_batch()
	return true

func undo(runtime: BoardRuntime) -> bool:
	if runtime == null or not runtime.model.modules.contains(created_entity_id) or not runtime.model.connectors.get_attached_connector_ids(created_entity_id).is_empty():
		return false
	runtime.begin_change_batch()
	if _replace and not _delete.undo(runtime):
		runtime.end_change_batch()
		return false
	if not _create.undo(runtime):
		if _replace:
			_delete.execute(runtime)
		runtime.end_change_batch()
		return false
	runtime.selection.set_many(_plan.source_ids, _plan.source_ids[0])
	runtime.end_change_batch()
	return true
