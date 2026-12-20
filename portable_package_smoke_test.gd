# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree

var _test_root: String = ""
var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if not NotLightL10n.initialize():
		push_error("Portable smoke localization initialization failed")
		quit(1)
		return
	_test_root = "user://notlight_portable_package_smoke_%d_%d" % [Time.get_ticks_msec(), randi()]
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_test_root)) != OK:
		push_error("Portable smoke root setup failed")
		quit(1)
		return
	_test_stream_container_roundtrip()
	_test_blob_store_repairs_corrupt_content_addressed_file()
	_test_multimedia_board_catalog()
	if not _delete_directory_recursive(_test_root):
		_failures += 1
		push_error("Portable smoke cleanup failed")
	if _failures > 0:
		quit(1)
		return
	print("NotLight portable package and blob-integrity smoke test passed.")
	quit(0)


# Export through the real repository and catalog. Media bytes are opaque to
# the portable service. Decoder tests belong to the runtime suite.
func _fixture_asset(library: AssetLibraryService, kind: int, extension: String) -> String:
	var data: PackedByteArray = ("portable fixture " + extension).to_utf8_buffer()
	var temp: String = library.blobs.make_temp_path(AssetId.make_temporary_id("portable"))
	_write_bytes(temp, data)
	var digest: String = FileAccess.get_sha256(temp)
	var blob: Dictionary = library.blobs.commit_temp(temp, digest, extension)
	_check(not blob.is_empty(), "fixture blob commit failed")
	var id: String = AssetId.make_uuid()
	_check(library.register_managed_asset({
		"id": id, "kind": kind, "display_name": "Fixture " + extension,
		"original_filename": "fixture." + extension, "extension": extension,
		"hash_sha256": digest, "blob_relpath": blob["relative_path"],
		"byte_size": data.size(), "folder_id": "", "metadata": {},
		"created_at_unix": 1, "imported_at_unix": 1,
	}), "fixture asset registration failed")
	return id


func _export_fixture(path: String) -> void:
	var repo: BoardRepository = BoardRepository.new()
	var library: AssetLibraryService = AssetLibraryService.new()
	var notes: NoteRepository = NoteRepository.new()
	var service: NotLightPortablePackageService = NotLightPortablePackageService.new()
	root.add_child(repo)
	root.add_child(library)
	root.add_child(notes)
	root.add_child(service)
	var source_root: String = _test_root.path_join("source_boards")
	_check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(source_root)) == OK, "source board directory")
	_check(repo.setup(source_root), "source repository setup failed")
	_check(library.setup(repo, _test_root.path_join("source_library")), "source library setup failed")
	notes.configure(library)
	service.configure(repo, library, notes)
	var runtime: BoardRuntime = BoardRuntime.new()
	var bounds: Rect2 = Rect2(0, 0, 320, 200)
	var size: Vector2i = Vector2i(320, 200)
	var image_id: String = _fixture_asset(library, AssetKinds.IMAGE, "png")
	var note_id: String = notes.create_note("Fixture note", "Portable note")
	var commands: Array[BoardCommand] = [
		CreateImageCommand.new(bounds, image_id, size),
		CreateAudioCommand.new(bounds, _fixture_asset(library, AssetKinds.AUDIO, "wav"), 1.0),
		CreateVideoCommand.new(bounds, _fixture_asset(library, AssetKinds.VIDEO, "mp4"), size, 1.0),
		CreatePdfCommand.new(bounds, _fixture_asset(library, AssetKinds.PDF, "pdf"), 1, size),
		CreateNotePortalCommand.new(bounds, note_id),
		NotLightRichCommand.new("Caption " + NotLightRichContent.image_token(image_id), bounds, 1),
	]
	for command: BoardCommand in commands:
		_check(runtime.commands.execute(command, runtime), "fixture command failed")
	var doc: Dictionary = runtime.write_document(BoardDocumentSchema.make_empty())
	_check(BoardDocumentSchema.collect_asset_references(doc).size() == 5, "unexpected fixture closure")
	_check(doc["content"]["module_objects"].size() == 1 and doc["content"]["module_objects"][0]["asset_ids"].has(image_id), "missing rich image")
	var board: Dictionary = repo.import_board_snapshot({"name": "Portable fixture"}, doc)
	_check(not board.is_empty(), "fixture board save failed")
	var exported: Dictionary = service.export_board(str(board.get("id", "")), path)
	_check(bool(exported.get("ok", false)), "fixture export failed: " + str(exported))
	service.free()
	notes.free()
	library.free()
	repo.free()


func _test_multimedia_board_catalog() -> void:
	var repo: BoardRepository = BoardRepository.new()
	var library: AssetLibraryService = AssetLibraryService.new()
	var service: NotLightPortablePackageService = NotLightPortablePackageService.new()
	root.add_child(repo)
	root.add_child(library)
	root.add_child(service)
	var board_root: String = _test_root.path_join("boards_root")
	_check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(board_root)) == OK, "board root setup failed")
	_check(repo.setup(board_root), "repository setup failed")
	_check(library.setup(repo, _test_root.path_join("library")), "library setup failed")
	service.configure(repo, library)
	var package_path: String = _test_root.path_join("media.notlight-board")
	_export_fixture(package_path)
	var review: Dictionary = service.get_board_import_plan(package_path)
	_check(bool(review.get("ok", false)), "board preflight failed")
	_check(library.list_assets().is_empty(), "preflight mutated catalog")
	var token: String = str(review.get("manifest_token", ""))
	_check(not token.is_empty(), "missing manifest token")
	var bad: Dictionary = service.import_board(package_path, PackedStringArray(), "wrong")
	_check(not bool(bad.get("ok", false)), "changed manifest token accepted")
	var board_only: Dictionary = service.import_board(package_path, PackedStringArray(), token, true)
	_check(bool(board_only.get("ok", false)), "board-only import failed")
	_check(library.list_assets().is_empty(), "board-only imported assets")
	var only_document: Dictionary = repo.load_board(str(board_only.get("board_id", ""))).get("document", {})
	_check(not only_document.is_empty() and BoardDocumentSchema.collect_asset_references(only_document).is_empty(), "board-only retained asset references")
	var selected: PackedStringArray = []
	for row: Dictionary in review.get("assets", []):
		if int(row["kind"]) == AssetKinds.AUDIO: selected.append(str(row["id"]))
	_check(selected.size() == 1, "expected exactly one audio asset")
	var partial: Dictionary = service.import_board(package_path, selected, token)
	_check(bool(partial.get("ok", false)) and int(partial.get("assets_added", 0)) == 1, "selective import failed")
	_check(int(partial.get("assets_omitted", 0)) == 4 and library.list_assets().size() == 1, "selective import wrote unwanted resources")
	var partial_document: Dictionary = repo.load_board(str(partial.get("board_id", ""))).get("document", {})
	_check(BoardDocumentSchema.collect_asset_references(partial_document).size() == 1, "selective import reference mismatch")
	var result: Dictionary = service.import_board(package_path)
	_check(bool(result.get("ok", false)), "multimedia import failed: %s" % str(result))
	_check(int(result.get("assets_added", 0)) == 4, "expected four additional catalog records")
	for kind: int in [AssetKinds.IMAGE, AssetKinds.VIDEO, AssetKinds.AUDIO, AssetKinds.PDF, AssetKinds.NOTE]:
		var records: Array[Dictionary] = library.list_assets("", kind)
		_check(records.size() == 1, "missing catalog kind %s" % kind)
		if records.size() != 1: continue
		var record: Dictionary = records[0]
		var path: String = library.resolve_asset_path(str(record.get("id", "")))
		_check(FileAccess.get_sha256(path) == str(record.get("hash_sha256", "")), "catalog blob mismatch")
		_check(int(record.get("imported_at_unix", 0)) >= int(Time.get_unix_time_from_system()) - 120, "stale import timestamp")
	var repeated: Dictionary = service.import_board(package_path)
	_check(bool(repeated.get("ok", false)), "repeat import failed")
	_check(int(repeated.get("assets_reused", 0)) == 5, "repeat import must reuse all five records")
	_check(library.list_assets().size() == 5, "repeat import duplicated resources")
	# Repeat after importing all assets. Omission must remove even reused
	# rich-text image references, including the token inside the source.
	var repeated_only: Dictionary = service.import_board(package_path, PackedStringArray(), token, true)
	_check(bool(repeated_only.get("ok", false)) and int(repeated_only.get("assets_omitted", 0)) == 5, "board-only must omit reused resources too")
	var stripped: Dictionary = repo.load_board(str(repeated_only.get("board_id", ""))).get("document", {})
	_check(not stripped.is_empty() and BoardDocumentSchema.collect_asset_references(stripped).is_empty(), "rich image reference survived omission")
	for module: Dictionary in stripped.get("content", {}).get("module_objects", []):
		var source: String = NotLightRichContent.source_from_state(module["instance_state"])
		_check(NotLightRichContent.asset_references(source).is_empty(), "dangling rich image token")
	_check(library.list_assets().size() == 5, "board-only changed existing catalog")
	service.free()
	library.free()
	repo.free()


func _test_stream_container_roundtrip() -> void:
	var first_path: String = _test_root.path_join("first.bin")
	var second_path: String = _test_root.path_join("second.bin")
	var first_bytes: PackedByteArray = "portable payload alpha".to_utf8_buffer()
	var second_bytes: PackedByteArray = "portable payload beta".to_utf8_buffer()
	_write_bytes(first_path, first_bytes)
	_write_bytes(second_path, second_bytes)
	var package_path: String = _test_root.path_join("roundtrip.notlight-library")
	var manifest: Dictionary = {
		"package_type": NotLightPortablePackageFormat.PACKAGE_TYPE_LIBRARY,
		"library": {
			"catalog_schema": AssetCatalog.SCHEMA_ID,
			"catalog_schema_version": AssetCatalog.SCHEMA_VERSION,
		},
		"folders": [],
		"assets": [],
	}
	var payload_sources: Array[Dictionary] = [
		{"key": "alpha", "source_path": first_path, "expected_sha256": FileAccess.get_sha256(first_path)},
		{"key": "beta", "source_path": second_path, "expected_sha256": FileAccess.get_sha256(second_path)},
	]
	var written: Dictionary = NotLightPortablePackageFormat.write_package(package_path, manifest, payload_sources)
	_check(bool(written.get("ok", false)), "portable package write failed")
	var inspected: Dictionary = NotLightPortablePackageFormat.inspect(package_path)
	_check(bool(inspected.get("ok", false)), "portable package inspect failed")
	_check(str(inspected.get("package_type", "")) == NotLightPortablePackageFormat.PACKAGE_TYPE_LIBRARY, "portable package type mismatch")
	var payloads: Array = inspected.get("payloads", []) as Array
	_check(payloads.size() == 2, "portable package payload count mismatch")

	var staging: String = _test_root.path_join("staging")
	var materialized: Dictionary = NotLightPortablePackageFormat.materialize_payloads(inspected, {"beta": true}, staging)
	_check(bool(materialized.get("ok", false)), "portable package materialization failed")
	var files: Dictionary = materialized.get("files", {}) as Dictionary
	_check(files.size() == 1 and files.has("beta"), "portable package materialized unexpected payloads")
	var staged_beta: String = str(files.get("beta", ""))
	_check(FileAccess.get_sha256(staged_beta) == FileAccess.get_sha256(second_path), "materialized payload hash mismatch")
	NotLightPortablePackageFormat.cleanup_directory(staging)

	var empty_package_path: String = _test_root.path_join("empty.notlight-library")
	var empty_written: Dictionary = NotLightPortablePackageFormat.write_package(empty_package_path, manifest, [])
	_check(bool(empty_written.get("ok", false)), "empty portable package write failed")
	var empty_inspected: Dictionary = NotLightPortablePackageFormat.inspect(empty_package_path)
	_check(bool(empty_inspected.get("ok", false)), "empty portable package inspect failed")
	_check((empty_inspected.get("payloads", []) as Array).is_empty(), "empty portable package unexpectedly contains payloads")

	var manifest_corrupted_path: String = _test_root.path_join("manifest_corrupted.notlight-library")
	var manifest_corrupted_bytes: PackedByteArray = FileAccess.get_file_as_bytes(package_path)
	_check(manifest_corrupted_bytes.size() > NotLightPortablePackageFormat.FIXED_HEADER_BYTES, "portable package is too small for manifest corruption test")
	manifest_corrupted_bytes[NotLightPortablePackageFormat.FIXED_HEADER_BYTES] = int(manifest_corrupted_bytes[NotLightPortablePackageFormat.FIXED_HEADER_BYTES]) ^ 0x01
	_write_bytes(manifest_corrupted_path, manifest_corrupted_bytes)
	_check(not bool(NotLightPortablePackageFormat.inspect(manifest_corrupted_path).get("ok", false)), "corrupted manifest escaped SHA-256 verification")

	var truncated_path: String = _test_root.path_join("truncated.notlight-library")
	var truncated_bytes: PackedByteArray = FileAccess.get_file_as_bytes(package_path)
	_check(truncated_bytes.size() > 1, "portable package is too small for truncation test")
	truncated_bytes.resize(truncated_bytes.size() - 1)
	_write_bytes(truncated_path, truncated_bytes)
	_check(not bool(NotLightPortablePackageFormat.inspect(truncated_path).get("ok", false)), "truncated payload escaped package length verification")

	var corrupted_path: String = _test_root.path_join("corrupted.notlight-library")
	var package_bytes: PackedByteArray = FileAccess.get_file_as_bytes(package_path)
	_check(not package_bytes.is_empty(), "portable package bytes unexpectedly empty")
	package_bytes[package_bytes.size() - 1] = int(package_bytes[package_bytes.size() - 1]) ^ 0x01
	_write_bytes(corrupted_path, package_bytes)
	var corrupted_info: Dictionary = NotLightPortablePackageFormat.inspect(corrupted_path)
	_check(bool(corrupted_info.get("ok", false)), "payload corruption should not alter the already-hashed manifest")
	var corrupted_materialization: Dictionary = NotLightPortablePackageFormat.materialize_payloads(
		corrupted_info,
		{"alpha": true},
		_test_root.path_join("corrupted_staging")
	)
	_check(not bool(corrupted_materialization.get("ok", false)), "corrupted unrequested payload escaped checksum verification")
	NotLightPortablePackageFormat.cleanup_directory(_test_root.path_join("corrupted_staging"))

	var self_overwrite: Dictionary = NotLightPortablePackageFormat.write_package(first_path, manifest, payload_sources)
	_check(not bool(self_overwrite.get("ok", false)), "portable exporter accepted destination equal to a payload source")


func _test_blob_store_repairs_corrupt_content_addressed_file() -> void:
	var store_root: String = _test_root.path_join("blob_store")
	var store: AssetBlobStore = AssetBlobStore.new()
	_check(store.setup(store_root), "blob store setup failed")
	var payload: PackedByteArray = "known-good-content-addressed-payload".to_utf8_buffer()
	var first_temp: String = store.make_temp_path("initial")
	_write_bytes(first_temp, payload)
	var expected_hash: String = FileAccess.get_sha256(first_temp)
	var initial: Dictionary = store.commit_temp(first_temp, expected_hash, "bin")
	_check(not initial.is_empty() and not bool(initial.get("reused", true)), "initial content-addressed commit failed")
	var relative_path: String = str(initial.get("relative_path", ""))
	var destination: String = store.resolve_blob_path(relative_path)
	_check(not destination.is_empty(), "committed blob path did not resolve")
	_write_bytes(destination, "corrupted-local-bytes".to_utf8_buffer())
	_check(FileAccess.get_sha256(destination) != expected_hash, "blob corruption setup failed")

	var repair_temp: String = store.make_temp_path("repair")
	_write_bytes(repair_temp, payload)
	var repaired: Dictionary = store.commit_temp(repair_temp, expected_hash, "bin")
	_check(bool(repaired.get("reused", false)), "repair should preserve the existing content-addressed location")
	_check(bool(repaired.get("repaired", false)), "corrupted content-addressed blob was not reported as repaired")
	_check(FileAccess.get_sha256(destination) == expected_hash, "corrupted content-addressed blob was not repaired")


func _write_bytes(path: String, bytes: PackedByteArray) -> void:
	var parent: String = path.get_base_dir()
	if not parent.is_empty() and not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(parent)):
		_check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(parent)) == OK, "failed to create smoke parent directory")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	_check(file != null, "failed to open smoke file for writing")
	_check(file.store_buffer(bytes), "failed to write smoke bytes")
	file.flush()
	_check(file.get_error() == OK, "failed to flush smoke file")
	file.close()


func _delete_directory_recursive(path: String) -> bool:
	var absolute: String = ProjectSettings.globalize_path(path)
	if not DirAccess.dir_exists_absolute(absolute):
		return true
	var directory: DirAccess = DirAccess.open(path)
	if directory == null:
		return false
	directory.list_dir_begin()
	var entry: String = directory.get_next()
	while not entry.is_empty():
		if entry != "." and entry != "..":
			var child: String = path.path_join(entry)
			if directory.current_is_dir():
				if not _delete_directory_recursive(child):
					directory.list_dir_end()
					return false
			else:
				if directory.remove(entry) != OK:
					directory.list_dir_end()
					return false
		entry = directory.get_next()
	directory.list_dir_end()
	return DirAccess.remove_absolute(absolute) == OK


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
	assert(condition, message)
