# NotLight 0.2 — Board history and Library selection UX v36

This pass keeps Pie as a client of existing semantic operations rather than adding parallel implementations.

- Board `Undo` / `Redo` use the same `BoardSession` command history as Ctrl/Cmd+Z/Y and toolbar buttons.
- The Board interaction snapshot exposes current undo/redo capabilities, so unavailable history actions disappear from Pie.
- The former paste-only Board Pie family is now the broader `Правки` family: paste, clipboard history, undo and redo.
- Resource and Module selection clearing is surface-neutral: `library.clear_selection` and `modules.clear_selection` work in Hub libraries and Board side libraries.
- Board-specific clear-selection action IDs were removed instead of keeping duplicate semantic aliases.
