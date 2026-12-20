# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightContentPlan
extends RefCounted

const MAX_LINKS: int = 20
const MAX_ITEM_CHARS: int = 1800
const MAX_LOCAL_ITEMS: int = 48
const MAX_LOCAL_TOTAL_CHARS: int = 24000
enum Layout { COLUMN, GRID, ROW }
var layout_mode: int = Layout.COLUMN
var card_style: bool = true
var items: Array[NotLightContentItem] = []
var links: Array[Vector2i] = []




func layout(runtime: BoardRuntime, anchor: Vector2) -> bool:
	if runtime == null or not anchor.is_finite() or items.is_empty():
		return false
	var relative: Array[Rect2] = []
	var cursor: Vector2 = Vector2.ZERO
	var area: Rect2 = Rect2()
	var row_height: float = 0.0
	var column_width: float = 600.0
	var rich_sizes: Dictionary = {}
	for item: NotLightContentItem in items:
		if item.kind in [&"document", &"table"]:
			var document: NotLightRichContent = NotLightRichContent.from_source(item.content)
			if document == null:
				return false
			document.apply_dimensions(item.dimensions)
			var rich_layout: NotLightRichLayout = NotLightRichLayout.new()
			rich_layout.build(document)
			rich_sizes[item] = rich_layout.extent
			column_width = maxf(column_width, rich_layout.extent.x + 40.0)
	var columns: int = 1 if layout_mode == Layout.COLUMN else (2 if layout_mode == Layout.GRID else mini(items.size(), 4))
	for index: int in range(items.size()):
		var item: NotLightContentItem = items[index]
		item.prepare_presentation(card_style)
		var bounds: Rect2 = Rect2(cursor, Vector2(560.0, 60.0))
		if item.kind == &"text":
			var width: float = clampf(TextLayoutUtils.estimate_text_width(item.rendered_text, TextBlockStore.DEFAULT_FONT_SIZE) + 32.0, 180.0, 560.0)
			bounds.size.x = width
			var record: Dictionary = item.text_record()
			bounds = TextLayoutUtils.fit_record_bounds(bounds, record)
		elif item.kind in [&"document", &"table"]:
			bounds.size = rich_sizes[item]
		else:
			# Reserve legible geometry; the renderer will compact the width using
			# the real texture. Fractions and aligned rows need extra height.
			var rows: int = 1 + item.content.count("\\\\")
			var height: float = clampf(110.0 + 65.0 * float(rows - 1) + (28.0 if item.content.contains("\\frac") or item.content.contains("\\int") else 0.0), 110.0, 460.0)
			bounds.size = Vector2(560.0, height)
		relative.append(bounds)
		area = bounds if area.size == Vector2.ZERO else area.merge(bounds)
		row_height = maxf(row_height, bounds.size.y)
		if (index + 1) % columns == 0:
			cursor = Vector2(0.0, cursor.y + row_height + 28.0)
			row_height = 0.0
		else:
			cursor.x += column_width
	# Try offsets in all directions rather than only the lower right. A broad
	# query is a fast empty-area check; if occupied, test individual blocks
	# so existing objects in layout gaps do not reject a valid plan.
	var stride: Vector2 = area.size + Vector2(100.0, 100.0)
	var offsets: Array[Vector2] = [Vector2.ZERO]
	for ring: int in range(1, 4):
		for direction: Vector2 in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP, Vector2(1.0, 1.0), Vector2(-1.0, 1.0), Vector2(1.0, -1.0), Vector2(-1.0, -1.0)]:
			offsets.append(direction * stride * float(ring))
	for step: Vector2 in offsets:
		var offset: Vector2 = anchor + step
		var candidate: Rect2 = Rect2(offset, area.size).grow(18.0)
		var free: bool = runtime.spatial_index.query_rect(candidate).is_empty()
		if not free:
			free = true
			for bounds: Rect2 in relative:
				if not runtime.spatial_index.query_rect(Rect2(bounds.position + offset, bounds.size).grow(18.0)).is_empty():
					free = false
					break
		if not free:
			continue
		for index: int in range(items.size()):
			items[index].bounds = Rect2(relative[index].position + offset, relative[index].size)
		return true
	return false


func is_space_free(runtime: BoardRuntime) -> bool:
	if runtime == null or items.is_empty():
		return false
	for item: NotLightContentItem in items:
		if not runtime.spatial_index.query_rect(item.bounds.grow(12.0)).is_empty():
			return false
	return true


static func connection_anchors(source: Rect2, target: Rect2) -> Vector2i:
	var delta: Vector2 = target.get_center() - source.get_center()
	if absf(delta.x) > absf(delta.y):
		return Vector2i(ConnectorGeometry.ANCHOR_RIGHT, ConnectorGeometry.ANCHOR_LEFT) if delta.x >= 0.0 else Vector2i(ConnectorGeometry.ANCHOR_LEFT, ConnectorGeometry.ANCHOR_RIGHT)
	return Vector2i(ConnectorGeometry.ANCHOR_BOTTOM, ConnectorGeometry.ANCHOR_TOP) if delta.y >= 0.0 else Vector2i(ConnectorGeometry.ANCHOR_TOP, ConnectorGeometry.ANCHOR_BOTTOM)


func world_bounds() -> Rect2:
	var result: Rect2 = Rect2()
	for item: NotLightContentItem in items:
		result = item.bounds if not result.has_area() else result.merge(item.bounds)
	return result
