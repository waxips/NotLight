# NotLight v40_90 — Native Stereometry (experimental source iteration)

Base: v40_89 Timeline Rich Polish. Application version remains 0.3.0; board schema remains 13. No third-party dependency added. GPL-3.0-or-later applies.

## Implementation

- `notlight.stereometry`, state schema 1: editable Cartesian XYZ point map and polygon/segment/section records, vectors, lengths, planar section area, optional labels and colors, orthographic/perspective camera, nine body presets (cube, box, prism, pyramid, tetrahedron, octahedron, cylinder, cone, sphere), append multiple independent bodies.
- Editor: orbit with mouse, yaw/pitch, camera/visibility options, point selection + XYZ, named segment/dashed/vector and convex section construction, JSON source, copy object. Section construction works on one closed convex connected polygonal body; optional fourth reference selects it. Generated vertices are snapshots, not live constraints.
- Shared native selection tools: step yaw, projection and copy. Main board and embedded board use existing native module creation, transform, undo, state storage and clipboard paths. No new serialization envelope.
- Retained 2D CanvasItem projection of real 3D geometry. No per-object SubViewport or per-frame `_process`. Existing board culling and eviction retained; transform-only camera motion reuses CanvasItem drawing commands, with density change when zoom settles. Mesh budgets are 384 points, 640 elements, 4096 references. Rendering has painter depth sorting and adjacent-face hidden-edge classification, not a full z-buffer. Curved bodies are faceted.
- Russian, Ukrainian, Belarusian, English localization, icon, AI context record type, offline validator and build smoke test.

## Checks executed in authoring environment

- `python tools/validate_project.py`: PASS.
- `python tools/validate_localization.py`: PASS (3359 canonical keys, 4 locale bundles).
- `python -m pytest -q tools/test_v40_90_stereometry_contract.py tools/test_v40_88_timeline_contract.py tools/test_v40_87_chart_contract.py tools/test_v40_80_geometry_contract.py`: 16 passed. Covers offline JSON data, mathematical coordinates, invalid references, and static integration contracts. It does NOT execute GDScript.
- Godot 4.4.1 executable is unavailable in this container; external download unavailable. GDScript parser, runtime smoke, visual UI, FPS/RAM/VRAM, save/load, clipboard and actual Windows export remain unverified. `tools/stereometry_smoke_test.gd` is included and added to existing Windows export gate. Run project import and smoke locally before release. This is a source candidate, not a verified binary or release.

## Local verification

Using the existing Godot 4.4.1 executable (PowerShell example):

```powershell
& $godot --headless --path . --import
& $godot --headless --path . --script res://tools/stereometry_smoke_test.gd
```

Then create a Stereometry object on a test board and a mini-board; test all nine presets, rotation, section A B D1 of default cube, multiple bodies, copy/paste, resize, board pan/zoom, undo/redo and save/reopen. The new smoke test includes the retained-card redraw counter across 100 camera transforms; it is not an FPS benchmark. Do not overwrite the known-good v40_89 checkout before this check.

## Scope and limitations

No inline Rich Content/Timeline stereometry embedding; mini-boards can contain it as a standalone object. No live parametric constraints, analytic curved-surface rendering, exact CSG, general hidden-surface occlusion between bodies or automatic exam solving. Use manual section polygons for nonconvex geometry. Web Viewer 0.1 RC is not included or modified and does not have this renderer yet. Existing board files were not edited.

## Clipboard samples (not boards)

See `examples/stereometry_objects/README_RU.md`. NMT 21 has exact XYZ geometry for prism, diagonal section, two planar objects, Markdown solution and LaTeX formulas. Additional objects for NMT 05, NMT 08, cube, multiple bodies and CE B20 (practice variant) are included.
