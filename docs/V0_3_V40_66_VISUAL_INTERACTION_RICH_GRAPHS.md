# v40_66 — Visual Interaction & Rich Graphs

Developer preview, based on v40_65 (Godot 4.4.1). No new dependencies.

## Shapes
- Select a shape from the existing tool menu; drag on the board to set its bounds. A click places its default size. Shift constrains proportions or snaps a line direction to 45-degree increments; Alt builds from the center. Escape cancels the draft without creating an object.
- Shared contextual controls (main and embedded boards): kind, fill/opacity, outline/width/geometry parameters and text. Compact popovers use the existing theme. Changes use a snapshot and apply as one undoable command. No standalone shape editor. Last used appearance is reused during the session.
- Labels are stored with shape state, centered on both axes with bounded wrapping/font fitting. Line and arrow shapes do not display labels. Very small shapes may omit labels instead of overflowing. Old shape records receive defaults for new fields.

## Graphs
- Rounded cards with padded formula header and coordinate area. Adaptive grid spacing and bounded midpoint refinement; clipped separate curve runs. Initial range for new graphs is X [-6,6], Y [-4,4]; existing ranges are preserved.
- Select a graph and enable the hand icon in its contextual tools to pan/zoom the plot independently. Left drag pans; mouse-wheel zoom follows the mouse input profile; trackpad pan and pinch follow the trackpad profile. Input outside the plot uses the surrounding board. Escape, selection change or disabling the mode releases graph input. Center icon moves the plot center to (0,0) without intentionally changing its range span. Formula and ranges remain editable in the graph editor.
- Local camera changes are persisted in graph state. Left-drag commits on release; consecutive wheel/gesture changes coalesce after 200 ms idle. Interactive mode itself is transient. Main board pan/zoom does not recompute the function. Numerical ranges are bounded; pathological/high-frequency functions may still be under-sampled.
- Adaptive sampling: 512 base intervals and up to 3072 extra evaluations for settled curves; 192/384 during interactive motion. Existing bounded caches and DOD stores retained.

## Rich graphs
- In a table editor, select a cell, open Graph, enter a supported function, then Update graph. A pure expression can be replaced by its graph; text otherwise remains alongside it. The same control can update the first embedded graph in a cell or remove it. Select a standalone graph and use the contextual copy-graph button, then Paste copied graph in a cell to preserve its function, ranges, color and grid.
- A graph is a validated self-contained definition, not an image or live link. Transport is `![graph](notlight://graph/<hex-encoded JSON>)` (max 4096 hex characters). Internal Markdown extension; ordinary Markdown renderers will not understand it. It also works in rich documents via source. Eight distinct graph definitions per rich layout are prepared with bounded work; additional definitions show a placeholder. Embedded graphs remain non-interactive. No new resource files or external modules are required.

## Scope and testing
Universal spatial render order, graph annotations/point tools and direct interactive graph controls inside rich cells are deferred. No Godot executable available in the authoring environment; runtime behavior, compilation and visual polish require verification in Godot 4.4.1. Static Python contracts and architecture/localization checks are not substitutes for runtime testing. `tools/visual_objects_smoke_test.gd` now includes drag geometry, label centering, graph camera and rich graph transport/layout scenarios. Four locales updated.
