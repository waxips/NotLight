# SPDX-License-Identifier: GPL-3.0-or-later
class_name ResourcePreviewActionHandler
extends AppActionHandler


func handler_id() -> StringName:
	return &"resource_preview"


func handles(action_id: StringName) -> bool:
	match action_id:
		AppActionId.RESOURCE_PREVIEW_TOGGLE_PLAYBACK, AppActionId.RESOURCE_PREVIEW_TOGGLE_REPEAT, AppActionId.RESOURCE_PREVIEW_PDF_PREVIOUS, AppActionId.RESOURCE_PREVIEW_PDF_NEXT, AppActionId.RESOURCE_PREVIEW_PREVIOUS_RESOURCE, AppActionId.RESOURCE_PREVIEW_NEXT_RESOURCE, AppActionId.RESOURCE_PREVIEW_CLOSE:
			return true
	return false


func execute(invocation: AppActionInvocation, environment: AppActionEnvironment) -> AppActionResult:
	var preview: AssetPreviewOverlay = environment.active_resource_preview()
	if preview == null:
		return AppActionResult.failure("pie.error.action_unavailable")
	match invocation.action_id:
		AppActionId.RESOURCE_PREVIEW_TOGGLE_PLAYBACK:
			return _bool_result(preview.action_toggle_playback())
		AppActionId.RESOURCE_PREVIEW_TOGGLE_REPEAT:
			return _bool_result(preview.action_toggle_repeat())
		AppActionId.RESOURCE_PREVIEW_PDF_PREVIOUS:
			return _bool_result(preview.action_pdf_previous())
		AppActionId.RESOURCE_PREVIEW_PDF_NEXT:
			return _bool_result(preview.action_pdf_next())
		AppActionId.RESOURCE_PREVIEW_PREVIOUS_RESOURCE:
			return _bool_result(preview.action_resource_previous())
		AppActionId.RESOURCE_PREVIEW_NEXT_RESOURCE:
			return _bool_result(preview.action_resource_next())
		AppActionId.RESOURCE_PREVIEW_CLOSE:
			return _bool_result(preview.action_close())
	return AppActionResult.failure("pie.error.action_unavailable")
