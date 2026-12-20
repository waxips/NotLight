# NotLight 0.3 — v40_63: Embedded Board Polish

Base: v40_62 Board Spaces & Groups. Developer Preview, GPLv3+.

## Navigation

The top-left home action returns to the hub. A separate back action is available when navigation history contains a valid previous board. History records the departure camera, skips deleted/current boards, is capped at 64 entries, and is cleared on entering the hub. A failed save prevents navigation.

## Embedded boards

The active editor follows the world rectangle, screen scale and rotation of the selected card. Small/offscreen cards are brought into view on entry. The editor uses the existing native board runtime and retains the passive snapshot approach. The parent input is blocked during active editing; rich document/table editing still uses a separate editor within the application. Changes are committed as one parent history operation; local undo history lasts for the editing session.

Rich documents and tables use the existing rich commands, renderer and source editor. Image, PDF, video and audio objects use the shared asset library and existing media services. Use the media picker, supported file drops or clipboard; PDF page navigation is available for selected PDF objects. Two active video players and two active audio players are budgeted per active embedded editor. Imported library assets remain in the library if the editor is cancelled. Nested boards, board references, external modules and note portals are not supported. Mixed native paste containing an unsupported object is rejected before modification. Special paste format selection inside an embedded board is not implemented.

The embedded state budget is 2 MiB (other module types retain 512 KiB), with at most 128 distinct media references, 440000 bytes of packed stroke data, and a bounded passive PNG preview (192 KiB, at most 640x420). The passive preview is rasterized and may not capture media/formulas that have not finished loading. Pending media imports block commit. The board schema collects and remaps embedded asset references for existing resource accounting and portable package handling. Large/new embedded content is not guaranteed to open in older versions; back up boards before upgrading.

## Workspace panels

Resource/module libraries and board navigator use hidden layout warmup, deferred geometry recalculation and viewport-bounded size/scale. The existing AI panel implementation is retained. The change addresses initial minimum-size/layout propagation rather than adding separate panels.

## Verification

Run `python -m pytest -q -p no:cacheprovider tools`, `python tools/validate_project.py`, `python tools/validate_localization.py`, and `python tools/validate_release_compliance.py`. The existing Windows test scenario includes the expanded `tools/board_spaces_smoke_test.gd`, covering grouping, nested rich/media serialization, clipboard type restrictions, asset remapping and layout bounds.

Godot 4.4.1 was not available in the development environment; engine compilation, smoke-test execution, visual appearance, interaction and FPS require verification in Godot. No new external dependencies.
