# SPDX-License-Identifier: GPL-3.0-or-later
class_name ControlLayoutWarmup
extends RefCounted

# Container layout in Godot is finalized on process-frame boundaries. Generated
# dialogs therefore need to participate in layout while visually transparent;
# hiding them with `visible = false` prevents the very container passes that are
# supposed to settle wrapped labels and cached minimum sizes.
const DEFAULT_FRAME_COUNT: int = 2

var _generation: int = 0


func cancel() -> void:
	_generation += 1


func schedule(
	owner: Node,
	callback: Callable,
	frame_count: int = DEFAULT_FRAME_COUNT,
	frame_callback: Callable = Callable()
) -> void:
	_generation += 1
	var generation: int = _generation
	_schedule_next_frame(owner, callback, frame_callback, maxi(1, frame_count), generation)


func _schedule_next_frame(
	owner: Node,
	callback: Callable,
	frame_callback: Callable,
	frames_left: int,
	generation: int
) -> void:
	if generation != _generation or owner == null or not is_instance_valid(owner) or not owner.is_inside_tree():
		return
	var tree: SceneTree = owner.get_tree()
	if tree == null:
		return
	tree.process_frame.connect(
		_on_process_frame.bind(owner, callback, frame_callback, frames_left, generation),
		CONNECT_ONE_SHOT
	)


func _on_process_frame(
	owner: Node,
	callback: Callable,
	frame_callback: Callable,
	frames_left: int,
	generation: int
) -> void:
	if generation != _generation or owner == null or not is_instance_valid(owner) or not owner.is_inside_tree():
		return
	if frame_callback.is_valid():
		frame_callback.call()
	if frames_left > 1:
		_schedule_next_frame(owner, callback, frame_callback, frames_left - 1, generation)
		return
	if callback.is_valid():
		callback.call()


static func refresh_layout_tree(root: Node) -> void:
	if root == null or not is_instance_valid(root):
		return
	# Recompute bottom-up so wrapped labels invalidate their cached minimum height
	# before parent Containers solve the next frame. update_minimum_size() and
	# Container.queue_sort() are both Godot 4.4 APIs.
	for child: Node in root.get_children():
		ControlLayoutWarmup.refresh_layout_tree(child)
	if root is Control:
		var control: Control = root as Control
		control.update_minimum_size()
	if root is Container:
		var container: Container = root as Container
		container.queue_sort()


# Preserve the exact outer extent while honoring a Container's intrinsic minimum.
# A large card can also cap its logical render size without rescaling its data.
static func bounded_scale(extent: Vector2, minimum: Vector2, maximum: Vector2 = Vector2.ZERO) -> float:
	var safe_extent: Vector2 = extent.max(Vector2.ONE)
	var safe_minimum: Vector2 = minimum.max(Vector2.ONE)
	var factor: float = minf(1.0, minf(safe_extent.x / safe_minimum.x, safe_extent.y / safe_minimum.y))
	if factor >= 1.0 and maximum.x > 0.0 and maximum.y > 0.0:
		var cap: Vector2 = maximum.max(safe_minimum)
		var desired: float = maxf(1.0, maxf(safe_extent.x / cap.x, safe_extent.y / cap.y))
		factor = minf(desired, minf(safe_extent.x / safe_minimum.x, safe_extent.y / safe_minimum.y))
	return factor
