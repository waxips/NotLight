# SPDX-License-Identifier: GPL-3.0-or-later
from pathlib import Path
import struct
ROOT=Path(__file__).resolve().parents[1]

def test_active_assets_only():
    assets=ROOT/'assets/chess'
    assert not list(assets.glob('*.svg'))
    assert len(list(assets.glob('*.png')))==12
    for p in assets.glob('*.png'):
        assert struct.unpack_from('>IIBB',p.read_bytes(),16)==(320,320,8,6)

def test_quiet_caption_and_flip():
    src=(ROOT/'scripts/visual/chess_renderer.gd').read_text(encoding="utf-8")
    assert 'pill' not in src and 'draw_circle' not in src
    assert 'Vector2(area.position.x,baseline)' in src
    assert '63-i if flip else i' in src
    assert 'if not bool(layout["detailed"]): return' in src
