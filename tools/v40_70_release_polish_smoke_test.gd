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
	NotLightL10n.initialize()
	var path: String = ProjectSettings.globalize_path("user://hub-folders-smoke-%d-%d" % [Time.get_ticks_usec(), randi()])
	DirAccess.make_dir_recursive_absolute(path)
	var repo: BoardRepository = BoardRepository.new()
	root.add_child(repo)
	check(repo.setup(path), "Repository setup")
	var board: Dictionary = repo.create_board("A")
	var board_id: String = str(board.get("id", ""))
	var folder: String = repo.create_board_folder("Math")
	check(not folder.is_empty() and not board_id.is_empty(), "Create board and folder")
	check(repo.create_board_folder("math").is_empty(), "Duplicate folder name rejected")
	check(repo.move_board_to_folder(board_id, folder), "Assign board")
	var reopened: BoardRepository = BoardRepository.new()
	root.add_child(reopened)
	check(reopened.setup(path), "Reopen storage")
	var data: Dictionary = reopened.get_board_folders()
	check(str((data.get("membership", {}) as Dictionary).get(board_id, "")) == folder, "Membership persisted")
	check(reopened.rename_board_folder(folder, "Physics"), "Rename folder")
	check(reopened.delete_board_folder(folder), "Delete folder")
	check(reopened.contains_board(board_id), "Folder deletion never deletes board")
	check((reopened.get_board_folders().get("membership", {}) as Dictionary).is_empty(), "Unfiled after deletion")
	check(reopened.delete_board(board_id), "Clean up board")
	repo.free()
	reopened.free()
	for filename: String in ["boards/board_folders.json", "boards/board_folders.json.bak", "index.json", "index.json.bak", "boards"]:
		DirAccess.remove_absolute(path.path_join(filename))
	DirAccess.remove_absolute(path)
	var runtime: BoardRuntime = BoardRuntime.new()
	var create: CreateModuleCommand = CreateModuleCommand.new(Rect2(0, 0, 640, 420), NotLightBoardSpaceContent.EMBEDDED_ID, 1, NotLightBoardSpaceContent.make_embedded(), "Old")
	check(runtime.commands.execute(create, runtime), "Create embedded board")
	var id: int = create.created_entity_id
	var state: Dictionary = runtime.model.modules.get_state(id)
	check(runtime.commands.execute(RenameEmbeddedBoardCommand.new(id, "Old", "New"), runtime), "Rename embedded board")
	check(runtime.model.modules.get_instance_title(id) == "New" and runtime.model.modules.get_state(id) == state, "Title only")
	check(runtime.commands.undo(runtime) and runtime.model.modules.get_instance_title(id) == "Old", "Undo rename")
	check(runtime.commands.redo(runtime) and runtime.model.modules.get_instance_title(id) == "New", "Redo rename")
	var restored: BoardRuntime = BoardRuntime.new()
	restored.load_document(runtime.write_document(BoardDocumentSchema.make_empty()))
	check(restored.model.modules.get_instance_title(id) == "New", "Title roundtrip")
	var settings: AppSettingsStore = AppSettingsStore.new()
	root.add_child(settings)
	settings.camera_sensitivity = 2.0
	settings.audio_master_volume = 0.4
	settings.board_root = "test-board-root"
	settings.reset_section("controls")
	check(is_equal_approx(settings.camera_sensitivity, AppSettingsStore.DEFAULT_CAMERA_SENSITIVITY), "Controls reset")
	check(is_equal_approx(settings.audio_master_volume, 0.4) and settings.board_root == "test-board-root", "Other sections unchanged")
	settings.custom_board_object_budget = 25000
	settings.show_ram = true
	settings.reset_section("performance", false)
	check(settings.custom_board_object_budget == 25000 and not settings.show_ram, "Locked tuning preserved; monitors reset")
	settings.free() # Do not let the settings debounce write to the real profile.
	if failures == 0: print("NotLight release polish smoke test passed.")
	quit(0 if failures == 0 else 1)
