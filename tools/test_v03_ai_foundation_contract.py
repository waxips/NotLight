# SPDX-License-Identifier: GPL-3.0-or-later
"""Static source contracts + executable Python mock endpoint payload tests.

GDScript behavior is tested separately by notlight_ai_smoke_test.gd.
"""
from __future__ import annotations
import importlib.util
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(name: str) -> str:
    return (ROOT / name).read_text(encoding="utf-8")


def test_ai_is_lazy_and_uses_existing_board_command_history():
    board = read("scripts/ui/board_screen.gd")
    action = board.split("func action_open_ai(", 1)[1].split("\n\nfunc ", 1)[0]
    assert "NotLightAiPanel.new()" in action
    assert "NotLightAi" not in read("project.godot")
    assert "KEY_J" in board and "_open_workspace_panel" in board
    panel = read("scripts/ai/notlight_ai_panel.gd")
    assert "_session.execute_command(command)" in panel
    assert "_pending_plan.is_space_free(_session.runtime)" in panel
    command = read("scripts/transform/content_create_command.gd")
    for key in ("CreateTextBlockCommand.new", "CreateFormulaCommand.new", "CreateConnectorCommand.new", "runtime.begin_change_batch()", "_rollback", "func undo(", "_redo_children"):
        assert key in command


def test_scope_and_connection_privacy_contract():
    context = read("scripts/ai/notlight_ai_context.gd")
    assert "scope == Scope.NONE" in context
    assert "MAX_ENTITIES" in context and "MAX_SCAN" in context and "MAX_JSON_CHARS" in context
    assert "runtime.model.transforms.entity_ids" in context
    assert "get_source(entity_id)" in context and "get_text(entity_id)" in context
    panel = read("scripts/ai/notlight_ai_panel.gd")
    saved = panel.split("func _save_profile()", 1)[1].split("\n\nfunc ", 1)[0]
    assert '_secret.text' not in saved
    assert '"endpoint"' in saved and '"model"' in saved
    provider = read("scripts/ai/notlight_ai_provider.gd")
    assert "request_node.use_threads = true" in provider
    assert "request_node.max_redirects = 0" in provider
    assert "body_size_limit = MAX_RESPONSE_BYTES" in provider
    assert "old.cancel_request()" in provider
    assert '"stream": false' in provider


def test_creation_protocol_is_bounded_and_create_only():
    plan = read("scripts/ai/notlight_ai_plan.gd")
    assert "MAX_ITEMS: int = 12" in plan and "MAX_LINKS: int = 20" in read("scripts/transform/content_plan.gd")
    assert 'kind not in ["text", "formula"]' in plan
    assert "_valid_index" in plan and "pair.x == pair.y" in plan
    assert "runtime.spatial_index.query_rect(candidate)" in read("scripts/transform/content_plan.gd")
    panel = read("scripts/ai/notlight_ai_panel.gd")
    assert "_pending_generation != _board_generation" in panel
    assert "_pending_board_id != _session.current_board_id" in panel
    assert "_preview.show_plan(_board, _pending_plan)" in panel


def test_mock_chat_and_plan_payloads():
    spec = importlib.util.spec_from_file_location("notlight_ai_mock", ROOT / "tools/ai_mock_server.py")
    assert spec and spec.loader
    mock = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mock)
    request = {"model": mock.MODEL, "messages": [{"role": "user", "content": "Hello"}], "stream": False}
    response = mock.response_for(request)
    assert "fixed test response" in response["choices"][0]["message"]["content"]
    request["messages"].insert(0, {"role": "system", "content": mock.PROTOCOL})
    plan = json.loads(mock.response_for(request)["choices"][0]["message"]["content"])
    assert plan["protocol"] == mock.PROTOCOL
    assert plan["objects"][2]["content"] == r"x=\pm 2"
    assert plan["links"] == [[0, 1], [1, 2]]


def test_all_ai_locale_keys_and_runtime_guard():
    locales = [json.loads(read(f"localization/core/{language}.json"))["strings"] for language in ("ru", "en", "uk", "be")]
    keys = {key for key in locales[0] if key.startswith("ai.")}
    assert len(keys) >= 50
    assert all({key for key in locale if key.startswith("ai.")} == keys for locale in locales)
    assert "res://tools/notlight_ai_smoke_test.gd" in read("tools/build_windows.ps1")
    assert "res://tools/render_motion_smoke_test.gd" in read("tools/build_windows.ps1")
