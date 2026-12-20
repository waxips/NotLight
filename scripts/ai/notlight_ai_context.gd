# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightAiContext
extends RefCounted

# Small explicit snapshots: no paths, binary assets, OCR or hidden files.
enum Scope { NONE, SELECTION, VIEWPORT, BOARD }
const MAX_ENTITIES: int = 60
const MAX_SCAN: int = 1600
const MAX_JSON_CHARS: int = 16000
const MAX_CONTENT_CHARS: int = 1800


static func capture(runtime: BoardRuntime, scope: int, viewport: Rect2, light: bool = false) -> Dictionary:
	if runtime == null or scope == Scope.NONE:
		return {"scope": "none", "entities": [], "truncated": false}
	var ids: PackedInt64Array = PackedInt64Array()
	var scope_name: String = "selection"
	match scope:
		Scope.SELECTION:
			ids = runtime.selection.get_selected_ids()
		Scope.VIEWPORT:
			scope_name = "viewport"
			ids = runtime.spatial_index.query_rect(viewport)
		Scope.BOARD:
			scope_name = "board_sample"
			ids = runtime.model.transforms.entity_ids
		_:
			return {"scope": "none", "entities": [], "truncated": false}
	var max_entities: int = 12 if light else MAX_ENTITIES
	var max_chars: int = 3000 if light else MAX_JSON_CHARS
	var max_content: int = 900 if light else MAX_CONTENT_CHARS
	var max_links: int = 16 if light else 80
	var records: Array[Dictionary] = []
	var included: Dictionary = {}
	var used_chars: int = 0
	var clipped: bool = ids.size() > MAX_SCAN
	var model: BoardModel = runtime.model
	# Prioritize text/formula, then geometry/media metadata. Connections are
	# included only between objects actually exposed in the snapshot.
	for pass_index: int in range(2):
		for index: int in range(mini(ids.size(), MAX_SCAN)):
			var entity_id: int = ids[index]
			if not model.contains(entity_id) or not model.transforms.is_visible(entity_id):
				continue
			var type_id: StringName = model.get_entity_type(entity_id)
			if type_id == BoardEntityTypes.CONNECTOR:
				continue
			var primary: bool = type_id == BoardEntityTypes.TEXT or type_id == BoardEntityTypes.FORMULA or (type_id == BoardEntityTypes.MODULE and (NotLightRichContent.is_builtin(model.modules.get_module_id(entity_id)) or model.modules.get_module_id(entity_id) == NotLightVisualObjects.GRAPH_ID))
			if primary != (pass_index == 0):
				continue
			if records.size() >= max_entities:
				clipped = true
				break
			var bounds: Rect2 = model.get_entity_bounds(entity_id)
			var record: Dictionary = {"id": str(entity_id), "type": str(type_id), "bounds": [bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y]}
			var content: String = ""
			if type_id == BoardEntityTypes.TEXT:
				content = model.text_blocks.get_text(entity_id)
			elif type_id == BoardEntityTypes.FORMULA:
				content = model.formulas.get_source(entity_id)
			elif type_id == BoardEntityTypes.IMAGE:
				content = model.images.get_instance_title(entity_id)
			elif type_id == BoardEntityTypes.PDF:
				content = model.pdfs.get_instance_title(entity_id)
				record["page"] = model.pdfs.get_page_index(entity_id) + 1
			elif type_id == BoardEntityTypes.MODULE:
				var module_id: String = model.modules.get_module_id(entity_id)
				if NotLightRichContent.is_builtin(module_id):
					content = NotLightRichContent.source_from_state(model.modules.get_state(entity_id))
					record["type"] = "table" if module_id == NotLightRichContent.TABLE_ID else "document"
				elif module_id == NotLightVisualObjects.GRAPH_ID:
					content = str(model.modules.get_state(entity_id).get("expression", ""))
					record["type"] = "function_graph"
				elif module_id == NotLightVisualObjects.TIMELINE_ID:
					content = JSON.stringify(model.modules.get_state(entity_id))
					record["type"] = "timeline"
				elif module_id == NotLightVisualObjects.CHART_ID:
					content = JSON.stringify(model.modules.get_state(entity_id))
					record["type"] = "chart"
				elif module_id == NotLightVisualObjects.CHESS_ID:
					content = str(model.modules.get_state(entity_id).get("fen", ""))
					record["type"] = "chess_position"
				elif module_id == NotLightVisualObjects.STEREOMETRY_ID:
					content = JSON.stringify(model.modules.get_state(entity_id))
					record["type"] = "stereometry"
				elif module_id == NotLightVisualObjects.GEOMETRY_ID:
					content = JSON.stringify(model.modules.get_state(entity_id))
					record["type"] = "geometry"
				elif module_id == NotLightVisualObjects.SHAPE_ID:
					content = str(model.modules.get_state(entity_id).get("kind", ""))
					record["type"] = "vector_shape"
				else:
					content = model.modules.get_instance_title(entity_id)
			if content.length() > max_content:
				clipped = true
			if not content.is_empty():
				record["content"] = content.left(max_content)
			var cost: int = JSON.stringify(record).length() + 1
			if used_chars + cost > max_chars:
				clipped = true
				continue
			records.append(record)
			included[entity_id] = true
			used_chars += cost
	var links: Array[Dictionary] = []
	var seen: Dictionary = {}
	for entity_key: Variant in included:
		var attached: PackedInt64Array = model.connectors.get_attached_connector_ids(int(entity_key))
		for index: int in range(mini(attached.size(), 128)):
			var connector_id: int = attached[index]
			if links.size() >= max_links:
				clipped = true
				break
			if seen.has(connector_id):
				continue
			seen[connector_id] = true
			var source_id: int = model.connectors.get_source_entity_id(connector_id)
			var target_id: int = model.connectors.get_target_entity_id(connector_id)
			if included.has(source_id) and included.has(target_id) and model.transforms.is_visible(connector_id):
				links.append({"source": str(source_id), "target": str(target_id)})
	return {"scope": scope_name, "entities": records, "connections": links, "truncated": clipped}
