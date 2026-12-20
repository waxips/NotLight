# SPDX-License-Identifier: GPL-3.0-or-later
from pathlib import Path
import hashlib
import json

import pytest
from validate_portable_board import HEADER, TYPES, inspect_package, canonical_dependencies

ROOT = Path(__file__).resolve().parents[1]


def test_pager_overlay_is_not_a_layout_row():
    source = (ROOT / 'scripts/ui/hub_screen.gd').read_text(encoding='utf-8')
    page = source.split('func _build_boards_page', 1)[1].split('func _build_library_page', 1)[0]
    assert 'board_viewport.add_child(scroll)' in page
    assert 'scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)' in page
    assert 'board_viewport.add_child(_boards_pager)' in page
    assert 'page.add_child(_boards_pager)' not in page and 'pager_slot' not in page
    assert 'board_viewport.mouse_filter = Control.MOUSE_FILTER_IGNORE' in page
    assert '_boards_pager.mouse_filter = Control.MOUSE_FILTER_STOP' in page
    assert 'Control.PRESET_CENTER_BOTTOM' in page
    position = source.split('func _position_boards_pager()', 1)[1].split('func _reset_board_paging_and_render', 1)[0]
    assert '_boards_scroll_margin.add_theme_constant_override("margin_bottom"' in position
    assert 'if _boards_pager.visible else 12' in position


def test_generated_package_integrity_and_closure(tmp_path):
    payload = b"fixture"
    digest = hashlib.sha256(payload).hexdigest()
    key = f"blob_{digest}_png"
    rel = f"blobs/{digest[:2]}/{digest[2:4]}/{digest}.png"
    content = {name: [] for name in TYPES}
    content["images"].append({"entity_id": "1", "asset_id": "image"})
    entity = {"id": "1", "type": "image", "position": {"x": 0, "y": 0}, "size": {"x": 1, "y": 1}}
    document = {"schema": "notlight.board", "schema_version": 13, "core": {"entities": [entity]},
                "content": content, "runtime": {"next_entity_id": "2"}}
    board = {"document": document, "resource_policy": {"mode": "all"}, "stroke_payload_key": "",
             "module_dependencies": canonical_dependencies(document)}
    record = {"id": "image", "hash_sha256": digest, "byte_size": len(payload),
              "extension": "png", "blob_relpath": rel}
    binding = {"source_relpath": rel, "payload_key": key, "hash_sha256": digest, "byte_size": len(payload)}
    manifest = {"schema": "notlight.portable_package", "schema_version": 2, "container_version": 1,
                "package_type": "board", "board": board, "folders": [],
                "assets": [{"embedded": True, "record": record, "blobs": [binding]}],
                "payloads": [{"key": key, "sha256": digest, "byte_size": len(payload)}]}
    path = tmp_path / "Тест пакета.notlight-board"

    def package():
        raw = json.dumps(manifest).encode()
        return HEADER.pack(b"NLTPKG01", 1, len(raw), hashlib.sha256(raw).digest()) + raw + payload

    original = package()
    path.write_bytes(original)
    assert inspect_package(path) == {"assets": 1, "counts": {"image": 1}, "module_dependencies": []}
    for bad in (original[:-1], original + b"x", original[:-1] + b"!", original[:HEADER.size] + b"!" + original[HEADER.size + 1:]):
        path.write_bytes(bad)
        with pytest.raises(ValueError):
            inspect_package(path)
    board["module_dependencies"] = [{"module_id": "unknown", "state_schema_versions": [1]}]
    path.write_bytes(package())
    with pytest.raises(ValueError, match="dependency list"):
        inspect_package(path)
    board["module_dependencies"] = []
    record["id"] = "unreferenced"
    path.write_bytes(package())
    with pytest.raises(ValueError, match="Asset closure"):
        inspect_package(path)
