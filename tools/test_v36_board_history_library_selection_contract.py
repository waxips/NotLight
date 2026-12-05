import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(relative: str) -> str:
    return (ROOT / relative).read_text(encoding="utf-8")


def pie_payloads():
    actions = json.loads(read("config/pie/actions.json"))["actions"]
    contexts = json.loads(read("config/pie/contexts.json"))["contexts"]
    return {item["id"]: item for item in actions}, {item["surface"]: item for item in contexts}


def test_board_pie_history_reuses_board_session_undo_redo() -> None:
    actions, contexts = pie_payloads()
    ids = read("scripts/interaction/app_action_id.gd")
    router = read("scripts/interaction/handlers/board_action_handler.gd")
    board = read("scripts/ui/board_screen.gd")

    board_root = {item["action"] for item in contexts["board"]["items"]}
    assert "group.board.edit" in board_root
    assert {
        "board.paste",
        "board.paste_history",
        "board.undo",
        "board.redo",
    }.issubset(set(actions["group.board.edit"]["children"]))
    assert actions["board.undo"]["availability"] == "context_history_undo"
    assert actions["board.redo"]["availability"] == "context_history_redo"
    assert "const BOARD_UNDO:" in ids and "const BOARD_REDO:" in ids
    assert "AppActionId.BOARD_UNDO" in router and "AppActionId.BOARD_REDO" in router
    assert "func action_undo() -> bool:" in board and "return session.undo()" in board
    assert "func action_redo() -> bool:" in board and "return session.redo()" in board
    assert "context.context_history_can_undo = session.runtime.commands.can_undo()" in board
    assert "context.context_history_can_redo = session.runtime.commands.can_redo()" in board
    # Keyboard and toolbar paths delegate to the same semantic methods used by Pie.
    shortcut = board.split("func _handle_board_keyboard_shortcut(", 1)[1].split("\nfunc ", 1)[0]
    assert "if event.shift_pressed:\n\t\t\t\taction_redo()" in shortcut
    assert "else:\n\t\t\t\taction_undo()" in shortcut
    assert "_handle_board_keyboard_shortcut(key_event)" in board
    assert "_active_text_input_has_focus()" in shortcut
    assert "func _on_undo_pressed() -> void:\n\t_discard_formula_draft()\n\taction_undo()" in board
    assert "func _on_redo_pressed() -> void:\n\t_discard_formula_draft()\n\taction_redo()" in board


def test_library_selection_clear_is_cross_surface_not_board_specific() -> None:
    actions, contexts = pie_payloads()
    ids = read("scripts/interaction/app_action_id.gd")
    router = read("scripts/interaction/handlers/library_action_handler.gd") + read("scripts/interaction/handlers/modules_action_handler.gd")
    hub = read("scripts/ui/hub_screen.gd")
    board = read("scripts/ui/board_screen.gd")
    asset_view = read("scripts/ui/asset_library_view.gd")
    module_view = read("scripts/ui/module_library_view.gd")
    module_picker = read("scripts/ui/module_picker_panel.gd")

    assert "library.clear_selection" in actions["group.library.resource"]["children"]
    assert "library.clear_selection" in actions["group.board_library.resource"]["children"]
    assert "modules.clear_selection" in actions["group.module.resource"]["children"]
    board_modules_root = {item["action"] for item in contexts["board_modules"]["items"]}
    assert "modules.clear_selection" in board_modules_root

    assert "const LIBRARY_CLEAR_SELECTION:" in ids
    assert "const MODULES_CLEAR_SELECTION:" in ids
    assert "BOARD_LIBRARY_CLEAR_SELECTION" not in ids
    assert "BOARD_MODULES_CLEAR_SELECTION" not in ids
    assert "AppActionId.LIBRARY_CLEAR_SELECTION" in router
    assert "AppActionId.MODULES_CLEAR_SELECTION" in router
    assert "action_clear_library_selection()" in router
    assert "action_clear_module_selection()" in router

    assert "func action_clear_library_selection() -> bool:" in hub
    assert "func action_clear_module_selection() -> bool:" in hub
    assert "func action_clear_library_selection() -> bool:" in board
    assert "func action_clear_module_selection() -> bool:" in board
    assert "func clear_interaction_selection() -> bool:" in asset_view
    assert "func clear_interaction_selection() -> bool:" in module_view
    assert "func clear_interaction_selection() -> bool:" in module_picker
