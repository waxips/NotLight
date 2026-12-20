# SPDX-License-Identifier: GPL-3.0-or-later
"""Source contracts and executable regex checks; Godot smoke covers runtime."""
from pathlib import Path
import json
import re
ROOT = Path(__file__).resolve().parents[1]

def read(name):
    return (ROOT / name).read_text(encoding='utf-8')

def ai(name):
    if name == "markup":
        return (ROOT / "scripts/rich/rich_markup.gd").read_text(encoding="utf-8")
    return read(f'scripts/ai/notlight_ai_{name}.gd')

def fn(text, name):
    return text.split(f'func {name}(',1)[1].split('\n\nfunc ',1)[0]

def test_close_is_idempotent_and_ownership_guarded():
    panel = ai('panel')
    close = fn(panel, 'close_panel')
    assert 'if _closing or not visible:' in close
    assert close.index('_closing = true') < close.index('_release_panel_focus()')
    assert close.index('\n\thide()') < close.index('_set_settings_visible(false)')
    assert '_cancel_request()' not in close
    assert '_profile_scroll.visible == opened' in fn(panel, '_set_settings_visible')
    board = read('scripts/ui/board_screen.gd')
    sync = fn(board,'_sync_spatial_input_ownership')
    assert 'if _syncing_spatial_ownership:' in sync and '_flush_spatial_input_ownership.call_deferred()' in sync
    assert '_syncing_spatial_ownership = false' in sync

def test_geometry_and_compact_composer():
    panel=ai('panel')
    assert 'frame.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO' in panel
    assert 'await get_tree().process_frame' in panel and 'serial != _open_serial' in panel
    assert 'modulate.a = 0.0' in fn(panel,'open_panel')
    assert 'modulate.a = 1.0' in fn(panel,'_settle_open')
    assert '_send.custom_minimum_size = Vector2(42.0, 42.0)' in panel
    assert 'arrow_up.svg' in panel and '_send.visible = not busy' in panel
    assert 'size = Vector2(width, height)' in fn(panel,'_update_geometry')
    assert 'get_combined_minimum_size()' not in fn(panel,'_update_geometry')
    assert '_messages.visible = view == null' in ai('transcript')

def test_display_math_and_real_font_variation():
    rich=ai('rich_text')
    assert 'extends VBoxContainer' in rich and 'TextureRect.STRETCH_KEEP_ASPECT_CENTERED' in rich
    assert 'AiMathCard' in rich and 'StyleBoxEmpty.new()' in rich
    assert 'clip_contents = true' in ai('transcript')
    theme=read('scripts/ui/notlight_theme.gd')
    assert '_add_variation(theme, &"AiRichText", &"NoteRichText")' in theme
    assert 'note_bold_font.font_weight = 700' in theme

def test_context_is_captured_not_recaptured_for_old_messages():
    panel=ai('panel')
    assert '_pending_context = context.duplicate(true)' in fn(panel,'_send_prompt')
    assert '_pending_context.duplicate(true)' in fn(panel,'_add_display_pair')
    assert '_pending_request_text' in fn(panel,'_remember_exchange')
    assert '_history.clear()' in fn(panel,'_scope_changed')
    assert 'context_requested.emit(snapshot.duplicate(true))' in ai('transcript')
    assert 'popup_centered_clamped' in fn(panel,'_show_context_snapshot')
    assert 'SELECTED PREVIOUS ASSISTANT ANSWER' in panel

def test_extended_math_regex_and_code_boundaries():
    markup=ai('markup')
    literal=re.search(r'pattern\.compile\(("(?:\\.|[^"\\])*")\)',markup).group(1)
    pattern=re.compile(json.loads(literal))
    text=r'\begin{aligned}x&=3\end{aligned} then \[x=2\] and ```python'+'\n'+r'\begin{aligned}x&=3\end{aligned}'+'\n```'
    found=list(pattern.finditer(text))
    assert len(found)==3 and found[0].group(5)==r'\begin{aligned}x&=3\end{aligned}'
    assert found[1].group(2)=='x=2' and found[2].group(0).startswith('```python')
    valid_literal=re.search(r'valid\.compile\(("(?:\\.|[^"\\])*")\)',markup).group(1)
    allowed=re.compile(json.loads(valid_literal))
    assert allowed.fullmatch('-4x = -20 + 8') and allowed.fullmatch('(-4) · 2 = -8')
    assert not allowed.fullmatch('Перенесём -8 вправо')
    assert 'is_standalone_math(line.strip_edges())' in markup

def test_local_export_does_not_expand_model_permissions():
    plan=ai('plan')
    local_plan = read('scripts/transform/content_plan.gd')
    assert 'MAX_ITEMS: int = 12' in plan and 'MAX_LOCAL_ITEMS: int = 48' in local_plan
    assert 'MAX_LOCAL_TOTAL_CHARS: int = 24000' in local_plan
    assert 'MAX_LOCAL_ITEMS if local_edit else MAX_ITEMS' in plan
    assert 'NotLightAiPlan.parse(answer)' in ai('panel')
    assert 'NotLightAiAnswer.to_plan(answer, false)' in fn(ai('panel'),'_insert_answer')
    assert '"links": edges}), true)' in ai('plan_editor')
    assert 'relative.append(bounds)' in fn(local_plan,'layout')
    assert 'Vector2.LEFT, Vector2.UP' in fn(local_plan,'layout')

def test_locales_and_runtime_regressions_present():
    keys=['ai.context.attachment','ai.context.snapshot','ai.context.copy_json','ai.context.memory','ai.plan.relocate','ai.error.no_math']
    for language in ('ru','en','uk','be'):
        strings=json.loads(read(f'localization/core/{language}.json'))['strings']
        assert all(strings[key] for key in keys)
        assert '{count}' in strings['ai.context.attachment']
    runtime=read('tools/notlight_ai_smoke_test.gd')
    assert 'Recursive close did not settle' in runtime
    assert 'Previous board context missing from history' in runtime
    assert 'Long mixed answer exceeds old model-only limit' in runtime
