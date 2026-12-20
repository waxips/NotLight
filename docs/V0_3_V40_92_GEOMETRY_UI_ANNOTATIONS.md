# NotLight 0.3.0 · v40_92 — Geometry UI & Smart Annotations

Base: v40_91. Source iteration, not a compiled release.

## Editor and theme

- Stereometry now displays the same button-based tab strip as planar Geometry, above scrollable controls and preview. Internal TabContainer navigation is hidden and its default panel removed. Scene title is in Appearance; Source occupies its own area. Preview minimum scales to viewport; a larger-preview button hides the controls, and selecting a tab or Escape restores them. The outer modal can still scroll on short screens.
- Native palette styling is shared for TabBar/TabContainer and PopupPanel. Stereometry color fields now use BoardColorPopover, including swatches and advanced values; other native ColorPickerButton popups explicitly inherit the active theme and receive more room for their advanced controls. This does not replace all dialogs throughout the app.
- Body scale step is 0.01 (1.00 is representable). Repeated visible point names acquire display-only occurrence suffixes, including in selectors. Underlying point IDs and saved names do not change.

## Shared annotations

- Spatial hash indexes short pieces of visible linework (including dashed lines as continuous obstacles), in addition to vertices, existing labels and right-angle markers. Segment/rectangle clipping tests actual stroke geometry, rather than blocking its entire bounding box.
- Dimension labels search normal offsets and alternate anchors along their own feature. Distant or tangential placements use a leader with an arrow pointing at the source. Last resort searches the card margins. The algorithm avoids existing label boxes and existing leaders where possible. If no safe location is found, the label is omitted as before. This is a bounded heuristic, not a global constraint solver; positions can shift while orbiting. Leader crossings with regular geometry are possible. Layout is confined to the card, not the surrounding board.
- At most 12,000 indexed stroke pieces per redraw, up to 96 per source segment; candidate search is bounded. Retained rendering is unchanged, and there are no new scene nodes per label or dependencies. Actual FPS/memory impact has not been measured. Extremely dense drawings can still omit labels or exceed the obstacle indexing budget.

## Compatibility

- No change to board schema, clipboard batch schema or built-in module ID `notlight.native.stereometry`.
- Web Viewer is unchanged.
- New `examples/stereometry_batch/Box_5_objects_UK.json` provides an author-created exam-style problem: box dimensions 3, 4, 12; diagonal 13, section 60, sine 12/13. Five separate objects.

## Verification

- Static project validator and all four locale bundles passed.
- 23 targeted Python contract/data tests passed (geometry, stereometry, batch, and v40_92).
- Godot smoke test expanded for preview controls, duplicate captions and stroke collisions, but Godot 4.4.1 is not installed in the current environment. GDScript parser, visual rendering, light/dark theme behavior and FPS require local testing. Keep v40_91 as fallback.

## Suggested local regression checks

1. Open a stereo object, switch all tabs, use the larger-preview mode, return with Escape. Check normal and small window sizes, light/dark palettes, scrollability and Source error recovery.
2. Open color controls from body and construction panels, apply/cancel, verify HEX and alpha. Check graph and chart native color popup too.
3. Open the previous rhombus and a dense drawing, inspect label-to-feature association, then orbit a multiple-solid scene. Try a large sphere and compare RAM/FPS with v40_91.
4. Copy the complete Box_5_objects_UK JSON into an empty board area, then test one Undo/Redo and nested board insertion.
