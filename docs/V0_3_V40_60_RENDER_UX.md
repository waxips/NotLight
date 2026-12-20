# NotLight 0.3 — v40_60 Render & UX Stability

Development preview based on v40_59. The original pen path, existing plain text/formula stores, dependency installation and board schema are retained. The changes below are source-level changes; the Godot editor and GPU were not available for verification in the preparation environment.

## Rendering

- Marker/pencil: the live preview uses a maximum of 96 sampled/simplified points and an 18,000 sweep-work budget. It omits the extra antialias fringe. Completed strokes use a world-space coverage cache (up to 256 entries / 400,000 counted vertex/index units, with raw and simplified input points counted). Cache keys include points, width and edge width; the original inputs are checked against collisions. Failed coverage attempts are cached as well. The original persisted stroke path is not modified. Exceptionally complex contours can still use the existing bounded polyline fallback, which may exhibit alpha overlaps; the simplified live preview can differ slightly from the final geometry. Different strokes intentionally blend with each other.
- Rich objects: a bounded retained canvas per prepared document stores draw commands; it is not one node per cell/word. Camera transforms update placement/scale rather than rebuilding the per-word display list. A layout revision, palette, world size or settled density change invalidates the commands. Density buckets 1/2/4/8 use hysteresis. Existing 24-document cache and per-frame creation/math-request budgets remain; smaller objects and documents beyond budget use placeholders. No measured FPS claim is made. The bounded cache can still require rebuilding when moving between disjoint groups of documents.
- Tables: center the logical content in the object's bounds, preserving explicit Markdown column alignment. Formula-only cells with unspecified alignment center by default; prose remains left aligned. Cell contents are vertically centered. Rows grow when content cannot fit a requested minimum height.
- Math: explicit dollar-delimited math (including inequalities and absolute values) is no longer rejected by the heuristic for undelimited expressions. Preserve code fences/inline code. Rich math requests a 768-pixel target extent instead of 384, reuses the compact ink atlas and mipmaps, and reserves sizes from surrounding text and the expression's vertical structures. This is a bounded raster renderer with an approximate em-based layout, not a fully vector typographic math engine; it may still look soft at extreme zoom. More detailed masks can use more cache memory.

## Editing and UI

- Rich document/table editor targets 1240 × 850 logical UI units, clamped to 94% of the available screen. The document preview fits its pane; wide tables can scroll. Window border overrides remove the default embedded border and retain the rounded themed shell. Scrollbar style follows semantic theme colors.
- Table width/height controls operate in logical pixels: 0 = automatic, otherwise 40–1200. Row height is a minimum, so text is not clipped. Drag the right edge of a cell to resize its column, or the bottom edge to resize its row. A guide is shown during the drag, then layout is updated on release. The other automatic columns redistribute available space. Sizes are stored in the built-in module's instance_state (`column_widths`, `row_heights`, optional v1 fields). Old documents without these fields retain automatic sizes. Editing/creating still uses the board command history. The size settings are not encoded in copied Markdown, which has no standard for this metadata.
- Object context toolbars use z=220, above board/module surfaces and below the fixed interface (z=300 and higher); their sibling order is also moved behind fixed controls for GUI hit testing.
- Text selection uses WCAG sRGB relative luminance and contrast ratio to select a theme-based or neutral opaque background and readable foreground. Target text contrast is 4.5:1; contrast of the selection against the unselected background is a separate visibility goal of 3:1. Applies to shared input styles, AI rich text and the ordinary board text editor's custom selection renderer, using the card's composited background. Selection overlay now draws after the active card. Not a full WCAG audit.

## Validation and testing

- Python regressions and static integration contracts: 489 passed, 1 skipped (network restriction). The v40_59 cache contract was updated to check equality of the original points before simplification; pen-path contracts are retained.
- Project structure, release hygiene and all four locale bundles (2923 keys each) pass validation.
- Added Godot smoke assertions for explicit LaTeX delimiters, bold/math coexistence, sizing, board serialization/undo/redo, and selection contrast; not executed here. The new drag behavior, first-opening window size, z-order interaction, visual rendering and performance require Godot 4.4.1 runtime testing on the target device.

## Suggested manual acceptance checks

1. Draw and zoom marker/pencil at 100%, 400%, 800%; compare the previous pen. Use self-crossing and closed trajectories. Measure FPS at the same board/zoom in both versions.
2. Insert a table containing `$|x|$`, `**If $D>0$, two roots**`, a long prose cell and `:---:` alignment. Resize columns and rows by both controls, save/reopen, Undo/Redo.
3. Open editors on a small and large screen; verify footer, theme, scrolling, selection and the primary toolbar when a context toolbar overlaps it.
4. Open an existing green text card and select text. Check selection and copy; repeat in the light and dark themes.
5. Pan/zoom around many documents; compare the same view to v40_59. Ensure mathematical masks appear after motion settles.
