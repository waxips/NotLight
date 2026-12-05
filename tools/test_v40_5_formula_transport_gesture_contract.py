from pathlib import Path
import json
ROOT=Path(__file__).resolve().parents[1]
def read(rel:str)->str: return (ROOT/rel).read_text(encoding="utf-8")

def test_formula_ocr_uses_partial_loopback_transport_not_nonblocking_pipe_payload():
    provider=read("scripts/recognition/paddle_formula_recognition_provider.gd")
    runner=read("scripts/media/sidecar_process_runner.gd")
    sidecar=read("tools/paddle_formula/sidecar/notlight_formula_ocr_sidecar.py")
    tools=read("scripts/media/paddle_formula_tools.gd")
    assert "StreamPeerTCP" in provider
    assert "put_partial_data" in provider
    assert "get_partial_data" in provider
    assert "_pending_write.append_array(image_png)" in provider
    assert "write_framed_payload" not in provider
    assert 'server.bind(("127.0.0.1", 0))' in sidecar
    assert '"transport": "loopback_tcp"' in sidecar
    assert "_recv_exact_socket" in sidecar
    assert "sock.sendall" in sidecar
    assert 'PROTOCOL_VERSION: int = 2' in tools
    # General runner may still offer framed writes to other sidecars, but Formula OCR must not use it.
    assert "execute_with_pipe" in runner

def test_formula_editor_is_first_class_pie_context_with_semantic_handler():
    context=read("scripts/interaction/interaction_context.gd")
    catalog=read("scripts/interaction/app_action_catalog.gd")
    router=read("scripts/interaction/app_action_router.gd")
    handler=read("scripts/interaction/handlers/formula_action_handler.gd")
    board=read("scripts/ui/board_screen.gd")
    contexts=json.loads(read("config/pie/contexts.json"))
    actions=json.loads(read("config/pie/actions.json"))
    assert "FORMULA_EDITOR" in context
    assert 'return &"formula_editor"' in catalog
    assert "FormulaActionHandler.new()" in router
    assert "class_name FormulaActionHandler" in handler
    assert "context.surface = InteractionContext.Surface.FORMULA_EDITOR" in board
    formula_context=next(c for c in contexts["contexts"] if c["surface"]=="formula_editor")
    ids={i["action"] for i in formula_context["items"]}
    assert {"formula.apply","formula.cancel","formula.copy_latex","formula.focus_source","group.formula.display","group.formula.input","group.formula.compute"} <= ids
    by_id={a["id"]:a for a in actions["actions"]}
    assert {"formula.mode_inline","formula.mode_block","formula.adjust_scale","formula.color"} <= set(by_id)
    assert "formula.recognize_clipboard" in by_id["group.formula.input"]["children"]

def test_formula_editor_keeps_ui_hotkeys_and_motor_peers():
    panel=read("scripts/ui/formula_editor_panel.gd")
    board=read("scripts/ui/board_screen.gd")
    assert "func action_apply() -> bool" in panel
    assert "func action_copy_latex() -> bool" in panel
    assert "func action_set_display_mode(mode: int) -> bool" in panel
    assert "func action_open_color_picker() -> bool" in panel
    assert "func action_formula_adjust_scale() -> bool" in board
    assert "FormulaScaleGestureValueOverlay" in board
    assert "formula_command and formula_key.keycode == KEY_ENTER" in board
    assert "formula_command and formula_key.alt_pressed and formula_key.keycode == KEY_V" in board
    assert "formula_key.keycode == KEY_ESCAPE" in board
