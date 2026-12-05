# NotLight 0.2 — v40_52 release candidate

Based on the supplied v40_51 source archive. Source-only update, not a compiled Windows release. GPL-3.0-or-later and third-party legal files retained. Existing project version and board schema are unchanged.

## Changes

- Four complete core locale bundles (ru, en, uk, be), 2,770 canonical keys each. Existing translations were retained; missing keys translated, exact unambiguous translations reused. Fixed an obsolete OCR hint with incompatible placeholders. The locale validator now requires all four bundles, identical key sets, nonempty values, and matching named/printf placeholders. Translation wording and layout still need a native-speaker/UI review.
- Formula geometry: use the raster's aspect ratio for initial sizing when the preview exists. Existing overly-wide frames are compacted when a texture is available, preserving center and height, through the model's transform and spatial-index path (rather than only changing the visual border). Revision and bounds checks discard stale measurements; at most 16 measurements processed per frame. Derived geometry is not a new undo step and may be saved by autosave. Manually resized wide frames can also be compacted. Rendering failures do not change bounds. Back up board data before opening existing boards.
- Drawing: hide drawing palette on a real pen/eraser press on the board; select Drawing again (button or tool shortcut) to reopen it. Brush state remains unchanged.
- Board shortcuts: Ctrl/Cmd+Z, Ctrl/Cmd+Shift+Z, Ctrl/Cmd+Y and existing tool keys run via early input when board owns input, with physical-key fallback for non-Latin layouts; text editors and modal surfaces keep their own keyboard input. Existing hold-Z/Y history overlay retained.
- Rendering: actual configurable batch limit (1–9, corresponding to nine render categories); moving rebuild cap, soft per-frame budgets, viewport refresh delay, overscan and coverage retention. Changed render settings now apply to the active board, including texture upload budgets. Refresh can occur before camera stops. ECO can defer normal view updates with moving rebuild cap 0. Soft budgets are not hard deadlines; one individual rebuild is not interrupted.
- Startup: reuse core localization parsing instead of repeating it in the runtime and facade; defer BoardScreen prewarming until after initial Hub layout (1 second). Immediate board open may still pay the construction cost. No measured speedup is claimed.
- Windows setup: restore qpdf 12.4.0 from the existing pinned release hash; restore MiTeX 0.2.7 through existing archive inspection/content-digest tooling; check formula runtime. Launch the OCR and compute installers in separate PowerShell processes and propagate their exit codes. `INSTALL_ALL_WINDOWS.bat` also invokes the existing local Seshat builder. Original pinned dependencies and licenses remain; MiTeX registry archive itself is not hash-pinned (existing preparation checks package structure, manifest, and content digest).

## Suggested rendering experiment

Settings → Performance → Custom → Board rendering. Start with viewport overscan 180–220%, refresh delay 50–100 ms, moving rebuilds 2, moving budget 2–3 ms, idle budget 5–7 ms, retention 220%, total rebuilds 5. On a constrained laptop, lower overscan/budgets if memory or frame spikes become a problem; on dense boards, change one setting at a time. These are starting points, not benchmark results.

## Verification on Windows / Godot 4.4.1

1. Close the editor, back up your project **and** NotLight's user data/boards. Overlay the source archive onto the existing project. Do not delete already restored runtime files. Run the full installer only if needed (network and sufficient disk space required; Seshat builds with MSYS2). qpdf may require the Microsoft VC++ x64 redistributable.
2. Open `project.godot` and check for script parse/import errors. Run the main scene from the editor, compare time to the Hub and first board opening separately with the previous version.
3. Switch between all four languages. Check settings, drawing, Pie menus, notes, OCR, extraction and resource graph. Look for clipped labels, grammatical errors, and raw keys.
4. Open old formulas with wide frames, including a rotated formula; wait for rendering and verify hover/selection near unrelated strokes, connectors, center/height, undo/redo, and save/reopen. Create a narrow multiline formula and a wide single-line formula; edit the source. When a texture is not available, a temporary fallback frame is expected. Automatic expansion of previously compacted bounds after changing to much wider source is not implemented; resize if needed.
5. Draw, change tool color, draw again; ensure palette hides on first stroke and reopens only via tool selection. Test eraser, Ctrl+Z, Ctrl+Shift+Z, Ctrl+Y, tool keys B/M/T/V/H and 1–5 after drawing, and text editor undo separately. Verify Russian and Latin keyboard layouts and modal ownership.
6. Pan/zoom a dense board, tune the new settings while it is open, compare responsiveness and retained off-screen objects using the existing developer telemetry. Reopen settings and restart to check persistence.
7. Optional headless test: `godot --headless --path . --script res://tools/formula_smoke_test.gd` (after importing project dependencies). Run existing runtime smoke tests as well.

## Validation performed in the editing environment

Python source/contract tests and strict localization checks were run; see the delivery summary for results. Godot, Windows PowerShell, and the pinned runtime executables were not available here. The GUI, GDScript parsing in Godot, fresh dependency downloads, installer execution, and performance measurements are not verified. Treat this as a release candidate for local testing, not as a tested public release.
