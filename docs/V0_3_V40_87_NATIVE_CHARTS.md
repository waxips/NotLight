# NotLight 0.3.0 · v40_87 Native Charts

Base: v40_86 Build Readiness. Application version changed from 0.3.0-rc1 to 0.3.0 as requested; current Windows release examples updated. Existing historical notes remain unchanged. No new dependencies, no new file container or board schema version. Web Viewer source is not part of this archive and is not changed.

## Implementation

- `notlight.chart`, state schema 1: normalized JSON state and bounded data model; 12 chart kinds. Signed Cartesian values, numerical scatter X, separate positive/negative stacks, raw-sample histogram, interpolated-quartile min–max box plot, heatmap. Pie/doughnut first series, at most eight categories; editable category palette.
- Themed editor with Data, Appearance and Source; paged editable cells, explicit row/series actions, CSV/TSV/Markdown import, live preview, error status, last valid source recovery, per-series/category colors. Apply creates one undoable native edit via the existing command pipeline. Source can copy a `notlight.object` JSON envelope; contextual button copies a compact rich token.
- Shared CanvasItem renderer for board, editor and rich embeds. Standalone retained card changes transforms on camera motion, rebuilds on data/extent/palette/density changes; existing ordered native layer and culling reused. No claim about measured frame rate until runtime verification.
- Chart creation available in the module picker and mini-board menu. Chart tokens are recognized in rich documents/tables, with the same editor and independent copies. Paste handles supported native JSON in main and mini-boards. AI context, object spec, package generation spec, package validator and four locales updated.
- Demo `examples/NotLight_Chart_Laboratory_RU.notlight-board`: 45 top-level entities, 12 standalone charts, 3 rich embeds. All datasets are illustrative; no assets or external modules. Older viewers without Chart support need an implementation update.

## Verification

586 Python tests passed, 1 skipped, 1 existing SyntaxWarning. Static project validator passed; localization validator passed (3264 keys in each of four locales); release hygiene passed with no warnings. All six example packages passed the Python binary validator. `tools/chart_smoke_test.gd` is added to the Windows pre-export pipeline; it tests schema, all chart kinds, renderer instantiation, CSV/TSV/Markdown, histogram endpoint, quartiles, rich layout, create/undo/redo/roundtrip, retention and editor validation. Godot 4.4.1 is not installed in the authoring environment, so actual engine parsing, rendering, UI ergonomics, import, FPS and export were not tested. Static checks do not substitute for these.

## Limits

120 rows, 8 series; rich embed hex max 16000, rich layout max 8 distinct charts. Pie/doughnut max 8 categories. No chart-to-table live links, regression fitting, external data fetch, or arbitrary scripts. Box whiskers are explicitly min–max. Heatmap scale is sequential; high-density labels may be skipped. Histogram and pie/doughnut display only first series; unsupported appearance toggles are disabled. The demo is for manual testing, not a benchmark of FPS.
