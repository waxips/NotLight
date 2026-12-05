from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def test_every_pie_icon_uses_an_existing_explicit_resource_path() -> None:
    """Mirror the runtime PieDefinitionRepository icon contract statically."""
    data = json.loads((ROOT / "config/pie/actions.json").read_text(encoding="utf-8"))
    problems: list[str] = []
    for action in data["actions"]:
        icon = str(action.get("icon", "")).strip()
        if not icon:
            continue
        action_id = str(action.get("id", "<unknown>"))
        if not icon.startswith("res://"):
            problems.append(f"{action_id}: non-resource icon path {icon!r}")
            continue
        target = ROOT / icon.removeprefix("res://")
        if not target.is_file():
            problems.append(f"{action_id}: missing icon {icon!r}")
    assert not problems, "Broken Pie icon definitions:\n" + "\n".join(problems)


def test_graph_spatial_groups_share_the_canonical_cursor_icon() -> None:
    data = json.loads((ROOT / "config/pie/actions.json").read_text(encoding="utf-8"))
    actions = {str(item["id"]): item for item in data["actions"]}
    expected = "res://assets/icons/cursor.svg"
    assert actions["group.resource_graph.spatial"]["icon"] == expected
    assert actions["group.notes_graph.spatial"]["icon"] == expected
