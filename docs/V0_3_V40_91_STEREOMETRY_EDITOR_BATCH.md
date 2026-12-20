# NotLight 0.3.0 · v40_91 — Stereometry editor, label layout & JSON batches

Base: v40_90 Native Stereometry. Source update; Godot 4.4.1; GPL-3.0-or-later. Board schema remains 13, native object state version 1. No new dependencies.

## Native ID and compatibility

The new built-in ID is `notlight.native.stereometry`. The ID `notlight.stereometry` is deliberately **not** recognized as built-in; it remains available to the separate experimental module, including the original SDK contract. No automatic alias or live-data migration is performed, because these two objects previously had an ambiguous shared ID. For native objects created in v40_90, replace the exact module_id in trusted clipboard JSON, or use `tools/migrate_v40_90_native_stereometry.py` for an explicitly selected export. Never apply this to third-party module data or ambiguous mixed boards. The utility checks native-shaped state and package checksums, recurses into embedded boards, updates top-level dependency metadata and preserves binary payload bytes; it writes a different output file. State shape is not proof of origin. Example:

```
python tools/migrate_v40_90_native_stereometry.py OldNativeBoard.notlight-board MigratedBoard.notlight-board --confirm-native-v40-90
```

Use a new board export and keep backups. Import the converted file in v40_91. The old ID is not a native fallback. The web viewer needs a separate update for the new native ID and state fields.

## Editor

- Persistent preview, scene title, local undo and copy; tabs Bodies / Points / Constructions / Appearance / Source. Native shared modal/theme, existing styled color pickers, localized RU/EN/UK/BE.
- Click a face or vertex to select its connected body; select via dropdown as alternative. Create, duplicate and delete bodies, rename them, independently edit XYZ center, scale along each axis and rotate about Z, edit edge color and face opacity. Press Enter in the name field or apply the transform/style. Preview highlights the selected body.
- Click a visible vertex or choose any point in a dropdown; create/delete free points, change XYZ, display label and visibility. Referenced points cannot be deleted independently. In a construction, click or select references; choose segment, dashed segment, vector or section; set caption, color and measurement. Existing constructions can be restyled and deleted. Esc clears pending construction references.
- Inverted drag (both axes); front/side/top/isometric reset; wheel/pinch zoom and zoom slider. Fit uses actual projected bounds so broad scenes fill available preview. Explicit zoom is persistent. No new per-frame scene/viewport. Orbit redraws only the active editor; deep state/list rebuilding is restricted to geometry edits.
- `point_names`, `body_names`, `body_types`, `zoom` and face `mesh` are optional new fields; no changes to XYZ geometry. Mesh presets suppress smooth internal edges but retain creases/silhouettes. Existing explicit faces remain explicit. New label layout reserves point markers, right-angle markers, and header/footer; a bounded greedy search tests alternate label positions using spatial buckets. In dense scenes, labels without a free location may be omitted rather than overlap; zoom/enlarge the card, rotate, or hide unnecessary labels. It is not a full constraint solver or exact occlusion engine.
- Bodies are face-connected components; shared vertices join them. Body transforms affect the selected component's vertices, not separately defined construction points. Sections are explicit polygons, not parametric constraints, so after changing a body, a section with independent vertices may need rebuilding. Duplicating a body duplicates its faces, not unrelated annotations. Deleting a body deletes constructions referencing its vertices; independent points remain. The editor history retains up to 32 geometry edits. Individual arbitrary polyhedral faces still use Source. No WebGL/SubViewport or mesh library is introduced.

## Clipboard batch v1

Three input forms, with plain Ctrl+V outside a text editor:

1. `{"schema":"notlight.objects","version":1,"objects":[...notlight.object entries...]}`
2. JSON array of those entries.
3. Consecutive JSON objects, separated by whitespace or directly adjacent (no Markdown fence).

An entry is the existing `{"schema":"notlight.object","version":1,"module_id":"...","state":{...}}`, or a formula entry with `"type":"formula","state":{"source_latex":"..."}`. Supported: native visuals, rich document/table (self-contained source; no dangling asset IDs), formula. External executable modules and nested boards are not accepted through this transport. Rich state uses version 1 and existing dimension arrays. Existing Markdown/hex tokens still follow their previous clipboard path. Max 32 entries, 1,048,576 characters total, 131,072 per entry, maximum scanner depth 32. All members validate before creation; failure aborts/rolls back the batch. Layout uses actual initial object sizes, two items per row, 32 world-unit gap; the first object's center anchors at pointer. It does not avoid other existing board objects. Both board editors select the new set. One undo/redo history entry for the batch. If a batch is invalid, no text fallback is created.

## Examples

`examples/stereometry_batch/Pyramid_6_objects_UK.json`: original practice problem, not an official exam. Right square pyramid, side 6√2 cm, lateral edge 10 cm; diagonal 12 cm, center-to-vertex distance 6 cm, height 8 cm, base area 72 cm², volume 192 cm³. Six separate objects: 3D pyramid, 3D section, planar base, planar triangle, rich solution, formula. The consecutive-text variant is equivalent; array variant contains just the two 3D models. Old v40_90 clipboard samples are included with the new ID. No new board is generated.

## Verification

- Static project validator passed; localization validator passed (3399 keys in four locales).
- 39 offline pytest tests passed, including existing geometry/chart/timeline/visual contracts, sample math, format consistency, namespace preservation, and opt-in migration checks (including recursive export and payload hash preservation).
- Added Godot smoke assertions for editor orbit direction, body selection/transform/duplicate/delete/undo, label obstacle reservation, batch envelope/array/consecutive formats, malformed tails, namespace separation, six actual entries, main/embedded runtime, nonoverlapping initial bounds, whole-batch undo/redo and retained redraw policy. **Not run**: Godot executable unavailable in authoring environment. Static Python assertions do not execute or compile GDScript. No FPS/RAM/VRAM benchmarks, actual screenshots, or platform/browser testing performed. Treat this as an experimental source iteration; keep v40_90/89 backups and run the existing Windows build + smoke tests before release.

Manual checks: create cube, sphere and prism, choose each via preview and list, adjust XYZ/scale/style, duplicate and delete, test drag and touchpad inversion, fit/zoom and angles, make a segment and a convex section, copy/reopen, insert the six-object bundle on a main and nested board, Ctrl+Z/Ctrl+Y, save/reopen, check the old experimental module appears separately, test the rhombus labels at several zoom levels. Compare frame rate and memory to v40_90 on the same board. Web Viewer RC not changed.
