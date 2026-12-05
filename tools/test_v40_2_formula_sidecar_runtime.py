from __future__ import annotations

import importlib.util
from pathlib import Path
import socket

import pytest

ROOT = Path(__file__).resolve().parents[1]
SIDECAR = ROOT / "tools" / "paddle_formula" / "sidecar" / "notlight_formula_ocr_sidecar.py"


def load_sidecar():
    spec = importlib.util.spec_from_file_location("notlight_formula_ocr_sidecar_test", SIDECAR)
    assert spec is not None and spec.loader is not None
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def test_extract_formula_accepts_direct_and_nested_result_shapes() -> None:
    sidecar = load_sidecar()
    assert sidecar.extract_formula({"rec_formula": r"x^2+1"}) == r"x^2+1"

    class Nested:
        def json(self) -> dict[str, object]:
            return {"res": {"rec_formula": r"\\frac{a}{b}"}}

    assert sidecar.extract_formula(Nested()) == r"\\frac{a}{b}"


def test_extract_formula_rejects_empty_result() -> None:
    sidecar = load_sidecar()
    with pytest.raises(RuntimeError, match="rec_formula"):
        sidecar.extract_formula({"rec_formula": "   "})


def test_smoke_image_is_real_nonempty_in_memory_image() -> None:
    sidecar = load_sidecar()
    image = sidecar.make_smoke_image()
    assert image.shape == (128, 512, 3)
    assert int(image.min()) < 255
    assert int(image.max()) == 255


def test_offline_network_guard_blocks_all_supported_socket_entrypoints() -> None:
    sidecar = load_sidecar()
    original_connect = socket.socket.connect
    original_connect_ex = socket.socket.connect_ex
    original_create_connection = socket.create_connection
    try:
        sidecar._block_outbound_network()
        sock = socket.socket()
        try:
            with pytest.raises(sidecar.OfflineNetworkError):
                sock.connect(("127.0.0.1", 9))
            with pytest.raises(sidecar.OfflineNetworkError):
                sock.connect_ex(("127.0.0.1", 9))
            with pytest.raises(sidecar.OfflineNetworkError):
                socket.create_connection(("127.0.0.1", 9))
        finally:
            sock.close()
    finally:
        socket.socket.connect = original_connect
        socket.socket.connect_ex = original_connect_ex
        socket.create_connection = original_create_connection
