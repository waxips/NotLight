# SPDX-License-Identifier: GPL-3.0-or-later
class_name SchoolMathSystemSvgDecorator
extends RefCounted

## Adds one deterministic left brace to a brace-free MiTeX system SVG.
##
## MiTeX remains responsible for all mathematical glyphs/rows.  The system brace
## is deliberately a simple continuous vector stroke owned by NotLight, sized to
## the actual content area. This avoids TeX delimiter-extension artefacts while
## keeping the brace visually stable for 2..16 equations.

const MIN_ROWS: int = 2
const MAX_ROWS: int = 16
const MIN_MARGIN: float = 20.0
const MAX_MARGIN: float = 46.0


static func decorate_file(path: String, row_count: int, wrapper_padding_pt: float) -> bool:
	if row_count < MIN_ROWS or row_count > MAX_ROWS:
		return false
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var source: String = file.get_as_text()
	file.close()
	var decorated: String = decorate_svg(source, row_count, wrapper_padding_pt)
	if decorated.is_empty():
		return false
	file = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(decorated)
	file.close()
	return true


static func decorate_svg(source: String, row_count: int, wrapper_padding_pt: float) -> String:
	if row_count < MIN_ROWS or row_count > MAX_ROWS:
		return ""
	var root_start: int = source.find("<svg")
	if root_start < 0:
		return ""
	var root_end: int = source.find(">", root_start)
	if root_end < 0:
		return ""
	var root_tag: String = source.substr(root_start, root_end - root_start + 1)
	var view_box_text: String = _attribute_value(root_tag, "viewBox")
	var parts: PackedStringArray = view_box_text.split(" ", false)
	if parts.size() != 4:
		return ""
	var x: float = parts[0].to_float()
	var y: float = parts[1].to_float()
	var width: float = parts[2].to_float()
	var height: float = parts[3].to_float()
	if width <= 0.0 or height <= 0.0:
		return ""

	# Typst wrapper adds equal page + box padding around MiTeX.  Clamp the removal
	# so tiny formulas cannot collapse to a negative content box.
	var vertical_padding: float = minf(wrapper_padding_pt, height * 0.32)
	var content_top: float = y + vertical_padding
	var content_bottom: float = y + height - vertical_padding
	if content_bottom - content_top < 18.0:
		content_top = y + height * 0.10
		content_bottom = y + height * 0.90
	var content_height: float = content_bottom - content_top
	var margin: float = clampf(content_height * 0.42, MIN_MARGIN, MAX_MARGIN)
	var new_x: float = x - margin
	var new_width: float = width + margin
	root_tag = _replace_attribute(root_tag, "viewBox", "%.4f %.4f %.4f %.4f" % [new_x, y, new_width, height])

	var width_text: String = _attribute_value(root_tag, "width")
	if width_text.ends_with("pt"):
		var width_value: float = width_text.trim_suffix("pt").to_float()
		if width_value > 0.0:
			root_tag = _replace_attribute(root_tag, "width", "%.4fpt" % (width_value + margin))

	# A single continuous glyph-like centerline.  Endpoints and middle cusp face
	# the equations; the shaft bows left. This is intentionally much simpler than
	# the previous 4-segment curve, which could look like two detached mini-braces.
	var top: float = content_top + content_height * 0.015
	var bottom: float = content_bottom - content_height * 0.015
	var middle: float = (top + bottom) * 0.5
	var span: float = bottom - top
	var right_x: float = x - margin * 0.05
	var shaft_x: float = x - margin * 0.72
	var control_x: float = x - margin * 0.42
	var upper_shaft_end: float = middle - span * 0.16
	var lower_shaft_start: float = middle + span * 0.16
	var path_data: String = (
		"M %.4f %.4f "
		+ "C %.4f %.4f %.4f %.4f %.4f %.4f "
		+ "L %.4f %.4f "
		+ "C %.4f %.4f %.4f %.4f %.4f %.4f "
		+ "C %.4f %.4f %.4f %.4f %.4f %.4f "
		+ "L %.4f %.4f "
		+ "C %.4f %.4f %.4f %.4f %.4f %.4f"
	) % [
		right_x, top,
		control_x, top, shaft_x, top + span * 0.04, shaft_x, top + span * 0.16,
		shaft_x, upper_shaft_end,
		shaft_x, middle - span * 0.07, control_x, middle - span * 0.025, right_x, middle,
		control_x, middle + span * 0.025, shaft_x, middle + span * 0.07, shaft_x, lower_shaft_start,
		shaft_x, bottom - span * 0.16,
		shaft_x, bottom - span * 0.04, control_x, bottom, right_x, bottom,
	]
	var stroke_width: float = clampf(content_height * 0.045, 1.8, 3.2)
	var brace: String = "<path d=\"%s\" fill=\"none\" stroke=\"#FFFFFF\" stroke-width=\"%.4f\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/>" % [path_data, stroke_width]
	var rewritten: String = source.substr(0, root_start) + root_tag + source.substr(root_end + 1)
	var rewritten_root_end: int = rewritten.find(">", root_start)
	if rewritten_root_end < 0:
		return ""
	return rewritten.substr(0, rewritten_root_end + 1) + brace + rewritten.substr(rewritten_root_end + 1)


static func _attribute_value(tag: String, name: String) -> String:
	var marker: String = name + "=\""
	var start: int = tag.find(marker)
	if start < 0:
		return ""
	start += marker.length()
	var end: int = tag.find("\"", start)
	if end < 0:
		return ""
	return tag.substr(start, end - start)


static func _replace_attribute(tag: String, name: String, value: String) -> String:
	var marker: String = name + "=\""
	var start: int = tag.find(marker)
	if start < 0:
		return tag
	var value_start: int = start + marker.length()
	var end: int = tag.find("\"", value_start)
	if end < 0:
		return tag
	return tag.substr(0, value_start) + value + tag.substr(end)
