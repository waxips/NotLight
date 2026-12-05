#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Persistent local PaddleX formula-recognition sidecar for NotLight.

Stdout is a strict ASCII JSONL protocol. Input is a JSON header line followed by an
exactly-sized in-memory PNG payload, so clipboard screenshots never need a temporary
file or Resource import.

NotLight deliberately uses PaddleX's direct formula predictor instead of importing
the PaddleOCR 3.0.3 Python package. PaddleOCR 3.0.3 requests PaddleX's unrelated
`ie` and `multimodal` extras; those extras can pull incompatible LangChain versions
and are unnecessary for formula recognition. The private runtime therefore contains
only PaddlePaddle + PaddleX OCR dependencies + the pinned local model; formula-critical versions are locked by the installer.

Before PaddleX is imported we also:
- point every mutable cache at the application-local runtime;
- provide a Windows system font so PaddleX cannot lazily download its display fonts;
- disable eager PaddleX repository initialization; and
- install an outbound-socket guard. Formula inference is strictly offline: any
  accidental network access is treated as a bug and fails loudly.
"""
from __future__ import annotations

import argparse
import contextlib
import hashlib
import importlib.metadata
import json
import os
from pathlib import Path
import re
import socket
import secrets
import sys
import time
import traceback
from typing import Any, Iterable

PROTOCOL_SCHEMA = "notlight.formula-ocr-sidecar"
MAX_HEADER_BYTES = 64 * 1024
MAX_IMAGE_BYTES = 64 * 1024 * 1024


class OfflineNetworkError(RuntimeError):
    """Raised if a third-party runtime unexpectedly tries to use the network."""


def emit(payload: dict[str, Any]) -> None:
    sys.stdout.write(json.dumps(payload, ensure_ascii=True, separators=(",", ":")) + "\n")
    sys.stdout.flush()


def fail_startup(message: str, detail: str = "") -> int:
    emit({"type": "startup_error", "message": message, "detail": detail[:8192]})
    return 2


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(4 * 1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def package_version(distribution: str) -> str:
    try:
        return importlib.metadata.version(distribution)
    except importlib.metadata.PackageNotFoundError:
        return ""


def _find_local_font() -> Path:
    override = os.environ.get("NOTLIGHT_PADDLE_FORMULA_FONT", "").strip()
    if override:
        path = Path(override).expanduser().resolve()
        if path.is_file():
            return path
        raise RuntimeError(f"NOTLIGHT_PADDLE_FORMULA_FONT does not point to a file: {path}")

    windows_root = os.environ.get("WINDIR", "").strip() or os.environ.get("SystemRoot", "").strip()
    if windows_root:
        fonts = Path(windows_root) / "Fonts"
        for name in ("segoeui.ttf", "arial.ttf", "calibri.ttf", "tahoma.ttf"):
            candidate = fonts / name
            if candidate.is_file():
                return candidate.resolve()

    # Useful for developer/self-test environments. Public Windows runtime should
    # always resolve one of the fonts above.
    for candidate in (
        Path("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"),
        Path("/usr/share/fonts/truetype/liberation2/LiberationSans-Regular.ttf"),
    ):
        if candidate.is_file():
            return candidate.resolve()
    raise RuntimeError(
        "No local TrueType font was found. Set NOTLIGHT_PADDLE_FORMULA_FONT to an existing .ttf file."
    )


def _prepare_paddlex_environment(runtime_root: Path) -> Path:
    cache_root = runtime_root / "cache"
    temp_root = cache_root / "tmp"
    pycache_root = cache_root / "pycache"
    paddlex_cache = cache_root / "paddlex"
    for directory in (temp_root, pycache_root, paddlex_cache):
        directory.mkdir(parents=True, exist_ok=True)

    font_path = _find_local_font()
    # PaddleX 3.0.3 resolves both display-font paths at import time. Its exact
    # PADDLE_PDX_LOCAL_FONT_FILE_PATH flag assigns the same existing local TTF to
    # both paths, so no font download is needed. We do not copy or redistribute
    # the Windows font; the process only references the user's installed file.
    os.environ["PADDLE_PDX_LOCAL_FONT_FILE_PATH"] = str(font_path)

    os.environ["PADDLE_PDX_CACHE_HOME"] = str(paddlex_cache)
    os.environ["PADDLE_PDX_EAGER_INIT"] = "0"
    os.environ["PYTHONPYCACHEPREFIX"] = str(pycache_root)
    os.environ["TEMP"] = str(temp_root)
    os.environ["TMP"] = str(temp_root)
    os.environ["HF_HUB_OFFLINE"] = "1"
    os.environ["TRANSFORMERS_OFFLINE"] = "1"
    os.environ["PYTHONNOUSERSITE"] = "1"
    return font_path


def _block_outbound_network() -> None:
    """Block socket connection attempts for the lifetime of this sidecar.

    Formula OCR serves an authenticated loopback-only socket and reads a verified local
    model directory. It has no legitimate outbound networking requirement after installation.
    """

    def blocked_connect(_socket: socket.socket, address: Any) -> None:
        raise OfflineNetworkError(f"Formula OCR runtime attempted outbound network access: {address!r}")

    def blocked_connect_ex(_socket: socket.socket, address: Any) -> int:
        raise OfflineNetworkError(f"Formula OCR runtime attempted outbound network access: {address!r}")

    def blocked_create_connection(address: Any, *args: Any, **kwargs: Any) -> socket.socket:
        del args, kwargs
        raise OfflineNetworkError(f"Formula OCR runtime attempted outbound network access: {address!r}")

    socket.socket.connect = blocked_connect  # type: ignore[assignment]
    socket.socket.connect_ex = blocked_connect_ex  # type: ignore[assignment]
    socket.create_connection = blocked_create_connection  # type: ignore[assignment]


def extract_formula(result: Any) -> str:
    # PaddleX FormulaRecResult is dict-like and exposes rec_formula directly. Keep
    # narrow JSON fallbacks for compatibility with Result wrappers without binding
    # NotLight to PaddleX visualization/serialization helpers.
    if isinstance(result, dict):
        formula = result.get("rec_formula")
        if isinstance(formula, str) and formula.strip():
            return formula.strip()

    getter = getattr(result, "get", None)
    if callable(getter):
        formula = getter("rec_formula")
        if isinstance(formula, str) and formula.strip():
            return formula.strip()

    payload = getattr(result, "json", None)
    if callable(payload):
        payload = payload()
    if isinstance(payload, str):
        payload = json.loads(payload)
    if isinstance(payload, dict):
        formula = payload.get("rec_formula")
        if isinstance(formula, str) and formula.strip():
            return formula.strip()
        res = payload.get("res")
        if isinstance(res, dict):
            formula = res.get("rec_formula")
            if isinstance(formula, str) and formula.strip():
                return formula.strip()
    raise RuntimeError("PaddleX formula result has an empty or missing 'rec_formula'")


def build_model(args: argparse.Namespace) -> tuple[Any, str, str, str, str]:
    model_dir = Path(args.model_dir).resolve()
    runtime_root = model_dir.parent.parent
    if not model_dir.is_dir():
        raise RuntimeError(f"model directory does not exist: {model_dir}")
    required = ("config.json", "inference.json", "inference.pdiparams", "inference.yml")
    missing = [name for name in required if not (model_dir / name).is_file()]
    if missing:
        raise RuntimeError("model directory is incomplete: " + ", ".join(missing))

    weights_path = model_dir / "inference.pdiparams"
    actual_hash = sha256_file(weights_path)
    if actual_hash.lower() != args.weights_sha256.lower():
        raise RuntimeError(
            "model weights SHA-256 mismatch: "
            f"expected {args.weights_sha256.lower()}, got {actual_hash.lower()}"
        )

    paddle_version = package_version("paddlepaddle")
    paddlex_version = package_version("paddlex")
    numpy_version = package_version("numpy")
    tokenizers_version = package_version("tokenizers")
    pypdfium2_version = package_version("pypdfium2")
    ftfy_version = package_version("ftfy")
    huggingface_hub_version = package_version("huggingface-hub")
    opencv_version = package_version("opencv-contrib-python")
    pillow_version = package_version("pillow")
    pydantic_version = package_version("pydantic")
    sklearn_version = package_version("scikit-learn")
    scipy_version = package_version("scipy")
    paddleocr_version = package_version("paddleocr")
    if paddle_version != args.expected_paddle:
        raise RuntimeError(
            f"PaddlePaddle version mismatch: expected {args.expected_paddle}, got {paddle_version or '?'}"
        )
    if paddlex_version != args.expected_paddlex:
        raise RuntimeError(
            f"PaddleX version mismatch: expected {args.expected_paddlex}, got {paddlex_version or '?'}"
        )
    locked_formula_packages = {
        "numpy": (numpy_version, "1.26.4"),
        "tokenizers": (tokenizers_version, "0.21.2"),
        "pypdfium2": (pypdfium2_version, "4.30.1"),
        "ftfy": (ftfy_version, "6.3.1"),
        "huggingface-hub": (huggingface_hub_version, "0.33.1"),
        "opencv-contrib-python": (opencv_version, "4.10.0.84"),
        "pillow": (pillow_version, "11.2.1"),
        "pydantic": (pydantic_version, "2.11.7"),
        "scikit-learn": (sklearn_version, "1.7.0"),
        "scipy": (scipy_version, "1.15.3"),
    }
    for package_name, (actual, expected) in locked_formula_packages.items():
        if actual != expected:
            raise RuntimeError(
                f"{package_name} version mismatch: expected {expected}, got {actual or '?'}"
            )
    if paddleocr_version:
        raise RuntimeError(
            "Unexpected PaddleOCR package is installed in the private Formula OCR runtime. "
            "v40.4 uses direct PaddleX OCR to avoid unrelated IE/multimodal dependencies."
        )
    for forbidden in ("langchain", "langchain-core", "langchain-community", "langchain-openai", "langchain-text-splitters", "openai"):
        if package_version(forbidden):
            raise RuntimeError(
                f"Unexpected package '{forbidden}' is installed in the private Formula OCR runtime. "
                "Re-run INSTALL_FORMULA_OCR.bat to rebuild the v40.4 runtime."
            )

    font_path = _prepare_paddlex_environment(runtime_root)
    _block_outbound_network()

    # PaddleX can be chatty during import/model construction. Keep stdout
    # protocol-only; diagnostics remain visible to NotLight through stderr.
    with contextlib.redirect_stdout(sys.stderr):
        from paddlex import create_predictor  # type: ignore

        model = create_predictor(
            model_name=args.model_name,
            model_dir=str(model_dir),
            device="cpu",
        )
    return model, paddle_version, paddlex_version, actual_hash, str(font_path)


def decode_png(payload: bytes) -> Any:
    # OpenCV/NumPy are locked Formula OCR runtime dependencies. Decode directly from the
    # pipe so the transient screenshot never touches the filesystem.
    with contextlib.redirect_stdout(sys.stderr):
        import cv2  # type: ignore
        import numpy as np  # type: ignore

        encoded = np.frombuffer(payload, dtype=np.uint8)
        image = cv2.imdecode(encoded, cv2.IMREAD_COLOR)
    if image is None or getattr(image, "size", 0) <= 0:
        raise RuntimeError("failed to decode in-memory PNG payload")
    return image


def predict_one(model: Any, image: Any) -> str:
    with contextlib.redirect_stdout(sys.stderr):
        output: Iterable[Any] = model.predict(input=image, batch_size=1)
        iterator = iter(output)
        try:
            first = next(iterator)
        except StopIteration as exc:
            raise RuntimeError("PaddleX returned no formula result") from exc
    return extract_formula(first)


def latex_quality_score(source: str) -> float:
    """Small deterministic sanity score for bounded retry selection.

    PP-FormulaNet does not expose a confidence value through the public predictor.
    The score is therefore intentionally conservative: it does not try to judge
    mathematical correctness, only obvious structural corruption such as repeated
    empty placeholders or unbalanced braces. It is used solely to choose between
    two predictions of the *same* first image after a cold model start.
    """
    text = source.strip()
    if not text:
        return -10_000.0
    score = min(len(text), 512) * 0.02
    score += len(re.findall(r"[A-Za-z0-9]", text)) * 0.9
    score += len(re.findall(r"[=+\-*/^_]", text)) * 0.35
    empty_groups = text.count("{}")
    score -= empty_groups * 8.0
    balance = 0
    balanced = True
    for char in text:
        if char == "{":
            balance += 1
        elif char == "}":
            balance -= 1
            if balance < 0:
                balanced = False
                break
    if balance != 0:
        balanced = False
    score += 6.0 if balanced else -40.0
    if "\\begin{aligned}" in text and empty_groups >= 2:
        score -= 28.0
    if "\\boxed" in text and empty_groups >= 2:
        score -= 18.0
    return score


def is_structurally_suspicious(source: str) -> bool:
    text = source.strip()
    if not text:
        return True
    if text.count("{}") >= 2:
        return True
    if latex_quality_score(text) < 0.0:
        return True
    return False


def choose_stabilized_formula(first: str, second: str) -> tuple[str, bool]:
    first_score = latex_quality_score(first)
    second_score = latex_quality_score(second)
    if second_score > first_score + 0.001:
        return second, first != second
    if first_score > second_score + 0.001:
        return first, first != second
    # Equal-quality cold-start predictions prefer the second pass because the
    # predictor and shape-specific kernels are already fully exercised by then.
    return second, first != second


def make_smoke_image() -> Any:
    """Build an in-memory formula image to exercise real model inference."""
    with contextlib.redirect_stdout(sys.stderr):
        import cv2  # type: ignore
        import numpy as np  # type: ignore

        image = np.full((128, 512, 3), 255, dtype=np.uint8)
        cv2.putText(
            image,
            "x + 1 = 2",
            (28, 82),
            cv2.FONT_HERSHEY_SIMPLEX,
            1.6,
            (0, 0, 0),
            3,
            cv2.LINE_AA,
        )
    return image


def read_exact(stream: Any, size: int) -> bytes:
    remaining = size
    chunks: list[bytes] = []
    while remaining > 0:
        chunk = stream.read(remaining)
        if not chunk:
            raise EOFError(f"unexpected EOF while reading image payload ({remaining} bytes missing)")
        chunks.append(chunk)
        remaining -= len(chunk)
    return b"".join(chunks)


def _recv_line(sock: socket.socket, limit: int) -> bytes:
    data = bytearray()
    while len(data) <= limit:
        chunk = sock.recv(1)
        if not chunk:
            raise EOFError("loopback connection closed while reading protocol header")
        data.extend(chunk)
        if chunk == b"\n":
            return bytes(data)
    raise ValueError("protocol header is too large")


def _recv_exact_socket(sock: socket.socket, size: int) -> bytes:
    remaining = size
    chunks: list[bytes] = []
    while remaining > 0:
        chunk = sock.recv(min(remaining, 256 * 1024))
        if not chunk:
            raise EOFError(f"loopback connection closed with {remaining} payload bytes missing")
        chunks.append(chunk)
        remaining -= len(chunk)
    return b"".join(chunks)


def _send_socket_event(sock: socket.socket, payload: dict[str, Any]) -> None:
    encoded = (json.dumps(payload, ensure_ascii=False, separators=(",", ":")) + "\n").encode("utf-8")
    sock.sendall(encoded)


def serve(args: argparse.Namespace) -> int:
    if args.protocol_version != 2:
        return fail_startup("unsupported protocol version", str(args.protocol_version))
    try:
        model, paddle_version, paddlex_version, weights_hash, font_path = build_model(args)
    except Exception as exc:  # startup errors must reach Godot as a protocol event
        traceback.print_exc(file=sys.stderr)
        return fail_startup("failed to initialize Paddle formula model", str(exc))

    # A model object being constructed is not the same as a predictor being warm.
    # Exercise a real local inference before advertising the transport so the
    # user's clipboard image is never the process' first Paddle prediction.
    emit({"type": "startup_status", "status_key": "formula.ocr.status.warming_up"})
    try:
        warmup_started = time.perf_counter()
        warmup_formula = predict_one(model, make_smoke_image())
        warmup_elapsed_ms = int(round((time.perf_counter() - warmup_started) * 1000.0))
    except Exception as exc:
        traceback.print_exc(file=sys.stderr)
        return fail_startup("failed to warm the Paddle formula model", str(exc))

    token = secrets.token_hex(24)
    server = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    server.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    server.bind(("127.0.0.1", 0))
    server.listen(1)
    server.settimeout(60.0)
    port = int(server.getsockname()[1])
    emit(
        {
            "type": "transport_ready",
            "schema": PROTOCOL_SCHEMA,
            "protocol_version": 2,
            "transport": "loopback_tcp",
            "host": "127.0.0.1",
            "port": port,
            "token": token,
            "backend": "paddlex-direct-formula-predictor",
            "model_name": args.model_name,
            "paddlepaddle": paddle_version,
            "paddlex": paddlex_version,
            "weights_sha256": weights_hash,
            "font_path": font_path,
            "warmup_formula": warmup_formula,
            "warmup_elapsed_msec": warmup_elapsed_ms,
            "network": "outbound_blocked_python_sidecar",
            "device": "cpu",
        }
    )

    try:
        conn, address = server.accept()
    except Exception as exc:
        server.close()
        return fail_startup("loopback transport accept failed", str(exc))
    finally:
        server.close()
    if address[0] not in ("127.0.0.1", "::1"):
        conn.close()
        return fail_startup("rejected non-loopback transport client", str(address[0]))
    conn.settimeout(None)
    first_user_request = True

    with conn:
        while True:
            request_id = ""
            try:
                raw_header = _recv_line(conn, MAX_HEADER_BYTES)
                parsed = json.loads(raw_header.decode("utf-8").strip())
                if not isinstance(parsed, dict):
                    raise ValueError("protocol message must be an object")
                if str(parsed.get("token", "")) != token:
                    raise ValueError("invalid loopback transport token")
                kind = str(parsed.get("type", ""))
                if kind == "shutdown":
                    _send_socket_event(conn, {"type": "shutdown_ack"})
                    return 0
                if kind != "recognize":
                    raise ValueError(f"unknown message type: {kind}")
                request_id = str(parsed.get("request_id", "")).strip()
                encoding = str(parsed.get("image_encoding", ""))
                image_size = int(parsed.get("image_size", 0))
                if not request_id:
                    raise ValueError("recognize message has no request_id")
                if encoding != "png":
                    raise ValueError(f"unsupported image encoding: {encoding}")
                if image_size <= 0 or image_size > MAX_IMAGE_BYTES:
                    raise ValueError(f"invalid image payload size: {image_size}")
                image_bytes = _recv_exact_socket(conn, image_size)
                image = decode_png(image_bytes)
                started = time.perf_counter()
                first_formula = predict_one(model, image)
                retry_reason = ""
                inference_passes = 1
                changed_after_retry = False
                formula = first_formula
                if first_user_request or is_structurally_suspicious(first_formula):
                    retry_reason = "first_request" if first_user_request else "suspicious_result"
                    _send_socket_event(
                        conn,
                        {
                            "type": "status",
                            "request_id": request_id,
                            "status_key": "formula.ocr.status.stabilizing",
                        },
                    )
                    second_formula = predict_one(model, image)
                    inference_passes = 2
                    formula, changed_after_retry = choose_stabilized_formula(first_formula, second_formula)
                first_user_request = False
                elapsed_ms = int(round((time.perf_counter() - started) * 1000.0))
                _send_socket_event(
                    conn,
                    {
                        "type": "result",
                        "request_id": request_id,
                        "latex": formula,
                        "elapsed_msec": elapsed_ms,
                        "inference_passes": inference_passes,
                        "stabilized_retry": inference_passes > 1,
                        "retry_reason": retry_reason,
                        "changed_after_retry": changed_after_retry,
                    },
                )
            except (EOFError, ConnectionError, OSError):
                return 0
            except Exception as exc:
                traceback.print_exc(file=sys.stderr)
                try:
                    _send_socket_event(conn, {"type": "error", "request_id": request_id, "detail": str(exc)[:8192]})
                except OSError:
                    return 0


def protocol_self_test() -> int:
    emit(
        {
            "type": "ready",
            "schema": PROTOCOL_SCHEMA,
            "protocol_version": 2,
            "backend": "self-test",
            "model_name": "self-test",
            "paddlepaddle": "self-test",
            "paddlex": "self-test",
            "weights_sha256": "0" * 64,
            "network": "blocked",
            "device": "cpu",
        }
    )
    return 0


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("--serve", action="store_true")
    parser.add_argument("--protocol-self-test", action="store_true")
    parser.add_argument("--startup-self-test", action="store_true")
    parser.add_argument("--model-dir", default="")
    parser.add_argument("--model-name", default="PP-FormulaNet_plus-S")
    parser.add_argument("--expected-paddle", default="3.0.0")
    parser.add_argument("--expected-paddlex", default="3.0.3")
    parser.add_argument("--weights-sha256", default="")
    parser.add_argument("--protocol-version", type=int, default=2)
    return parser.parse_args()


def main() -> int:
    os.environ.setdefault("PYTHONUTF8", "1")
    args = parse_args()
    if args.protocol_self_test:
        return protocol_self_test()
    if args.startup_self_test:
        if not args.model_dir or not args.weights_sha256:
            return fail_startup("model-dir and weights-sha256 are required")
        try:
            model, paddle_version, paddlex_version, weights_hash, font_path = build_model(args)
            started = time.perf_counter()
            smoke_formula = predict_one(model, make_smoke_image())
            elapsed_ms = int(round((time.perf_counter() - started) * 1000.0))
        except Exception as exc:
            traceback.print_exc(file=sys.stderr)
            return fail_startup("failed to initialize or run Paddle formula model", str(exc))
        emit(
            {
                "type": "ready",
                "schema": PROTOCOL_SCHEMA,
                "protocol_version": 2,
                "backend": "paddlex-direct-formula-predictor",
                "model_name": args.model_name,
                "paddlepaddle": paddle_version,
                "paddlex": paddlex_version,
                "weights_sha256": weights_hash,
                "font_path": font_path,
                "network": "blocked",
                "device": "cpu",
                "startup_self_test": True,
                "smoke_formula": smoke_formula,
                "smoke_elapsed_msec": elapsed_ms,
            }
        )
        return 0
    if not args.serve:
        print("Use --serve, --protocol-self-test or --startup-self-test", file=sys.stderr)
        return 2
    if not args.model_dir or not args.weights_sha256:
        return fail_startup("model-dir and weights-sha256 are required")
    return serve(args)


if __name__ == "__main__":
    raise SystemExit(main())
