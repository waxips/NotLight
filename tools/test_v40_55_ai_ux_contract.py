# SPDX-License-Identifier: GPL-3.0-or-later
"""Static source contracts and live mock HTTP/SSE fixture tests; Godot smoke is separate."""
from __future__ import annotations
import importlib.util
import json
import threading
from pathlib import Path
from urllib.request import Request, urlopen
from urllib.error import URLError
import pytest

ROOT = Path(__file__).resolve().parents[1]


def read(name: str) -> str:
    return (ROOT / name).read_text(encoding="utf-8")


def test_timeout_and_stream_have_distinct_bounded_paths():
    provider = read("scripts/ai/notlight_ai_provider.gd")
    assert 'HTTPRequest.RESULT_TIMEOUT' in provider
    assert 'else 180.0' not in provider
    assert 'timeout_seconds: int = 1200' in provider
    assert 'request_node.use_threads = true' in provider
    assert 'request_node.max_redirects = 0' in provider
    assert '_start_stream' in provider
    assert 'was_limited' in provider
    stream = read("scripts/ai/notlight_ai_stream.gd")
    assert '_client.blocking_mode_enabled = false' in stream
    assert 'read_response_body_chunk()' in stream
    assert 'now - _last_publish >= 150' in stream
    assert 'MAX_BYTES' in stream and 'MAX_TEXT' in stream
    assert '[DONE]' in stream and '_buffer.slice(start_index, index)' in stream
    assert 'TLSOptions.client()' in stream


def test_theme_and_nonmodal_lifecycle():
    panel = read("scripts/ai/notlight_ai_panel.gd")
    theme = read("scripts/ui/notlight_theme.gd")
    assert '_chat = NotLightAiTranscript.new()' in panel
    assert '_context_detail.theme_type_variation = &"AiTranscript"' in panel
    assert '_prompt.theme_type_variation = &"InspectorTextEdit"' in panel
    assert '"font_readonly_color", "AiTranscript"' in theme
    open_panel = panel.split('func open_panel(', 1)[1].split('\n\nfunc ', 1)[0]
    assert open_panel.index('_update_geometry(true)') < open_panel.index('show()')
    close_panel = panel.split('func close_panel()', 1)[1].split('\n\nfunc ', 1)[0]
    assert '_cancel_request()' not in close_panel
    assert '_cancel_request()' in panel.split('func reset_board()', 1)[1].split('\n\nfunc ', 1)[0]
    assert '_release_panel_focus()' in panel
    assert '_keep_partial()' in panel
    assert '_end_economy()' in panel
    assert '_saved_fps = Engine.max_fps' in panel


def test_free_preset_and_local_budget():
    panel = read("scripts/ai/notlight_ai_panel.gd")
    assert 'https://openrouter.ai/api/v1' in panel
    assert 'https://api.groq.com/openai/v1' in panel
    assert 'model.ends_with(":free")' in panel
    assert 'if _preset.selected == 1 and not _is_free_model(model)' in panel
    assert 'LIGHT_HISTORY_CHARS: int = 3200' in panel
    assert 'MAX_HISTORY_CHARS: int = 32000' in panel
    assert '_model_history()' in panel
    assert 'range(_history.size() - 2, first - 1, -2)' in panel
    ctx = read("scripts/ai/notlight_ai_context.gd")
    assert '12 if light else MAX_ENTITIES' in ctx
    assert '3000 if light else MAX_JSON_CHARS' in ctx
    saved = panel.split('func _save_profile()', 1)[1].split('\n\nfunc ', 1)[0]
    assert '_secret.text' not in saved


def test_math_conversion_reuses_preview_history():
    panel = read("scripts/ai/notlight_ai_panel.gd")
    assert 'NotLightAiAnswer.to_plan(answer)' in panel
    assert '_pending_plan = plan' in panel
    assert '_session.execute_command(command)' in panel
    converter = read("scripts/ai/notlight_ai_answer.gd")
    assert 'NotLightContentPlan.MAX_LOCAL_ITEMS' in converter
    assert 'NotLightContentPlan.MAX_LOCAL_TOTAL_CHARS' in converter
    assert 'NotLightContentItem.new(&"formula", latex)' in converter


def test_mock_http_sse_and_math_payload():
    spec = importlib.util.spec_from_file_location('mock55', ROOT / 'tools/ai_mock_server.py')
    assert spec and spec.loader
    mock = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mock)
    mock.Handler.stream_delay = 0
    server = mock.ThreadingHTTPServer(('127.0.0.1', 0), mock.Handler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    try:
        base = f'http://127.0.0.1:{server.server_port}/v1'
        try:
            with urlopen(base + '/models', timeout=3) as result:
                assert json.load(result)['data'][0]['id'] == mock.MODEL
        except URLError as error:
            if 'network_disabled' in str(error):
                pytest.skip('loopback sockets blocked by sandbox')
            raise
        payload = {'model': mock.MODEL, 'messages': [{'role': 'user', 'content': 'hello'}], 'stream': False}
        def request():
            return Request(base + '/chat/completions', json.dumps(payload).encode(), {'Content-Type': 'application/json'})
        with urlopen(request(), timeout=3) as result:
            expected = json.load(result)['choices'][0]['message']['content']
        payload['stream'] = True
        with urlopen(request(), timeout=3) as result:
            assert 'text/event-stream' in result.headers['Content-Type']
            data = result.read().decode('utf-8')
        assert data.endswith('data: [DONE]\n\n')
        parsed = [json.loads(line[6:]) for line in data.splitlines() if line.startswith('data: ') and line[6:] != '[DONE]']
        answer = ''.join(e['choices'][0]['delta'].get('content', '') for e in parsed)
        assert answer == expected and 'Формула: $x^2-4=0$' in answer
        assert parsed[-1]['choices'][0]['finish_reason'] == 'stop'
    finally:
        server.shutdown()
        server.server_close()
        thread.join(timeout=3)


def test_mock_sse_fixture_without_socket():
    spec = importlib.util.spec_from_file_location('mock55_offline', ROOT / 'tools/ai_mock_server.py')
    assert spec and spec.loader
    mock = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mock)
    payload = {'model': mock.MODEL, 'messages': [{'role': 'user', 'content': 'hello'}], 'stream': True}
    response = mock.response_for(payload)
    data = b''.join(mock.stream_chunks(response)).decode('utf-8')
    assert data.endswith('data: [DONE]\n\n')
    rows = [json.loads(line[6:]) for line in data.splitlines() if line.startswith('data: ') and line[6:] != '[DONE]']
    answer = ''.join(row['choices'][0]['delta'].get('content', '') for row in rows)
    assert answer == response['choices'][0]['message']['content']
    assert 'Формула: $x^2-4=0$' in answer
