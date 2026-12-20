# NotLight 0.3 / v40_94 — chess and geometry polish

Base: v40_93. No new board schema version and no new runtime dependencies.

## Chess

- Twelve original generated 256×256 RGBA PNG textures, a consistent shared scale and baseline, bundled locally. No Chess.com or Lichess graphics imported. Earlier SVG pieces remain unused for reversible overlay patching. The user-supplied walnut board is unchanged; confirm redistribution rights before publication.
- Theme-aware rounded card, framed board, compact side-to-move pill, muted coordinates, centered square layout for rectangular objects. At small sizes, the renderer hides header and coordinate gutters to prioritize the position.
- Rotate button on the shared visual context toolbar (main board and embedded board). It changes only orientation, uses the existing undoable state command, and respects locked objects through the existing command guard. FEN, coordinates, and side-to-move are not changed.
- Preview gets a larger minimum size and themed toggles. Existing FEN state schema and module ID are unchanged.

## Geometry and labels

- A conditional perpendicularity marker no longer becomes an unrelated arc after moving a vertex. Legacy `right:true`, unmeasured, unlabeled (or 90°-labeled) markers are interpreted as conditional. New optional `right_only` can be edited in Appearance → Only show at 90°. The 90° tolerance is 0.01 radians (about 0.57°).
- A live measured angle updates from the current rays. Ordinary unlabeled arcs use `right_only:false`. Coincident/nearly collapsed rays and extremely small angles are skipped rather than drawing unstable marks. Arc radius and additional marks are bounded by the shorter ray. Drawing, collision reservation and hit-testing share one path generator. Fixed custom labels are not automatically recalculated; use `measure:true` for live values. These are visual annotations, not geometric constraints.
- Shared planar/spatial label layout limits the distance between leader endpoint and its originating feature based on font and projected construction size. Distant card-margin fallback is removed; nearby alternatives are tried instead. In very dense constructions a label can be omitted if no collision-free local position exists. Parallel marks also participate in stroke collision detection.

## Packaging and checks

The existing export preset includes all imported resources, so PNGs are discovered by Godot without extra build dependencies. Existing Windows build smoke-test invocations now run expanded chess and planar geometry checks. Optional recognition logic and installers from v40_93 are unchanged; detection was reported working by the project owner. The new download/removal paths still require Windows testing. Web Viewer source was not modified; use the PNG asset mapping instead of the earlier SVG mapping when updating it.

Offline verification: project structure, 3,429 localization keys in each of four locales, release hygiene and 52 focused Python contract tests passed. New Godot smoke assertions cover real quick flip/undo/redo, card bounds, conditional and live angles, degenerate rays and leader distance. Godot 4.4.1 and Windows are not available in the authoring environment, so these assertions, runtime visual quality, actual performance and Windows build/export have not been executed here. The preview PNG is a separately composited demonstration of the generated pieces on the supplied texture, not an actual NotLight screenshot.
