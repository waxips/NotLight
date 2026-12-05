# SPDX-License-Identifier: GPL-3.0-or-later
class_name CreateFormulaFromStrokesCommand
extends BoardCommand

var create_formula: CreateFormulaCommand
var source_stroke_ids: PackedInt64Array = PackedInt64Array()
var replace_source: bool = false
var delete_sources: DeleteEntitiesCommand


func _init(formula_command: CreateFormulaCommand, stroke_ids: PackedInt64Array, replace: bool) -> void:
	label = NotLightL10n.text("handwriting.command.create_from_strokes")
	create_formula = formula_command
	source_stroke_ids = stroke_ids.duplicate()
	replace_source = replace and not source_stroke_ids.is_empty()
	delete_sources = DeleteEntitiesCommand.new(source_stroke_ids) if replace_source else null


func execute(runtime: BoardRuntime) -> bool:
	if runtime == null or create_formula == null:
		return false
	runtime.begin_change_batch()
	if not create_formula.execute(runtime):
		runtime.end_change_batch()
		return false
	if not replace_source:
		runtime.end_change_batch()
		return true
	if delete_sources != null and delete_sources.execute(runtime):
		runtime.end_change_batch()
		return true
	create_formula.undo(runtime)
	runtime.end_change_batch()
	return false


func undo(runtime: BoardRuntime) -> bool:
	if runtime == null or create_formula == null:
		return false
	runtime.begin_change_batch()
	var formula_removed: bool = create_formula.undo(runtime)
	var sources_restored: bool = not replace_source or (delete_sources != null and delete_sources.undo(runtime))
	runtime.end_change_batch()
	return formula_removed and sources_restored
