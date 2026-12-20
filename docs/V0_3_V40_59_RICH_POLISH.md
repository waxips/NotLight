# NotLight v40_59 — Rich Content Polish & Ink

Developer Preview. Base: v40_58 Universal Rich Content. GPL-3.0-or-later.

## Rich content

- Presentation parsing protects math and code as opaque tokens and resolves headings/emphasis across the logical line. Bold, italics, strikethrough, Obsidian-style `==highlight==` are supported in the presentation subset; this is not full CommonMark/GFM. Original Markdown remains the source of truth.
- Formula worker records the exact nontransparent ink region within its existing padded raster and generates mip levels for rasters up to 1,048,576 pixels. Rich consumers use a clipped AtlasTexture with a two-pixel margin and mipmapped filtering; the standalone formula frame and sampler are not replaced. Cache accounting includes the mip overhead.
- Chat inline and display math sizing is adjusted. Long display formulas scroll horizontally. Chat/table reading scale is 0.85–1.8, controlled with the +/- buttons, Ctrl+wheel, or a platform magnify gesture over the conversation. Plain scrolling remains scrolling. Scale is session-local.
- Fenced programming code is rendered as a dedicated monospaced panel, with a copy action in chat. Code is literal and not executed; there is no syntax highlighter or live interpreter.
- Table-only inference recognizes simple function notation such as `(s(t))` and subscript symbols such as `v_0`. It does not rewrite the stored source. Explicit formula/literal controls use LaTeX delimiters or inline code in Markdown. General mathematical inference remains conservative.

## Table/document editing

- A themed, borderless Window replaces the default decorated dialog. The outer body scrolls when the viewport is too small; confirm/cancel remain outside it. Editor is opened deferred, with viewport-clamped size. Table mode defaults to the interactive visual grid, with Markdown source behind a toggle.
- Select a cell in the preview (or by row/column), edit its content, press Enter to commit, Tab/Shift+Tab to move, or click another cell. Pending edits are committed before navigation/structural changes. Invalid oversized edits leave the draft intact. Source edits update the preview after a debounce. Row/column insertion/deletion and explicit CSV import remain available. Final apply is one board command.
- A context toolbar for a selected table/document shows type, edit, copy Markdown, duplicate and delete. The primary toolbar stays unchanged.
- The snapshot inspector uses a themed borderless window with formatted content and a raw source toggle; JSON copy still returns the exact captured snapshot. Large snapshots (>12 objects or >24,000 presentation characters) default to literal source to keep the workload bounded.
- The rich board layer is drawn behind retained strokes. This is a presentation-order change for built-in rich objects, not a rewrite of the global z-order model.

## Translucent ink

- Marker/pencil now offset the simplified stroke into outline contours; even-odd tessellation preserves holes and submits disjoint triangles. The fringe is separate from the core, rather than overlapping cap fans. Separate strokes still accumulate alpha.
- Outline construction, sweep work, triangle count and geometry cache have explicit bounds. Exceptional geometry can fall back to a normal antialiased polyline; self-overlap is possible in that degraded path. Retained geometry cache is bounded at 128 entries/150,000 vertices. Live drawing is not cached. The pen's `_draw_round_polyline` is unchanged. No procedural pencil grain is added.

## Compatibility and checks

No schema bump, new external dependencies or installer changes. Existing simple text/formula records, rich document source, and stroke data are preserved. Layout of existing rich objects may look different; open/apply to recompute bounds if needed. No complete WYSIWYG editor, merged cells, manual column widths, or full Markdown compatibility in this pass.

Python contracts and validators were run; Godot 4.4.1 was not available in the editing environment, so actual engine compilation, UI rendering, FPS and the smoke script were not verified here. `tools/rich_content_smoke_test.gd` now includes tests for emphasis around math, table inference, code indentation and polygon-hole coverage. It remains included in the existing Windows release test gate.

Manual checks: open each editor for the first time at normal and small window sizes; click/edit cells and Tab; switch formula/literal mode; paste Markdown and Obsidian-style tables; test formulas in chat at several reading scales; open a context snapshot and compare raw/visual; draw a figure-eight and a closed loop with marker/pencil at 100–800%, verify separate strokes still overlap; draw and save strokes over rich documents; test apply/undo/reload and pen appearance/FPS.
