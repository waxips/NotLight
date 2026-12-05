# NotLight 0.2 — Gesture Graph & Library UX v35

This snapshot strengthens the shared interaction language without moving domain logic into Pie UI.

## Graph linking

- Graph linking is `source armed -> target hover -> confirm/cancel`.
- Conventional LMB linking remains one-shot.
- Gesture confirmation uses the shared binary decision Pie: Space + up confirms, Space + down cancels.
- Only the gesture path chains: after confirmation the target becomes the next source.
- Resource Graph relations remain independent of Board connectors and use logical Resource IDs.

## Graph history

Resource Graph and Notes Graph relation edits use `InteractionCommandHistory` + `ContextualHistoryController`.
The same commands drive Ctrl/Cmd+Z/Y, Pie Undo/Redo and hold-Z/Y Time Wheel history.

## Local graph navigation

Resource Graph can project a bounded 1/2/3-hop neighbourhood around the interaction resource. The projection is derived from durable Resource Graph relations and remains bounded by dense-graph limits.

## Library projections

`ResourcePreviewSequence` is a presentation-neutral ordered Resource cursor. Library and Spatial Library previews can move previous/next without teaching the preview how the source projection queries data. Graph/Notes previews intentionally do not inherit a Library sequence.

Compact Board Resource/Module Libraries can opt into the shared vertical `CursorSpatialNavigation`. Selection clearing and Resource Library filters are AppActions/Pie commands rather than private gesture implementations.

## Resource rename

`ResourceRenameController` centralizes Resource/Note rename semantics for interaction surfaces. Notes continue to rename through `NoteRepository` so title aliases and note metadata stay correct.

## Clipboard history

The history captures one effective clipboard flavour per transaction using the same precedence as Board paste, ignores internal Board markers, returns defensive snapshots, and routes committed entries through the existing Board text/image paste pipelines.
