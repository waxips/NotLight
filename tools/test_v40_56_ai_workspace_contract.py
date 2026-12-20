# SPDX-License-Identifier: GPL-3.0-or-later
"""Static source contracts; runtime assertions live in notlight_ai_smoke_test.gd."""
from pathlib import Path
import json
import re

ROOT = Path(__file__).resolve().parents[1]

def source(name):
    if name == "markup":
        return (ROOT / "scripts/rich/rich_markup.gd").read_text(encoding="utf-8")
    if name in ("preview", "create_command", "plan"):
        return (ROOT / "scripts/transform" / f"content_{name}.gd").read_text(encoding="utf-8")
    return (ROOT / 'scripts/ai' / f'notlight_ai_{name}.gd').read_text(encoding='utf-8')

def test_shared_scanner_matches_code_and_math_boundaries():
    # GDScript and Python JSON strings share the escaping used in this regex.
    literal = re.search(r'pattern\.compile\(("(?:\\.|[^"\\])*")\)', source('markup')).group(1)
    pattern = re.compile(json.loads(literal))
    text = r'```py' + '\n' + r'$x$' + '\n' + r'``` and `$$y$$` then $$x^2=4$$ and \(C\) and \[a+b\]'
    found = list(pattern.finditer(text))
    assert len(found) == 5
    assert found[0].group(0).startswith('```') and found[1].group(0) == '`$$y$$`'
    assert found[2].group(1) == 'x^2=4'
    assert found[3].group(3) == 'C'
    assert found[4].group(2) == 'a+b'
    assert 'looks_like_math' in source('markup')
    assert 'NotLightAiMarkup.segments(answer)' in source('answer')
    assert 'NotLightAiMarkup.segments(source)' in source('rich_text')

def test_rich_chat_and_separate_settings():
    panel = source('panel')
    transcript = source('transcript')
    assert '_main_box.visible = not opened' in panel
    assert '_advanced_box.hide()' in panel
    assert 'AiUserCard' in transcript and 'AiAssistantCard' in transcript
    assert '_bodies[common].set_live_text' in transcript
    assert 'message_action.emit(action, content)' in transcript
    assert 'MAX_CARDS: int = 16' in transcript
    assert 'NoteInlineMarkup.escape_bbcode' in source('markup')
    assert 'request_texture(record, EXTENT)' in source('rich_text')

def test_draft_guards_and_filtered_links():
    panel = source('panel')
    assert '_send.disabled = busy or _pending_plan != null' in panel
    assert 'if _plan_dirty:\n\t\treturn' in panel
    assert '_preview.show_plan(_board, null)' in panel.split('func _mark_plan_dirty()',1)[1].split('\n\nfunc ',1)[0]
    editor = source('plan_editor')
    assert '_link_checks[index].button_pressed and mapping.has(edge.x) and mapping.has(edge.y)' in editor
    assert 'NotLightAiPlan.parse(JSON.stringify' in editor
    assert 'plan.layout_mode = _layout_choice.selected' in editor

def test_preview_and_creation_share_native_presentation():
    preview = source('preview')
    command = source('create_command')
    assert 'runtime.model' not in preview and 'execute_command' not in preview
    assert 'FormulaStore.compact_frame' in preview
    assert 'TextLayoutUtils.wrap_text_rich' in preview
    assert 'item.rendered_text' in command and 'item.style_runs' in command
    assert 'NotLightContentPlan.connection_anchors' in command and 'NotLightContentPlan.connection_anchors' in preview
    assert 'runtime.begin_change_batch()' in command
    assert 'enum Layout { COLUMN, GRID, ROW }' in source('plan')
