from __future__ import annotations

import importlib.util
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def test_formula_pie_labels_live_in_canonical_strings_bundle() -> None:
    ru = json.loads(read("localization/core/ru.json"))
    strings = ru["strings"]
    keys = {
        "pie.action.formula_apply": "Применить формулу",
        "pie.action.formula_cancel": "Закрыть без изменений",
        "pie.action.formula_recognize": "Распознать скриншот",
        "pie.action.formula_copy_latex": "Копировать LaTeX",
        "pie.action.formula_focus_source": "Редактировать LaTeX",
        "pie.action.formula_mode_inline": "Компактный набор",
        "pie.action.formula_mode_block": "Полный набор",
        "pie.action.formula_adjust_scale": "Масштаб формулы",
        "pie.action.formula_color": "Цвет формулы",
        "pie.group.formula_display": "Вид формулы",
        "pie.group.formula_selected": "Формула",
    }
    for key, expected in keys.items():
        assert strings.get(key) == expected, key
        assert key not in {k for k in ru if k != "strings"}, key


def test_formula_selection_pie_reuses_semantic_formula_actions() -> None:
    actions = json.loads(read("config/pie/actions.json"))["actions"]
    by_id = {item["id"]: item for item in actions}
    selection = by_id["group.board.selection"]
    assert selection["dynamic_children"] == "board_selection_context"
    assert selection["label_policy"] == "board_selection_context"
    formula = by_id["group.board.selection.formula"]
    assert formula["children"] == [
        "formula.focus_source",
        "formula.copy_latex",
        "formula.mode_inline",
        "formula.mode_block",
        "formula.adjust_scale",
        "formula.color",
        "board.adjust_rotation",
        "board.clear_selection",
        "board.delete_selection",
        "board.move_selection_spatial",
    ]
    catalog = read("scripts/interaction/app_action_catalog.gd")
    assert "_board_selection_context_children" in catalog
    assert 'group.board.selection.formula' in catalog
    assert 'pie.group.formula_selected' in catalog


def test_formula_actions_work_in_editor_and_on_selected_formula_without_duplicate_handlers() -> None:
    handler = read("scripts/interaction/handlers/formula_action_handler.gd")
    board = read("scripts/ui/board_screen.gd")
    assert "class_name FormulaActionHandler" in handler
    assert "AppActionId.FORMULA_ADJUST_SCALE" in handler
    assert "func action_formula_copy_latex() -> bool" in board
    assert "_copy_selected_formula_latex_action()" in board
    assert "func action_formula_focus_source() -> bool" in board
    assert "_on_formula_edit_requested(entity_id)" in board
    assert "func action_formula_set_display_mode(mode: int) -> bool" in board
    assert "return _change_selected_formula_mode(mode)" in board
    assert "FormulaScaleTarget.SELECTED_FORMULA" in board
    assert "_commit_selected_formula_scale" in board


def test_formula_value_overlay_has_modal_input_ownership_and_correct_cancel_signature() -> None:
    board = read("scripts/ui/board_screen.gd")
    availability = board[board.index("func is_global_interaction_available"):board.index("func build_interaction_context")]
    assert "_formula_value_overlay != null and _formula_value_overlay.is_open()" in availability
    input_block = board[board.index("func _input(event: InputEvent)"):board.index("func _handle_history_hold_input")]
    value_index = input_block.index("_formula_value_overlay != null and _formula_value_overlay.is_open()")
    editor_index = input_block.index("_formula_editor != null and _formula_editor.visible")
    assert value_index < editor_index
    assert "func _on_formula_scale_cancelled(original_value: float) -> void:" in board
    assert "FormulaOcrDecisionPie" not in board


def test_cold_formula_ocr_warms_predictor_and_retries_first_user_image_once() -> None:
    sidecar = read("tools/paddle_formula/sidecar/notlight_formula_ocr_sidecar.py")
    tools = read("scripts/media/paddle_formula_tools.gd")
    service = read("scripts/recognition/formula_recognition_service.gd")
    assert 'emit({"type": "startup_status", "status_key": "formula.ocr.status.warming_up"})' in sidecar
    warmup = sidecar.index("warmup_formula = predict_one(model, make_smoke_image())")
    transport = sidecar.index('"type": "transport_ready"', warmup)
    assert warmup < transport
    assert "first_user_request = True" in sidecar
    assert "if first_user_request or is_structurally_suspicious(first_formula):" in sidecar
    assert "second_formula = predict_one(model, image)" in sidecar
    assert "choose_stabilized_formula(first_formula, second_formula)" in sidecar
    assert '"formula.ocr.status.stabilizing"' in sidecar
    assert '"startup_status", "status"' in service
    assert 'RUNTIME_CONTRACT: String = "paddlex-direct-formula-v6-stabilized-loopback"' in tools
    assert 'PREPROCESS_VERSION: String = "notlight-clipboard-png-v3-stabilized"' in tools


def test_retry_quality_policy_prefers_real_formula_over_empty_placeholder_structure() -> None:
    path = ROOT / "tools/paddle_formula/sidecar/notlight_formula_ocr_sidecar.py"
    spec = importlib.util.spec_from_file_location("notlight_formula_ocr_sidecar_test", path)
    assert spec and spec.loader
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    bad = r"\boxed{\begin{aligned}{}&{}\\{}&{}\end{aligned}}"
    good = r"x=\frac{-b\pm\sqrt{b^{2}-4ac}}{2a}"
    assert module.is_structurally_suspicious(bad) is True
    assert module.is_structurally_suspicious(good) is False
    chosen, changed = module.choose_stabilized_formula(bad, good)
    assert chosen == good
    assert changed is True


def test_formula_editor_exposes_compact_motor_help_for_normal_and_ocr_workflows() -> None:
    panel = read("scripts/ui/formula_editor_panel.gd")
    ru = json.loads(read("localization/core/ru.json"))["strings"]
    assert '"formula.ocr.motor_hint" if _recognized_draft else "formula.editor.motor_hint"' in panel
    assert "Space — Pie формулы" in ru["formula.editor.motor_hint"]
    assert "Space + ↑" in ru["formula.ocr.motor_hint"]
    assert "Ctrl+Space" in ru["formula.ocr.motor_hint"]
