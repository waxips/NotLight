# v40_68 — Local Context & Table Polish

Developer preview based on v40_67 (Godot 4.4.1). No new dependencies or saved-data schema changes.

## Table math
- The table layout now measures the union of each cell's painted operation rectangles, independently of reserved line leading and block spacing. After computing final row height, it centers that union vertically.
- Formula-only cells receive a centered math rectangle occupying the inner cell width, including explicitly left/right-aligned Markdown columns. Mixed text and inline math retain normal line/column alignment; display math remains centered. Texture resolution, formula compilation and standalone formula objects are unchanged.
- Added a Godot regression for formula cells of different heights and manual row heights.

## Local object context
- The active embedded board has a transient horizontal selection strip inside its lower edge, with scrolling on narrow cards. It overlays the local SubViewport rather than consuming its layout space; selection changes do not resize the viewport. The strip stays hidden for an empty selection or non-selection tool.
- Text: edit, font size, bold/italic/underline/strike, alignment, foreground and background colors. The compact formatting controls operate on the whole text object; an active editor is committed before the command. Selected-range formatting and complete main-board toolbar parity are not introduced here.
- Strokes: width presets, color, spray spread presets. Existing UpdateStrokeStyleCommand preserves geometry and undo. No changes to drawing/LOD.
- Formula: source edit, color, copy LaTeX. Rich documents/tables/graphs: existing editor; shapes and graphs use the existing shared visual controls. PDF paging, audio/video play, arrow direction/color, duplicate/delete available in the local strip.
- Multiple selection: group/ungroup; single member: detach. Existing Ctrl+G / Ctrl+Shift+G and flat group storage retained. The local runtime and local command history are used; Done saves the embedded state through the existing parent command.
- Toolbar edits check the current selection and object lock state. Popups do not dispatch the local board's global shortcuts while open. No new external modules or nesting support.

## Drawing palette
- Main drawing palette is a shallow horizontal layout: tools in a row, size/spread beside the swatches, presets in a row. Narrow windows can scroll; existing presets, eraser and color picker wiring retained.
- Selected-stroke toolbar uses a single horizontal primary row and compact icon actions; the spray-only secondary row remains available.

## Validation
- Existing Python source contracts updated to assert the new layout and shared visual control location; five new static integration checks. 538 passed, 1 skipped.
- Project and four-locale checks passed (3066 keys per locale). Existing Godot smoke scripts extended with actual cell-center and local context command cases. Godot was unavailable in the authoring environment; compilation, headless GDScript smoke execution and visual/manual checks remain outstanding.

## Manual checks
1. Inspect formula-only cells with different glyph heights and a manually enlarged row; mixed prose remains readable.
2. Select text, strokes, formula, shape, graph, table, PDF or connector inside an embedded board. Try the corresponding local actions; test selection changes, narrow card scrolling, popup dismissal and returning to drawing.
3. Group multiple local objects, enter a member, detach, undo/redo, finish editing, reopen the parent board.
4. Open drawing palette on a cold launch, switch spray/eraser/pen, choose and save a preset, and resize the application window.
