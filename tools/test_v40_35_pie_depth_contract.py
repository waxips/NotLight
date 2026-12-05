import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def _json(relative: str):
    return json.loads((ROOT / relative).read_text(encoding="utf-8"))


def test_static_pie_groups_never_nest_a_second_submenu_level() -> None:
    """Mirror PieDefinitionRepository's runtime depth invariant in CI.

    A context may expose one group. Every child of that group must be a leaf;
    group -> group is forbidden because NotLight's motor grammar is deliberately
    capped at one submenu level.
    """
    actions = {item["id"]: item for item in _json("config/pie/actions.json")["actions"]}

    for group_id, group in actions.items():
        children = group.get("children", [])
        if not children:
            continue
        for child_id in children:
            child = actions[child_id]
            assert not child.get("children", []), (
                f"Nested Pie submenu is forbidden: {group_id} -> {child_id}"
            )


def test_board_media_pie_flattens_extract_into_two_leaf_actions() -> None:
    actions = {item["id"]: item for item in _json("config/pie/actions.json")["actions"]}
    media = actions["group.board.tools.media"]

    # Preserve the six established media motor slots and use the final two slots
    # for Extract Frame / Clip. Do not insert group.video.extract here: that would
    # create a forbidden second submenu level under group.board.tools.
    assert media["children"] == [
        "board.media.toggle_playback",
        "board.media.toggle_repeat",
        "board.media.adjust_seek",
        "board.media.toggle_fullscreen",
        "board.media.adjust_volume",
        "board.media.close_player",
        "video.extract_frame",
        "video.extract_clip",
    ]
    assert "group.video.extract" not in media["children"]

    selection_media = actions["group.board.selection.media"]
    assert "board.media.toggle_repeat" in selection_media["children"]
    assert "group.video.extract" not in selection_media["children"]
    assert "video.extract_frame" not in selection_media["children"]
    assert "video.extract_clip" not in selection_media["children"]


def test_extract_group_is_only_used_as_a_first_level_context_submenu() -> None:
    contexts = {item["surface"]: item for item in _json("config/pie/contexts.json")["contexts"]}
    root_extract_surfaces = {
        surface
        for surface, context in contexts.items()
        if any(item["action"] == "group.video.extract" for item in context["items"])
    }
    assert root_extract_surfaces == {"feed", "resource_preview"}


def test_project_validator_mirrors_runtime_pie_depth_and_context_guards() -> None:
    validator = (ROOT / "tools/validate_project.py").read_text(encoding="utf-8")
    for guard in (
        "Nested Pie submenu is forbidden:",
        "references unknown child:",
        "references unknown action:",
        "has invalid slot:",
        "reuses slot",
    ):
        assert guard in validator
