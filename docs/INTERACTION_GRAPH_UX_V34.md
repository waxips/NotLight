# NotLight 0.2 — Interaction / Graph UX v34

This note records the invariants behind the current gesture-heavy graph pass. It is an implementation note, not a roadmap.

## Shared control language

Input methods are clients of typed `AppAction` IDs. Pie layout stays data-driven in `config/pie/*.json`; executable domain/UI behavior stays in typed handlers. A gesture must not become a second copy of an operation already available to conventional UI.

Graph surfaces are first-class interaction contexts:

- `resource_graph`
- `notes_graph`

The Notes Graph has its own Pie surface rather than overloading the normal Notes workspace layout. This keeps motor directions stable while exposing graph-specific operations.

## Graph Pie behavior

Resource Graph exposes node operations and spatial operations around the current hover/selection: open preview, add to Board when a Board owns the context, copy resource references, rename, link, cursor navigation, fit/focus/reset, thumbnails, and close.

Notes Graph exposes create, selected-note operations, link, cursor navigation, browser/close, fit/focus/reset, global/local scope and local depth.

Pie `Link` is contextual. If a node is already hovered or selected, invoking Link makes that node the source immediately. The user then only has to choose the target. Conventional link buttons use the same action path.

## Hover and gesture opening

`NotesGraphCanvas` is shared by Notes Graph and Resource Graph. Hover is an interaction target. With cursor spatial navigation enabled, LMB is a motor gesture:

`hold LMB -> acquire node by hover -> release -> open`

When cursor navigation is frozen, ordinary graph panning and direct manipulation remain available.

## Graph data and rendering

Resource Graph relations are independent from Board connectors. Relations use logical Resource IDs. SHA-256 remains content/blob identity and must not become the universal graph node identity.

Semantic relation persistence and visual layout persistence remain separate. The graph renderer stays DOD-oriented: dense arrays, spatial buckets, bounded visible nodes/edges, batch drawing, no Control-per-node architecture.

Resource Graph thumbnail mode is optional and visibility-budgeted. It must not synchronously launch expensive media generation from the draw/navigation hot path.

## Board integration

A graph opened from a Board may place the selected Resource back into the Board through the existing Board placement pipeline. Notes are Resources too, so a selected note in Notes Graph can use the same `resource.add_to_board` action when the graph belongs to a Board context.

## Localization

All visible strings continue through the centralized localization service. Russian is the canonical language for this development phase; other locales may fall back without blocking UX work.
