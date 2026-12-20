"""Regression guards for the independent, accessible language page."""
from pathlib import Path
import json
import re
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]

def read(path):
    return (ROOT / path).read_text(encoding="utf-8-sig")

def function(src, name):
    return src.split(f"func {name}(", 1)[1].split("\nfunc ", 1)[0]

def test_existing_page_ids_are_preserved_and_navigation_is_indexed():
    src = read("scripts/ui/settings_dialog.gd")
    expected = ["CONTROLS", "INTERFACE", "AUDIO", "FEEL", "PERFORMANCE", "STORAGE", "DEVELOPER", "LANGUAGE"]
    for number, name in enumerate(expected):
        assert f"const PAGE_{name}: int = {number}" in src
    nav = function(src, "_build_navigation")
    assert nav.index("PAGE_LANGUAGE,") < nav.index("PAGE_CONTROLS,")
    assert "_nav_buttons.resize(PAGE_COUNT)" in nav
    assert "_nav_buttons[page] = button" in function(src, "_add_nav_button")
    assert "range(PAGE_COUNT)" in function(src, "_build_pages")
    assert "_build_language_page(_pages[PAGE_LANGUAGE])" in src
    assert "page >= PAGE_COUNT" in function(src, "action_show_page")

def test_language_selection_uses_existing_store_and_rebuilds_current_page():
    src = read("scripts/ui/settings_dialog.gd")
    language = function(src, "_build_language_page")
    interface = function(src, "_build_interface_page")
    assert "_locale_option" not in interface
    assert "NotLightL10n.available_locales()" in language
    assert "add_icon_item(flag, NotLightL10n.locale_label(locale_code))" in language
    assert "set_item_metadata(_locale_option.item_count - 1, locale_code)" in language
    assert "item_selected.connect(_on_locale_selected)" in language
    assert "settings.set_locale(str(_locale_option.get_item_metadata(index)))" in function(src, "_on_locale_selected")
    assert "_select_item_by_metadata(_locale_option, locale_value)" in function(src, "_refresh")
    changed = function(src, "_on_locale_changed")
    assert "var page: int = _current_page" in changed and "_show_page(page)" in changed
    store = read("scripts/settings/app_settings_store.gd")
    assert "NotLightL10n.set_locale(locale)" in function(store, "set_locale")
    assert "_commit_change()" in function(store, "set_locale")
    assert "_write_json_atomic(SETTINGS_PATH, get_snapshot())" in function(store, "save")
    assert 'locale = str(source.get("locale", DEFAULT_LOCALE))' in function(store, "_apply_dictionary")

def test_reset_language_and_interface_are_independent():
    store = function(read("scripts/settings/app_settings_store.gd"), "reset_section")
    assert '"locale"' not in store.split('"interface":', 1)[1].split('"language":', 1)[0]
    assert 'keys = PackedStringArray(["locale"])' in store.split('"language":', 1)[1].split('"audio":', 1)[0]
    assert "_apply_dictionary(current)" in store and "_commit_change()" in store
    reset = function(read("scripts/ui/settings_dialog.gd"), "_on_reset_pressed")
    assert '["controls", "interface", "audio", "feel", "performance", "storage", "developer", "language"]' in reset

def test_vector_icons_are_valid_and_translations_complete():
    src = read("scripts/ui/settings_dialog.gd")
    paths = re.findall(r'preload\("res://(assets/icons/settings/[^\"]+\.svg)"\)', src)
    assert len(set(paths)) == 14
    for path in paths:
        svg = ET.parse(ROOT / path).getroot()
        assert svg.tag.endswith("}svg") and svg.get("viewBox")
    names = {"ru": "Русский", "be": "Беларуская", "en": "English", "uk": "Українська"}
    for code, name in names.items():
        strings = json.loads(read(f"localization/core/{code}.json"))["strings"]
        assert strings[f"locale.name.{code}"] == name
        for key in ["settings.language.page_description", "settings.language.apply_hint", "settings.language.title", "settings.interface.description"]:
            assert strings[key].strip()
        assert f'"{code}": preload("res://assets/icons/settings/flag_{code}.svg")' in src
