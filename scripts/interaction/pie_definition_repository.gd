# SPDX-License-Identifier: GPL-3.0-or-later
class_name PieDefinitionRepository
extends RefCounted

const ACTIONS_PATH: String = "res://config/pie/actions.json"
const CONTEXTS_PATH: String = "res://config/pie/contexts.json"
const ACTIONS_SCHEMA: String = "notlight.pie.actions"
const CONTEXTS_SCHEMA: String = "notlight.pie.contexts"
const SUPPORTED_VERSION: int = 1

var _actions: Array[PieActionSpec] = []
var _contexts: Array[PieContextSpec] = []
var _errors: PackedStringArray = PackedStringArray()
var _loaded: bool = false


func load_definitions() -> bool:
	_actions.clear()
	_contexts.clear()
	_errors = PackedStringArray()
	_loaded = false
	if not _load_actions():
		return false
	if not _load_contexts():
		return false
	if not _validate_references():
		return false
	_loaded = true
	return true


func is_loaded() -> bool:
	return _loaded


func errors() -> PackedStringArray:
	return _errors.duplicate()


func action_spec(action_id: StringName) -> PieActionSpec:
	for spec: PieActionSpec in _actions:
		if spec.action_id == action_id:
			return spec
	return null


func context_spec(surface_key: StringName) -> PieContextSpec:
	for spec: PieContextSpec in _contexts:
		if spec.surface_key == surface_key:
			return spec
	return null


func _load_actions() -> bool:
	var root: Dictionary = _read_json_object(ACTIONS_PATH)
	if root.is_empty():
		return false
	if str(root.get("schema", "")) != ACTIONS_SCHEMA or int(root.get("version", -1)) != SUPPORTED_VERSION:
		_fail(NotLightL10n.text("pie.definition.invalid_actions_schema", {"path": ACTIONS_PATH}))
		return false
	var raw_actions: Variant = root.get("actions", [])
	if raw_actions is not Array:
		_fail(NotLightL10n.text("pie.definition.actions_array_required"))
		return false
	var actions_array: Array = raw_actions as Array
	for raw: Variant in actions_array:
		if raw is not Dictionary:
			_fail(NotLightL10n.text("pie.definition.action_object_required"))
			continue
		var source: Dictionary = raw as Dictionary
		var spec: PieActionSpec = PieActionSpec.new()
		spec.action_id = StringName(str(source.get("id", "")).strip_edges())
		spec.label_key = str(source.get("label_key", "")).strip_edges()
		spec.icon_path = str(source.get("icon", "")).strip_edges()
		spec.destructive = bool(source.get("destructive", false))
		spec.submenu_style = _submenu_style_from_string(str(source.get("submenu_style", "auto")), spec.action_id)
		spec.availability_rule = _availability_rule_from_string(str(source.get("availability", "")), spec.action_id)
		spec.label_policy = _label_policy_from_string(str(source.get("label_policy", "")), spec.action_id)
		spec.dynamic_children = _dynamic_children_from_string(str(source.get("dynamic_children", "")), spec.action_id)
		var raw_children: Variant = source.get("children", [])
		if raw_children is Array:
			var children_array: Array = raw_children as Array
			for raw_child: Variant in children_array:
				var child_id: StringName = StringName(str(raw_child).strip_edges())
				if not child_id.is_empty():
					spec.child_action_ids.append(child_id)
		if spec.action_id.is_empty():
			_fail(NotLightL10n.text("pie.definition.action_id_required"))
			continue
		if action_spec(spec.action_id) != null:
			_fail(NotLightL10n.text("pie.definition.duplicate_action", {"id": String(spec.action_id)}))
			continue
		if spec.label_key.is_empty():
			_fail(NotLightL10n.text("pie.definition.label_key_required", {"id": String(spec.action_id)}))
			continue
		if not spec.icon_path.is_empty() and not ResourceLoader.exists(spec.icon_path):
			_fail(NotLightL10n.text("pie.definition.icon_missing", {"id": String(spec.action_id), "path": spec.icon_path}))
			continue
		_actions.append(spec)
	return _errors.is_empty()


func _load_contexts() -> bool:
	var root: Dictionary = _read_json_object(CONTEXTS_PATH)
	if root.is_empty():
		return false
	if str(root.get("schema", "")) != CONTEXTS_SCHEMA or int(root.get("version", -1)) != SUPPORTED_VERSION:
		_fail(NotLightL10n.text("pie.definition.invalid_contexts_schema", {"path": CONTEXTS_PATH}))
		return false
	var raw_contexts: Variant = root.get("contexts", [])
	if raw_contexts is not Array:
		_fail(NotLightL10n.text("pie.definition.contexts_array_required"))
		return false
	var contexts_array: Array = raw_contexts as Array
	for raw: Variant in contexts_array:
		if raw is not Dictionary:
			_fail(NotLightL10n.text("pie.definition.context_object_required"))
			continue
		var source: Dictionary = raw as Dictionary
		var spec: PieContextSpec = PieContextSpec.new()
		spec.surface_key = StringName(str(source.get("surface", "")).strip_edges())
		if spec.surface_key.is_empty():
			_fail(NotLightL10n.text("pie.definition.surface_required"))
			continue
		if context_spec(spec.surface_key) != null:
			_fail(NotLightL10n.text("pie.definition.duplicate_surface", {"surface": String(spec.surface_key)}))
			continue
		var raw_items: Variant = source.get("items", [])
		if raw_items is not Array:
			_fail(NotLightL10n.text("pie.definition.items_array_required", {"surface": String(spec.surface_key)}))
			continue
		var used_slots: PackedInt32Array = PackedInt32Array()
		var items_array: Array = raw_items as Array
		for raw_item: Variant in items_array:
			if raw_item is not Dictionary:
				_fail(NotLightL10n.text("pie.definition.item_object_required", {"surface": String(spec.surface_key)}))
				continue
			var item_source: Dictionary = raw_item as Dictionary
			var entry: PieContextEntry = PieContextEntry.new()
			entry.action_id = StringName(str(item_source.get("action", "")).strip_edges())
			entry.slot = int(item_source.get("slot", -1))
			if entry.action_id.is_empty() or entry.slot < 0 or entry.slot > 7:
				_fail(NotLightL10n.text("pie.definition.invalid_context_item", {"surface": String(spec.surface_key)}))
				continue
			if used_slots.has(entry.slot):
				_fail(NotLightL10n.text("pie.definition.duplicate_slot", {"slot": entry.slot, "surface": String(spec.surface_key)}))
				continue
			used_slots.append(entry.slot)
			spec.entries.append(entry)
		_contexts.append(spec)
	return _errors.is_empty()


func _validate_references() -> bool:
	for context: PieContextSpec in _contexts:
		for entry: PieContextEntry in context.entries:
			if action_spec(entry.action_id) == null:
				_fail(NotLightL10n.text("pie.definition.unknown_context_action", {"surface": String(context.surface_key), "id": String(entry.action_id)}))
	for action: PieActionSpec in _actions:
		for child_id: StringName in action.child_action_ids:
			var child: PieActionSpec = action_spec(child_id)
			if child == null:
				_fail(NotLightL10n.text("pie.definition.unknown_group_child", {"group": String(action.action_id), "id": String(child_id)}))
			elif child.has_children():
				_fail(NotLightL10n.text("pie.definition.nested_submenu", {"group": String(action.action_id), "id": String(child_id)}))
	return _errors.is_empty()


func _read_json_object(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		_fail(NotLightL10n.text("pie.definition.file_open_failed", {"path": path}))
		return {}
	var text: String = file.get_as_text()
	file.close()
	var parser: JSON = JSON.new()
	var error: Error = parser.parse(text)
	if error != OK:
		_fail(NotLightL10n.text("pie.definition.file_parse_failed", {"path": path, "line": parser.get_error_line(), "error": parser.get_error_message()}))
		return {}
	var data: Variant = parser.data
	if data is not Dictionary:
		_fail(NotLightL10n.text("pie.definition.root_object_required", {"path": path}))
		return {}
	return data as Dictionary


func _submenu_style_from_string(value: String, action_id: StringName) -> AppActionDefinition.SubmenuStyle:
	match value.strip_edges().to_lower():
		"", "auto":
			return AppActionDefinition.SubmenuStyle.AUTO
		"side":
			return AppActionDefinition.SubmenuStyle.SIDE
		"half":
			return AppActionDefinition.SubmenuStyle.HALF
		_:
			_fail(NotLightL10n.text("pie.definition.unknown_submenu_style", {"id": String(action_id), "value": value}))
			return AppActionDefinition.SubmenuStyle.AUTO


func _availability_rule_from_string(value: String, action_id: StringName) -> PieActionSpec.AvailabilityRule:
	match value.strip_edges().to_lower():
		"", "always":
			return PieActionSpec.AvailabilityRule.ALWAYS
		"recent_boards":
			return PieActionSpec.AvailabilityRule.RECENT_BOARDS
		"selected_resource":
			return PieActionSpec.AvailabilityRule.SELECTED_RESOURCE
		"selected_resource_hash":
			return PieActionSpec.AvailabilityRule.SELECTED_RESOURCE_HASH
		"selected_module":
			return PieActionSpec.AvailabilityRule.SELECTED_MODULE
		"selected_note":
			return PieActionSpec.AvailabilityRule.SELECTED_NOTE
		"board_selection":
			return PieActionSpec.AvailabilityRule.BOARD_SELECTION
		"board_stroke_selection":
			return PieActionSpec.AvailabilityRule.BOARD_STROKE_SELECTION
		"board_math_ink_selection":
			return PieActionSpec.AvailabilityRule.BOARD_MATH_INK_SELECTION
		"board_movable_selection":
			return PieActionSpec.AvailabilityRule.BOARD_MOVABLE_SELECTION
		"board_primary_media":
			return PieActionSpec.AvailabilityRule.BOARD_PRIMARY_MEDIA
		"board_primary_text":
			return PieActionSpec.AvailabilityRule.BOARD_PRIMARY_TEXT
		"board_single_rotatable":
			return PieActionSpec.AvailabilityRule.BOARD_SINGLE_ROTATABLE
		"board_single_scalable":
			return PieActionSpec.AvailabilityRule.BOARD_SINGLE_SCALABLE
		"board_primary_playable":
			return PieActionSpec.AvailabilityRule.BOARD_PRIMARY_PLAYABLE
		"board_active_media_player":
			return PieActionSpec.AvailabilityRule.BOARD_ACTIVE_MEDIA_PLAYER
		"board_active_playable":
			return PieActionSpec.AvailabilityRule.BOARD_ACTIVE_PLAYABLE
		"board_primary_video":
			return PieActionSpec.AvailabilityRule.BOARD_PRIMARY_VIDEO
		"board_primary_pdf":
			return PieActionSpec.AvailabilityRule.BOARD_PRIMARY_PDF
		"board_pdf_previous":
			return PieActionSpec.AvailabilityRule.BOARD_PDF_PREVIOUS
		"board_pdf_next":
			return PieActionSpec.AvailabilityRule.BOARD_PDF_NEXT
		"board_pdf_multipage":
			return PieActionSpec.AvailabilityRule.BOARD_PDF_MULTIPAGE
		"formula_reference_entry":
			return PieActionSpec.AvailabilityRule.FORMULA_REFERENCE_ENTRY
		"formula_semantic_math":
			return PieActionSpec.AvailabilityRule.FORMULA_SEMANTIC_MATH
		"formula_solvable":
			return PieActionSpec.AvailabilityRule.FORMULA_SOLVABLE
		"formula_evaluable":
			return PieActionSpec.AvailabilityRule.FORMULA_EVALUABLE
		"formula_compute_has_result":
			return PieActionSpec.AvailabilityRule.FORMULA_COMPUTE_HAS_RESULT
		"formula_compute_can_place":
			return PieActionSpec.AvailabilityRule.FORMULA_COMPUTE_CAN_PLACE
		"formula_compute_can_replace":
			return PieActionSpec.AvailabilityRule.FORMULA_COMPUTE_CAN_REPLACE
		"formula_compute_busy":
			return PieActionSpec.AvailabilityRule.FORMULA_COMPUTE_BUSY
		"formula_compute_not_busy":
			return PieActionSpec.AvailabilityRule.FORMULA_COMPUTE_NOT_BUSY
		"resource_preview_playback":
			return PieActionSpec.AvailabilityRule.RESOURCE_PREVIEW_PLAYBACK
		"resource_preview_repeat":
			return PieActionSpec.AvailabilityRule.RESOURCE_PREVIEW_REPEAT
		"resource_preview_pdf_previous":
			return PieActionSpec.AvailabilityRule.RESOURCE_PREVIEW_PDF_PREVIOUS
		"resource_preview_pdf_next":
			return PieActionSpec.AvailabilityRule.RESOURCE_PREVIEW_PDF_NEXT
		"resource_preview_previous_resource":
			return PieActionSpec.AvailabilityRule.RESOURCE_PREVIEW_PREVIOUS_RESOURCE
		"resource_preview_next_resource":
			return PieActionSpec.AvailabilityRule.RESOURCE_PREVIEW_NEXT_RESOURCE
		"resource_can_add_to_board":
			return PieActionSpec.AvailabilityRule.RESOURCE_CAN_ADD_TO_BOARD
		"spatial_selected_resource":
			return PieActionSpec.AvailabilityRule.SPATIAL_SELECTED_RESOURCE
		"spatial_focus":
			return PieActionSpec.AvailabilityRule.SPATIAL_FOCUS
		"notes_graph_active":
			return PieActionSpec.AvailabilityRule.NOTES_GRAPH_ACTIVE
		"notes_multiple_tabs":
			return PieActionSpec.AvailabilityRule.NOTES_MULTIPLE_TABS
		"context_history_undo":
			return PieActionSpec.AvailabilityRule.CONTEXT_HISTORY_UNDO
		"context_history_redo":
			return PieActionSpec.AvailabilityRule.CONTEXT_HISTORY_REDO
		"graph_global_scope":
			return PieActionSpec.AvailabilityRule.GRAPH_GLOBAL_SCOPE
		"graph_local_scope":
			return PieActionSpec.AvailabilityRule.GRAPH_LOCAL_SCOPE
		"graph_local_scope_target":
			return PieActionSpec.AvailabilityRule.GRAPH_LOCAL_SCOPE_TARGET
		"graph_local_depth_1":
			return PieActionSpec.AvailabilityRule.GRAPH_LOCAL_DEPTH_1
		"graph_local_depth_2":
			return PieActionSpec.AvailabilityRule.GRAPH_LOCAL_DEPTH_2
		"graph_local_depth_3":
			return PieActionSpec.AvailabilityRule.GRAPH_LOCAL_DEPTH_3
		"handwriting_has_ink":
			return PieActionSpec.AvailabilityRule.HANDWRITING_HAS_INK
		"handwriting_can_recognize":
			return PieActionSpec.AvailabilityRule.HANDWRITING_CAN_RECOGNIZE
		"handwriting_can_commit":
			return PieActionSpec.AvailabilityRule.HANDWRITING_CAN_COMMIT
		"handwriting_has_source_strokes":
			return PieActionSpec.AvailabilityRule.HANDWRITING_HAS_SOURCE_STROKES
		"feed_has_video":
			return PieActionSpec.AvailabilityRule.FEED_HAS_VIDEO
		"video_resource":
			return PieActionSpec.AvailabilityRule.VIDEO_RESOURCE
		"video_extractable_resource":
			return PieActionSpec.AvailabilityRule.VIDEO_EXTRACTABLE_RESOURCE
		"feed_can_navigate":
			return PieActionSpec.AvailabilityRule.FEED_CAN_NAVIGATE
		"extract_frame_mode":
			return PieActionSpec.AvailabilityRule.EXTRACT_FRAME_MODE
		"extract_clip_mode":
			return PieActionSpec.AvailabilityRule.EXTRACT_CLIP_MODE
		"extract_can_execute":
			return PieActionSpec.AvailabilityRule.EXTRACT_CAN_EXECUTE
		"extract_no_result":
			return PieActionSpec.AvailabilityRule.EXTRACT_NO_RESULT
		"extract_has_result":
			return PieActionSpec.AvailabilityRule.EXTRACT_HAS_RESULT
		"extract_can_place_result":
			return PieActionSpec.AvailabilityRule.EXTRACT_CAN_PLACE_RESULT
		_:
			_fail(NotLightL10n.text("pie.definition.unknown_availability", {"rule": value, "id": String(action_id)}))
			return PieActionSpec.AvailabilityRule.ALWAYS


func _label_policy_from_string(value: String, action_id: StringName) -> PieActionSpec.LabelPolicy:
	match value.strip_edges().to_lower():
		"":
			return PieActionSpec.LabelPolicy.DEFAULT
		"board_selection_copy":
			return PieActionSpec.LabelPolicy.BOARD_SELECTION_COPY
		"board_selection_context":
			return PieActionSpec.LabelPolicy.BOARD_SELECTION_CONTEXT
		"board_context_tools":
			return PieActionSpec.LabelPolicy.BOARD_CONTEXT_TOOLS
		"board_media_playback":
			return PieActionSpec.LabelPolicy.BOARD_MEDIA_PLAYBACK
		"board_media_repeat":
			return PieActionSpec.LabelPolicy.BOARD_MEDIA_REPEAT
		"board_media_fullscreen":
			return PieActionSpec.LabelPolicy.BOARD_MEDIA_FULLSCREEN
		"resource_preview_repeat":
			return PieActionSpec.LabelPolicy.RESOURCE_PREVIEW_REPEAT
		"spatial_focus_activate":
			return PieActionSpec.LabelPolicy.SPATIAL_FOCUS_ACTIVATE
		"spatial_back":
			return PieActionSpec.LabelPolicy.SPATIAL_BACK
		"handwriting_recognize":
			return PieActionSpec.LabelPolicy.HANDWRITING_RECOGNIZE
		"handwriting_disposition":
			return PieActionSpec.LabelPolicy.HANDWRITING_DISPOSITION
		"feed_playback":
			return PieActionSpec.LabelPolicy.FEED_PLAYBACK
		"feed_like":
			return PieActionSpec.LabelPolicy.FEED_LIKE
		"extract_playback":
			return PieActionSpec.LabelPolicy.EXTRACT_PLAYBACK
		_:
			_fail(NotLightL10n.text("pie.definition.unknown_label_policy", {"value": value, "id": String(action_id)}))
			return PieActionSpec.LabelPolicy.DEFAULT


func _dynamic_children_from_string(value: String, action_id: StringName) -> PieActionSpec.DynamicChildren:
	match value.strip_edges().to_lower():
		"":
			return PieActionSpec.DynamicChildren.NONE
		"recent_boards":
			return PieActionSpec.DynamicChildren.RECENT_BOARDS
		"board_selection_context":
			return PieActionSpec.DynamicChildren.BOARD_SELECTION_CONTEXT
		"board_context_tools":
			return PieActionSpec.DynamicChildren.BOARD_CONTEXT_TOOLS
		_:
			_fail(NotLightL10n.text("pie.definition.unknown_dynamic_children", {"value": value, "id": String(action_id)}))
			return PieActionSpec.DynamicChildren.NONE


func _fail(message: String) -> void:
	_errors.append(message)
	push_error(message)
