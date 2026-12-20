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
	var bindings: InteractionGestureBindings = InteractionGestureBindings.new()
	check(DisplayServer.get_name() == "headless", "Release candidate smoke runs headless")
	for physical_key: Key in [KEY_SPACE, KEY_U, KEY_ESCAPE]:
		bindings.decision_trigger_key = physical_key
		check(bindings.decision_trigger_display_name() == OS.get_keycode_string(physical_key), "Headless key label falls back to physical key")
	var path: String = ProjectSettings.globalize_path("user://favorites-smoke-%d-%d" % [Time.get_ticks_usec(), randi()])
	DirAccess.make_dir_recursive_absolute(path)
	var repo: BoardRepository = BoardRepository.new()
	root.add_child(repo)
	check(repo.setup(path), "Repository setup")
	var id: String = str(repo.create_board("Board 2").get("id", ""))
	check(not id.is_empty() and repo.set_board_favorite(id, true), "Favorite saved")
	check(not repo.set_board_favorite("invalid-id", true), "Reject unknown board")
	var folder: String = repo.create_board_folder("Math")
	check(repo.move_board_to_folder(id, folder), "Move favorite to folder")
	var reopened: BoardRepository = BoardRepository.new()
	root.add_child(reopened)
	check(reopened.setup(path), "Reopen repository")
	check(bool((reopened.get_board_folders().get("favorites", {}) as Dictionary).get(id, false)), "Favorite persists across folder move and reopen")
	check(reopened.set_board_favorite(id, false), "Remove favorite")
	check(not (reopened.get_board_folders().get("favorites", {}) as Dictionary).has(id), "Favorite removed")
	check(reopened.set_board_favorite(id, true) and reopened.delete_board(id), "Delete favorite board")
	check(not (reopened.get_board_folders().get("favorites", {}) as Dictionary).has(id), "Delete cleans favorite")
	repo.free()
	reopened.free()
	for filename: String in ["boards/board_folders.json", "boards/board_folders.json.bak", "index.json", "index.json.bak", "boards"]:
		DirAccess.remove_absolute(path.path_join(filename))
	DirAccess.remove_absolute(path)
	var hub: HubScreen = HubScreen.new()
	var a: Dictionary = {"id": "a", "name": "Board 2", "created_at_unix": 2, "updated_at_unix": 1}
	var b: Dictionary = {"id": "b", "name": "Board 10", "created_at_unix": 1, "updated_at_unix": 2}
	hub._sort_mode = 0
	check(hub._sort_boards(b, a), "Recently modified first")
	hub._sort_mode = 1
	check(hub._sort_boards(a, b), "Recently created first")
	hub._sort_mode = 2
	check(hub._sort_boards(a, b), "Natural name order")
	hub._sort_mode = 3
	check(hub._sort_boards(b, a), "Reverse natural name order")
	hub.free()
	var about: ProjectAboutDialog = ProjectAboutDialog.new()
	var report: String = about._build_diagnostics_report()
	check(report.contains("NotLight: " + str(ProjectSettings.get_setting("application/config/version"))) and report.contains("Godot: ") and report.contains("GPU: "), "Diagnostic report contains runtime metadata")
	about.free()
	var optional: NotLightOptionalFeatures = NotLightOptionalFeatures.runtime()
	check(optional != null, "Optional feature autoload available at runtime")
	var settings_dialog: SettingsDialog = SettingsDialog.new()
	settings_dialog.theme = NotLightTheme.create_theme()
	root.add_child(settings_dialog)
	check(settings_dialog._optional_cards.size() == NotLightOptionalFeatures.IDS.size(), "Optional feature settings cards built")
	if optional != null:
		check(optional.changed.is_connected(settings_dialog._refresh_optional_page), "Settings listens to shared optional service")
	settings_dialog._refresh_optional_page(true)
	settings_dialog.free()
	if failures == 0: print("NotLight release candidate smoke test passed.")
	quit(0 if failures == 0 else 1)
