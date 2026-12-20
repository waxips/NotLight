# v40_81 — Geometry performance and editor UX

Base: v40_80 Native Geometry Source, Godot 4.4.1. Application version remains `0.3.0-rc1`. No additional runtime dependencies and no change to the portable package, geometry state schema or rich embed tokens. The existing demonstration board is retained byte-for-byte. The v40_80 notes describe the historical first iteration; this document supersedes its editor and cache instructions.

## Rendering

- Native geometry uses `NotLightGeometryRetainedCard` under the existing native-content screen layer. Resolved geometry and CanvasItem draw commands are reused; panning/zooming changes position, rotation and scale rather than regenerating the entire diagram. Stable density buckets use hysteresis and only settle when camera input is quiet. State, world-size or palette changes invalidate the card. The module store's state reference is safe to reuse because the store replaces state dictionaries when editing/restoring records.
- At most 64 retained geometry cache entries; eviction prefers offscreen entities. Cold geometry builds share the existing visual build budget (2 per process iteration). Tiny geometry and uncached figures during motion show a lightweight surface placeholder; the full figure returns after motion. If more than 64 detailed figures are simultaneously visible, the extras use immediate rendering when stationary and a placeholder during movement. Offscreen/hidden/deleted cards are hidden or released; board reset clears the cache.
- The decorative grid is one shared palette-neutral texture (one textured rectangle per visible geometry) instead of 266 circle calls per grid. Mathematical elements remain vector geometry. Solid polygon and arc outlines are batched into polylines, with bounded adaptive arc subdivision. The same renderer is used by rich-content layouts and the editor. Rich cards already retain their commands in the board renderer.
- Simple vector shapes and graphs use lightweight paint siblings on the same ordered content layer, retaining their previous render functions; this prevents the new retained geometry children from always appearing on top of them regardless of z-order. Transient/uncached placeholders still use the existing immediate path. Test overlaps, transforms and graph formula updates in Godot.
- Measurement labels are positioned away from the segment/angle stroke and lengths no longer display redundant trailing decimal zeros. Automatic collision avoidance for arbitrary labels is not implemented.

## Editor

- Three tabs: Construct, Appearance, Source. The source occupies its own view with the existing InspectorTextEdit style. Invalid JSON disables Apply and prevents leaving the source tab until corrected or restored to the latest valid state.
- New objects start blank. Example remains available. Choose Circle, click the center, then move and click a point on the circumference. Other ordinary tools also create free points on empty clicks or reuse nearby existing points. Polygon closes by clicking its first vertex or Finish polygon; at least three vertices. Derived construction tools select existing points in the indicated order. Localized instructions change with each step.
- The current construction is previewed while moving the cursor (circle outline or next segment guide). Right-click, Escape or Cancel construction discards pending auto-created points. Apply is disabled while a multi-point construction is incomplete. A bounded local undo history restores whole edits, including auto-created points for a completed figure. Clear and Example are undoable. Cancel in the outer dialog discards the entire draft, and Apply retains existing board-level command semantics.
- Select / drag moves free points; dependent points remain calculated. A point inspector shows coordinates and rename/delete actions. Click an element outline or use the Appearance selector to edit it. Style defaults for new elements are applied explicitly, separate from existing element edits. Irrelevant styling controls are disabled. Equality/parallel marks are explicit annotations, not constraints.
- Color uses the shared NotLight popover, swatches and a labeled hex-color button. Optional numeric controls omit the default RGB/HSV/RAW mode row. Popup indicators and option-button styles use the application palette. There is no global redesign of every engine widget.
- Same editor is used for main and embedded boards and for rich table/document embeds. Rich embeds remain independent editable copies, not live references or direct drag surfaces in reading mode.

## Hub

Board pagination is a centered, compact, lightly translucent capsule with previous/next arrows, localized accessible tooltips, a page counter and disabled states. Hidden on one-page results. Existing page size, filters and page navigation are unchanged.

## Validation and local acceptance

The authoring environment has no Godot executable and cannot reach the engine download. Static Python contracts and project/localization validators were executed. New runtime smoke cases are registered in the existing `tools/visual_objects_smoke_test.gd` Windows build gate, but are **not executed here**. There is no measured FPS result or screenshot of the revised UI. Test in your local Godot 4.4.1 before publishing.

Suggested acceptance sequence:
1. Open the same `examples/NotLight_Native_Geometry_Demo_UK.notlight-board` under the same display/settings as v40_80. Let the board settle. Compare continuous pan, zoom in/out, idle FPS, and render frame time (ideally median and 95th percentile). Repeat with a larger board and after switching themes.
2. Create a blank Geometry, use Circle with two canvas clicks, polygon with closure, midpoint with existing points; cancel midway, undo, drag a free point and edit appearance. Check Source validation and restoration.
3. Edit geometry and a graph in a rich table and a document; reopen/import the old demo. Verify rotate, resize, overlap/z-order, duplicate, delete, undo/redo, and board navigation.
4. Check light/dark/custom palettes, the color popover, narrow modal layout, and hub pages with filters.

The first iteration's native object, tables, documents and imported demo were confirmed by the user's screenshots. Those screenshots do not verify this second iteration.
