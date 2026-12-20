# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree

var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _run() -> void:
	var runtime: BoardRuntime = BoardRuntime.new()
	var a: CreateTextBlockCommand = CreateTextBlockCommand.new(Rect2(0, 0, 100, 40), "A")
	var b: CreateTextBlockCommand = CreateTextBlockCommand.new(Rect2(130, 90, 50, 60), "B")
	var c: CreateTextBlockCommand = CreateTextBlockCommand.new(Rect2(400, 180, 90, 80), "C")
	for command: BoardCommand in [a, b, c]:
		check(runtime.commands.execute(command, runtime), "Create alignment fixture")
	var ids: PackedInt64Array = PackedInt64Array([a.created_entity_id, b.created_entity_id, c.created_entity_id])
	var before: Array[Rect2] = []
	for id: int in ids: before.append(runtime.model.get_entity_bounds(id))
	runtime.selection.set_many(ids)
	check(BoardSpatialAlignment.execute(runtime, 0), "Align left")
	for id: int in ids:
		check(is_equal_approx(runtime.model.get_entity_bounds(id).position.x, 0.0), "Left edges coincide")
	check(runtime.commands.undo(runtime), "Align undo")
	for index: int in range(ids.size()): check(runtime.model.get_entity_bounds(ids[index]) == before[index], "Restore original transform")
	check(runtime.commands.redo(runtime), "Align redo")
	check(runtime.commands.undo(runtime), "Restore for distribution")
	check(BoardSpatialAlignment.execute(runtime, 6), "Horizontal distribution")
	var aa: Rect2 = runtime.model.get_entity_bounds(ids[0])
	var bb: Rect2 = runtime.model.get_entity_bounds(ids[1])
	var cc: Rect2 = runtime.model.get_entity_bounds(ids[2])
	check(is_equal_approx(bb.position.x - aa.end.x, cc.position.x - bb.end.x), "Equal horizontal gaps")
	check(runtime.commands.undo(runtime), "Distribution undo")
	check(BoardSpatialAlignment.execute(runtime, 7), "Vertical distribution")
	aa = runtime.model.get_entity_bounds(ids[0])
	bb = runtime.model.get_entity_bounds(ids[1])
	cc = runtime.model.get_entity_bounds(ids[2])
	check(is_equal_approx(bb.position.y - aa.end.y, cc.position.y - bb.end.y), "Equal vertical gaps")
	check(runtime.commands.undo(runtime), "Vertical distribution undo")
	var snap: Dictionary = BoardSpatialAlignment.snap(runtime, Rect2(126, 90, 50, 60), {ids[0]: true}, 1.0)
	var correction: Vector2 = snap["delta"]
	check(is_equal_approx(correction.x, 4.0), "Screen-space snapping")
	var guide_lines: PackedVector2Array = snap["lines"]
	check(guide_lines.size() == 4, "Two guide segments")
	var far_snap: Dictionary = BoardSpatialAlignment.snap(runtime, Rect2(126, 90, 50, 60), {}, 0.05)
	check(far_snap["delta"] == Vector2.ZERO, "Far zoom budget guard")
	var pair: PackedInt64Array = PackedInt64Array([ids[0], ids[1]])
	check(runtime.commands.execute(ChangeBoardGroupCommand.new(pair, 0), runtime), "Create group")
	runtime.selection.set_many(ids)
	check(BoardSpatialAlignment.units(runtime, ids).size() == 2, "Group is single unit")
	var relative: Vector2 = runtime.model.get_entity_bounds(ids[1]).position - runtime.model.get_entity_bounds(ids[0]).position
	check(BoardSpatialAlignment.execute(runtime, 5), "Align group and object")
	check(runtime.model.get_entity_bounds(ids[1]).position - runtime.model.get_entity_bounds(ids[0]).position == relative, "Preserve internal group geometry")
	check(runtime.commands.undo(runtime), "Group alignment undo")
	runtime.selection.set_many(PackedInt64Array([ids[0], ids[2]]))
	check(not BoardSpatialAlignment.execute(runtime, 0), "Reject partial group")
	runtime.selection.set_many(ids)
	runtime.set_entity_flags(ids[2], BoardTransformStore.FLAG_VISIBLE | BoardTransformStore.FLAG_LOCKED)
	check(not BoardSpatialAlignment.execute(runtime, 0), "Reject locked selection")
	if failures == 0: print("NotLight spatial alignment smoke test passed.")
	quit(0 if failures == 0 else 1)
