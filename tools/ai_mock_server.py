# SPDX-License-Identifier: GPL-3.0-or-later
"""Local deterministic OpenAI-compatible test endpoint; not a production LLM.

Run: python tools/ai_mock_server.py --port 1235
NotLight: http://127.0.0.1:1235/v1, model notlight-mock, no key.
"""
from __future__ import annotations

import argparse
import json
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

MODEL = "notlight-mock"
PROTOCOL = "notlight.board.create.v1"


def response_for(payload: dict) -> dict:
    messages = payload.get("messages", [])
    if not isinstance(messages, list) or not messages:
        raise ValueError("messages required")
    if payload.get("model") != MODEL or not isinstance(payload.get("stream"), bool):
        raise ValueError("unsupported test model or transport")
    if any(isinstance(m, dict) and m.get("role") == "system" and PROTOCOL in str(m.get("content", "")) for m in messages):
        content = json.dumps({"protocol": PROTOCOL, "objects": [
            {"type": "text", "content": "Test: solve a quadratic equation"},
            {"type": "formula", "content": "x^2-4=0"},
            {"type": "formula", "content": "x=\\pm 2"},
        ], "links": [[0, 1], [1, 2]]}, ensure_ascii=False)
    else:
        # Do not echo board contents or API keys in the fixture/log.
        content = "NotLight mock connection is working. This is a fixed test response, not an actual LLM.\nФормула: $x^2-4=0$."
    return {"id": "notlight-test", "object": "chat.completion", "choices": [
        {"index": 0, "message": {"role": "assistant", "content": content}, "finish_reason": "stop"}
    ]}


def stream_chunks(response: dict) -> list[bytes]:
    content = response["choices"][0]["message"]["content"]
    chunks = [content[i:i + 16] for i in range(0, len(content), 16)]
    result = []
    for chunk in chunks:
        event = {"choices": [{"index": 0, "delta": {"content": chunk}, "finish_reason": None}]}
        result.append(("data: " + json.dumps(event, ensure_ascii=False) + "\r\n\r\n").encode("utf-8"))
    result.append(b'data: {"choices":[{"index":0,"delta":{},"finish_reason":"stop"}]}\n\n')
    result.append(b'data: [DONE]\n\n')
    return result


class Handler(BaseHTTPRequestHandler):
    delay = 0.0
    stream_delay = 0.12

    def log_message(self, fmt, *args):
        # Test requests may contain board context; never print request bodies.
        return

    def reply(self, status: int, data: dict) -> None:
        body = json.dumps(data, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self) -> None:
        if self.path == "/v1/models":
            self.reply(200, {"object": "list", "data": [{"id": MODEL, "object": "model"}]})
        else:
            self.reply(404, {"error": "unknown route"})

    def do_POST(self) -> None:
        if self.path != "/v1/chat/completions":
            self.reply(404, {"error": "unknown route"})
            return
        try:
            length = int(self.headers.get("Content-Length", "0"))
            if not 0 < length <= 512_000:
                raise ValueError("invalid length")
            data = json.loads(self.rfile.read(length))
            if not isinstance(data, dict):
                raise ValueError("invalid JSON")
            response = response_for(data)
        except (ValueError, UnicodeError, TypeError):
            self.reply(400, {"error": "invalid mock request"})
            return
        try:
            if self.delay:
                time.sleep(self.delay)
            if data.get("stream"):
                chunks = stream_chunks(response)
                self.send_response(200)
                self.send_header("Content-Type", "text/event-stream; charset=utf-8")
                self.send_header("Content-Length", str(sum(map(len, chunks))))
                self.end_headers()
                for chunk in chunks:
                    # Intentionally split across UTF-8 and SSE framing boundaries.
                    for i in range(0, len(chunk), 13):
                        self.wfile.write(chunk[i:i + 13])
                    self.wfile.flush()
                    time.sleep(self.stream_delay)
            else:
                self.reply(200, response)
        except (BrokenPipeError, ConnectionResetError):
            pass  # client cancelled; no retry or leaked request data


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=1235)
    parser.add_argument("--delay", type=float, default=0.0, help="Delay before response (seconds)")
    args = parser.parse_args()
    Handler.delay = max(0.0, args.delay)
    with ThreadingHTTPServer(("127.0.0.1", args.port), Handler) as server:
        print(f"NotLight mock (not a real LLM): http://127.0.0.1:{server.server_port}/v1", flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    main()
