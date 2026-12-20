# SPDX-License-Identifier: GPL-3.0-or-later
# Run from a separate empty project, never from the source checkout.
extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _fail(message: String) -> void:
	push_error(message)
	quit(1)

func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() != 2:
		_fail("Expected paths to exported PCK and demo manifest")
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	if not parsed is Dictionary:
		_fail("Invalid expected demo manifest")
		return
	var expected: Dictionary = parsed
	if not ProjectSettings.load_resource_pack(args[0], false):
		_fail("Unable to mount exported PCK")
		return
	var actual: PackedStringArray = PackedStringArray()
	var demo_dir: String = "res://demo_boards"
	if DirAccess.dir_exists_absolute(demo_dir):
		for filename: String in DirAccess.get_files_at(demo_dir):
			if filename.get_extension().to_lower() == "notlight-board":
				actual.append(filename)
	if actual.size() != expected.size():
		_fail("Wrong exported demo count: %d != %d" % [actual.size(), expected.size()])
		return
	for filename: String in actual:
		if not expected.has(filename) or FileAccess.get_sha256(demo_dir.path_join(filename)).to_lower() != str(expected[filename]).to_lower():
			_fail("Missing or changed exported demo: " + filename)
			return
	print("NotLight exported demo pack verified: %d board(s)." % actual.size())
	quit(0)
