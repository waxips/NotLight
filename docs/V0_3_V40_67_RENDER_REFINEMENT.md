# v40_67 — Render Refinement & Rich Polish

Developer preview based on v40_66, Godot 4.4.1. No new dependencies. Existing document and stroke serialization stays intact.

## Stroke LOD
- Independent hysteretic stroke thresholds; coarsening can be scheduled during camera motion even when existing spatial coverage is still valid. Refinement remains deferred until the camera settles. Existing per-category cooldown and overscan scheduler are retained.
- Drawing quality profiles control retained LOD thresholds and tolerance. Default balanced: full/medium/low transitions at 96%, 48%, 18% (8% hysteresis); High 90%, 43%, 16%; Ultra 76%, 36%, 13%; Eco 118%, 60%, 24%. Dense near views may still be downgraded by the existing weighted geometry budget.
- Bounded chord-window simplification of retained geometry, with conservative pixel-error targets and existing hard point caps. Cache stores local geometry, up to three variants per stroke, with an 8192-entry global limit. Weighted estimates include pen cap overhead and translucent brush geometry. Full pen drawing, stroke capture, original points, and ordinary edit/hit testing are unchanged. Hard budget can still skip strokes in extreme scenes.
- Test in settings > performance > drawing quality (custom profile). Compare developer gauges stroke_source_points, stroke_render_points, stroke_effective_lod, stroke_budget_skipped, and frame timings on the same board. No measured FPS improvement claimed.

## Rich rendering
- Rounded outer cards and matching placeholders for tables and documents; rounded passive board-space cards with inset header. The active embedded editor already uses the rounded LibraryDrawerPanel theme.
- Rich formulas use actual Typst SVG ink bounds in logical units to constrain glyph scale consistently within their existing reserved layout boxes. Raster tiers selected from screen scale with hysteresis; older texture stays visible until new one arrives. Rich cards use linear sampling like ordinary formula drawing. No layout reflow on camera changes and no changes to ordinary formula sizing.
- Formula requests may be displaced by the bounded compile/raster queues. Rich views reconcile missing requests on a 650 ms cadence, check actual service queue membership, retry orphaned requests, and keep deterministic failures sticky. Board retry is deferred during motion. Initial parsing and layout budgets preserved.

## Graphs and geometry
- Saved `show_formula` state; old standalone graphs show formula, old embedded cell graphs default hidden. Graph editor and contextual button toggle header; table cell controls allow opt-in. New cell graphs and clipboard insertions use the cell checkbox (off by default). Plot grows into freed header space; local interaction hit rectangle matches.
- Thin bounded screen-space curve width and additional zero verification on suspicious sign changes, with adaptive sampling budget preserved. Near an asymptote, a curve can still be within a fraction of a pixel of an axis; do not artificially displace mathematical coordinates. No universal guarantee for pathological/high-frequency functions.
- Eleven SVG figure icons in the main menu, context picker, and embedded board menu.

## Testing and scope
- Extended existing Godot smoke scripts with retained path, camera LOD, off-grid pole, continuous zero, contextual title and raster-tier cases. Godot not available in authoring environment; runtime and visual validation outstanding.
- Future only: table/embedded board color customization, optional TeX Live scientific diagram integration, dynamic spatial render order and graph annotations. No implementation of these directions in this release.
