import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(relative: str) -> str:
    return (ROOT / relative).read_text(encoding="utf-8")


def _enum_members(source: str, enum_name: str) -> set[str]:
    match = re.search(rf"enum\s+{re.escape(enum_name)}\s*\{{(?P<body>.*?)\n\}}", source, re.S)
    assert match is not None, f"enum {enum_name} not found"
    members: set[str] = set()
    for raw_line in match.group("body").splitlines():
        line = raw_line.split("#", 1)[0].strip().rstrip(",")
        if not line:
            continue
        name = line.split("=", 1)[0].strip()
        assert re.fullmatch(r"[A-Z][A-Z0-9_]*", name), f"invalid {enum_name} member: {name}"
        members.add(name)
    return members


def test_every_availability_rule_reference_is_declared() -> None:
    spec = read("scripts/interaction/pie_action_spec.gd")
    declared = _enum_members(spec, "AvailabilityRule")

    referenced: set[str] = set()
    pattern = re.compile(r"PieActionSpec\.AvailabilityRule\.([A-Z][A-Z0-9_]*)")
    for relative in (
        "scripts/interaction/app_action_catalog.gd",
        "scripts/interaction/pie_definition_repository.gd",
    ):
        referenced.update(pattern.findall(read(relative)))

    missing = sorted(referenced - declared)
    assert not missing, f"AvailabilityRule references missing from enum: {missing}"


def test_every_configured_availability_string_has_repository_mapping() -> None:
    repository = read("scripts/interaction/pie_definition_repository.gd")
    mapped = set(re.findall(r'^\s*"([a-z0-9_]+)":\s*$', repository, re.M))
    mapped.add("always")

    actions = json.loads(read("config/pie/actions.json"))["actions"]
    configured = {
        str(action.get("availability", "always")).strip().lower()
        for action in actions
    }
    configured.discard("")

    missing = sorted(configured - mapped)
    assert not missing, f"Pie availability values missing repository mapping: {missing}"


def test_extract_result_rules_are_part_of_the_typed_contract() -> None:
    declared = _enum_members(read("scripts/interaction/pie_action_spec.gd"), "AvailabilityRule")
    assert {"EXTRACT_HAS_RESULT", "EXTRACT_CAN_PLACE_RESULT"} <= declared
