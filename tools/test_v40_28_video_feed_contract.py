#!/usr/bin/env python3
from pathlib import Path
import json

ROOT = Path(__file__).resolve().parents[1]

def read(path: str) -> str:
    return (ROOT / path).read_text(encoding='utf-8')

failures: list[str] = []

def require(path: str, needles: list[str], label: str) -> None:
    text = read(path)
    missing = [needle for needle in needles if needle not in text]
    if missing:
        failures.append(f"{label} missing in {path}: {missing}")

require('scripts/assets/asset_catalog.gd', ['"liked": bool(source.get("liked", false))'], 'durable Resource like')
require('scripts/assets/asset_library_service.gd', [
    'signal asset_like_changed(asset_id: String, liked: bool)',
    'func is_asset_liked(asset_id: String) -> bool:',
    'func set_asset_liked(asset_id: String, liked: bool) -> bool:',
    'asset_like_changed.emit(clean_id, liked)',
], 'targeted like service')
require('scripts/core/resource_shuffle_queue.gd', [
    'class_name ResourceShuffleQueue',
    'rng.randi_range(0, index)',
    'posmod(_current_index + delta, _resource_ids.size())',
], 'random closed-loop queue')
require('scripts/ui/video_feed_overlay.gd', [
    'class_name VideoFeedOverlay',
    'set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)',
    'AssetKinds.VIDEO',
    '_queue.rebuild(ids, _random)',
    'MOUSE_BUTTON_WHEEL_DOWN',
    'InputEventPanGesture',
    'mouse.double_click',
    '_set_current_liked(true, true)',
    'ResourceReferenceFormatter.markdown_embed(hash_sha256)',
    'VideoPaletteExtractor.from_texture(texture)',
    'AspectRatioContainer.STRETCH_FIT',
], 'fullscreen video Feed UX')
require('scripts/ui/asset_library_card.gd', ['heart_filled.svg', 'func set_liked(liked: bool) -> void:'], 'Library like display')
require('scripts/ui/spatial_resource_cell.gd', ['heart_filled.svg', 'func set_liked(liked: bool) -> void:'], 'Spatial Library like display')
require('scripts/ui/asset_library_view.gd', ['signal feed_requested', 'feed_requested.emit()', 'library.asset_like_changed'], 'Library Feed entry')
require('scripts/ui/hub_screen.gd', ['var _feed: VideoFeedOverlay', 'func action_open_feed() -> bool:', '_feed.apply_interaction_context(context)'], 'Hub Feed integration')
require('scripts/ui/board_screen.gd', ['var _feed: VideoFeedOverlay', 'func action_open_feed() -> bool:', '_feed.apply_interaction_context(context)'], 'Board Library Feed integration')
require('scripts/interaction/handlers/video_feed_action_handler.gd', [
    'class_name VideoFeedActionHandler', 'AppActionId.LIBRARY_OPEN_FEED', 'AppActionId.FEED_TOGGLE_LIKE', 'AppActionId.FEED_CLOSE'
], 'Feed semantic action handler')
require('scripts/interaction/app_action_router.gd', ['VideoFeedActionHandler.new()'], 'Feed handler registration')

contexts = json.loads(read('config/pie/contexts.json'))['contexts']
feed = next((c for c in contexts if c.get('surface') == 'feed'), None)
if feed is None:
    failures.append('Feed Pie context missing')
else:
    actions = {item.get('action') for item in feed.get('items', [])}
    required = {'feed.previous', 'feed.next', 'feed.toggle_playback', 'feed.toggle_like', 'feed.close', 'group.resource.references'}
    missing = sorted(required - actions)
    if missing:
        failures.append(f'Feed Pie actions missing: {missing}')
    forbidden = {'resource.add_to_board', 'resource.add_to_board_and_return'} & actions
    if forbidden:
        failures.append(f'Feed must not expose board teleport actions: {sorted(forbidden)}')

actions_doc = json.loads(read('config/pie/actions.json'))['actions']
by_id = {a.get('id'): a for a in actions_doc}
views = by_id.get('group.library.views', {})
if 'library.open_feed' not in views.get('children', []):
    failures.append('Library views Pie group does not expose Feed')

shader = read('assets/shaders/feed_ambient_gradient.gdshader')
for needle in ['uniform vec4 color_a', 'uniform vec4 color_b', 'uniform vec4 color_center']:
    if needle not in shader:
        failures.append(f'ambient gradient shader missing: {needle}')

# Feed must stay ephemeral: random queue state is runtime-only and no settings/history store is used.
feed_text = read('scripts/ui/video_feed_overlay.gd')
# Godot 4.4.1 @GlobalScope key constants are KEY_PAGEUP / KEY_PAGEDOWN.
for invalid_key_constant in ['KEY_PAGE_UP', 'KEY_PAGE_DOWN']:
    if invalid_key_constant in feed_text:
        failures.append(f'Feed uses invalid Godot 4.4.1 key constant: {invalid_key_constant}')
for required_key_constant in ['KEY_PAGEUP', 'KEY_PAGEDOWN']:
    if required_key_constant not in feed_text:
        failures.append(f'Feed keyboard navigation missing Godot 4.4.1 key constant: {required_key_constant}')
for forbidden in ['view_history', 'feed_history', 'save_feed', 'set_feed_history']:
    if forbidden in feed_text.lower():
        failures.append(f'Feed unexpectedly persists viewing history via token: {forbidden}')

if failures:
    raise SystemExit('v40.28 Feed contract failed:\n- ' + '\n- '.join(failures))
print('v40.28 fullscreen randomized video Feed contract passed.')
