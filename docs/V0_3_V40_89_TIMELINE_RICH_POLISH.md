# NotLight v40_89 — Timeline & rich layout polish

Application version remains 0.3.0. No schema change.

- Repair legacy fractional column-width vectors when the entire positive vector sums to 1; conventional positive pixel widths and auto values remain unchanged. AI specifications clarify pixel widths.
- Share default/monospace rich-text font resources across layouts. Skip sub-5-pixel glyphs instead of forcing them into smaller word boxes; proposed fix for dark overlapping glyphs and transient font lifetime. Actual visual verification required.
- Retain prepared rich blocks, graph models and geometry bounds per canvas (bounded 192); cache rich-embedded timeline layouts and editor preview layout; wrap event headings and account for their estimated height.
- Increase bounded board rich layout cache from 24 to 48, retaining existing camera-motion build budget and eviction of offscreen entries. This can increase memory usage; not a measured FPS improvement.
- Existing runtime smoke tests extended for fractional width compatibility and nested block reuse. Python suite: 589 passed, 1 skipped, 1 pre-existing warning. Godot not available; runtime tests, export, actual visuals/FPS not run.
- Three updated educational packages delivered separately: 73 tables repaired; 70 sets of pedagogical cues instead of repeated instructions; 70 question-only nested previews; practice cards converted to plain text, 22 redundant AI exercise cards removed. Existing media bytes preserved. New board IDs allow side-by-side import. All 3 pass portable package validator; top-level rectangles checked for overlap. No rendering test.
- Full source archive and overlay patch contain only source changes, not large atlases. No new dependencies. No changes to Web Viewer source; separate updated prompt.
