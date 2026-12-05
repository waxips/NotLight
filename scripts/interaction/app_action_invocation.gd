# SPDX-License-Identifier: GPL-3.0-or-later
class_name AppActionInvocation
extends RefCounted

var action_id: StringName = &""
var argument: String = ""
var context: InteractionContext


static func make(definition: AppActionDefinition, source_context: InteractionContext) -> AppActionInvocation:
	var result: AppActionInvocation = AppActionInvocation.new()
	if definition != null:
		result.action_id = definition.action_id
		result.argument = definition.argument
	if source_context != null:
		result.context = source_context.duplicate_snapshot()
	return result
