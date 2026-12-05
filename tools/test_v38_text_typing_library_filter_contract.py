import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(relative: str) -> str:
    return (ROOT / relative).read_text(encoding="utf-8")


def json_read(relative: str):
    return json.loads(read(relative))


def function_body(source: str, name: str) -> str:
    marker = f"func {name}"
    assert marker in source
    tail = source.split(marker, 1)[1]
    return tail.split("\nfunc ", 1)[0]


def test_uniform_text_fast_path_preserves_typed_array_contract() -> None:
    store = read("scripts/core/text_block_store.gd")
    body = function_body(store, "set_text(entity_id: int, value: String) -> bool:")
    assert "var next_runs: Array[Dictionary] = []" in body
    assert "next_runs.clear()" in body
    assert "next_runs.append({" in body
    # Godot 4.4 infers a ternary containing array literals as plain Array,
    # which cannot be assigned to Array[Dictionary] at runtime.
    assert "next_runs = [] if" not in body


def test_resource_library_and_board_library_share_filter_actions() -> None:
    actions = {item["id"]: item for item in json_read("config/pie/actions.json")["actions"]}
    contexts = {item["surface"]: item for item in json_read("config/pie/contexts.json")["contexts"]}
    ids = read("scripts/interaction/app_action_id.gd")
    router = read("scripts/interaction/handlers/library_action_handler.gd")
    hub = read("scripts/ui/hub_screen.gd")

    expected = {
        "library.filter_all",
        "library.filter_image",
        "library.filter_video",
        "library.filter_audio",
        "library.filter_pdf",
        "library.filter_note",
        "library.filter_used",
        "library.filter_unused",
    }
    assert set(actions["group.library.filters"]["children"]) == expected
    assert "group.library.filters" in {item["action"] for item in contexts["hub_library"]["items"]}
    assert "group.library.filters" in {item["action"] for item in contexts["board_library"]["items"]}
    assert "notes.show_graph" in {item["action"] for item in contexts["hub_library"]["items"]}
    assert set(actions["group.library.views"]["children"]) == {"library.open_spatial", "library.open_resource_graph", "library.open_feed"}

    for constant in (
        "LIBRARY_FILTER_ALL", "LIBRARY_FILTER_IMAGE", "LIBRARY_FILTER_VIDEO",
        "LIBRARY_FILTER_AUDIO", "LIBRARY_FILTER_PDF", "LIBRARY_FILTER_NOTE",
        "LIBRARY_FILTER_USED", "LIBRARY_FILTER_UNUSED",
    ):
        assert f"const {constant}:" in ids
        assert f"AppActionId.{constant}" in router

    assert "func action_reset_library_filters() -> bool:" in hub
    assert "func action_set_library_kind_filter(kind: int) -> bool:" in hub
    assert "func action_set_library_usage_filter(usage: int) -> bool:" in hub

    # The old board-prefixed filter action language is gone; both surfaces use
    # one semantic command family and dispatch to their current library view.
    assert "board.library.filter_image" not in read("config/pie/actions.json")
    assert "BOARD_LIBRARY_FILTER_IMAGE" not in ids


def test_library_views_group_has_localized_russian_label() -> None:
    ru = json_read("localization/core/ru.json")["strings"]
    assert ru["pie.group.library_views"] == "Представления"
