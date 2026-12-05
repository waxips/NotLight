# SPDX-License-Identifier: GPL-3.0-or-later
class_name ResourceRenameController
extends Control

signal error_requested(message: String)
signal modal_state_changed(active: bool)

var _library: AssetLibraryService
var _note_repository: NoteRepository
var _dialog: NameDialog
var _pending_resource_id: String = ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialog = NameDialog.new()
	_dialog.submitted.connect(_on_submitted)
	_dialog.visibility_changed.connect(_on_visibility_changed)
	add_child(_dialog)


func configure(library: AssetLibraryService, note_repository: NoteRepository = null) -> void:
	_library = library
	_note_repository = note_repository


func is_open() -> bool:
	return _dialog != null and _dialog.visible


func open_resource(resource_id: String) -> bool:
	if _library == null or _dialog == null or is_open():
		return false
	var clean_id: String = resource_id.strip_edges()
	if clean_id.is_empty():
		return false
	var resource: Dictionary = _library.get_asset(clean_id)
	if resource.is_empty():
		return false
	_pending_resource_id = clean_id
	modal_state_changed.emit(true)
	_dialog.open_dialog(
		NotLightL10n.text("library.asset.rename_title"),
		NotLightL10n.text("library.asset.rename_help"),
		str(resource.get("display_name", NotLightL10n.text("library.resource"))),
		NotLightL10n.text("common.save")
	)
	return true


func cancel() -> void:
	if _dialog != null and _dialog.visible:
		_dialog.hide()
	_pending_resource_id = ""
	modal_state_changed.emit(false)


func _on_submitted(value: String) -> void:
	var resource_id: String = _pending_resource_id
	_pending_resource_id = ""
	if _library == null or resource_id.is_empty():
		modal_state_changed.emit(false)
		return
	var resource: Dictionary = _library.get_asset(resource_id)
	if resource.is_empty():
		modal_state_changed.emit(false)
		return
	var kind: int = int(resource.get("kind", AssetKinds.OTHER))
	var renamed: bool = false
	if kind == AssetKinds.NOTE and _note_repository != null and _note_repository.contains(resource_id):
		renamed = _note_repository.rename_note(resource_id, value)
		if not renamed:
			error_requested.emit(_note_repository.get_last_error())
	else:
		renamed = _library.rename_asset(resource_id, value)
		if not renamed:
			error_requested.emit(_library.get_last_error())
	modal_state_changed.emit(false)


func _on_visibility_changed() -> void:
	if _dialog != null and not _dialog.visible and not _pending_resource_id.is_empty():
		# NameDialog hides before `submitted`; defer cleanup so a real submission
		# keeps the pending ID until its handler runs.
		call_deferred("_finish_cancelled_dialog")


func _finish_cancelled_dialog() -> void:
	if _dialog != null and not _dialog.visible and not _pending_resource_id.is_empty():
		_pending_resource_id = ""
		modal_state_changed.emit(false)
