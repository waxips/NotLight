# SPDX-License-Identifier: GPL-3.0-or-later
class_name HandwrittenFormulaDraft
extends RefCounted

enum SourceDisposition {
	KEEP_STROKES,
	REPLACE_STROKES,
}

var expression: InkExpression = InkExpression.new()
var formula_record: Dictionary = {}
var source_stroke_ids: PackedInt64Array = PackedInt64Array()
var source_world_bounds: Rect2 = Rect2()
var target_world_position: Vector2 = Vector2.ZERO
var source_disposition: SourceDisposition = SourceDisposition.KEEP_STROKES


func has_source_strokes() -> bool:
	return not source_stroke_ids.is_empty()


func normalized_record() -> Dictionary:
	return FormulaRenderService.normalize_record(formula_record)


func is_valid() -> bool:
	return expression != null and not expression.is_empty() and not str(normalized_record().get("source_latex", "")).strip_edges().is_empty()


func duplicate_draft() -> HandwrittenFormulaDraft:
	var result: HandwrittenFormulaDraft = HandwrittenFormulaDraft.new()
	result.expression = expression.duplicate_expression() if expression != null else InkExpression.new()
	result.formula_record = formula_record.duplicate(true)
	result.source_stroke_ids = source_stroke_ids.duplicate()
	result.source_world_bounds = source_world_bounds
	result.target_world_position = target_world_position
	result.source_disposition = source_disposition
	return result
