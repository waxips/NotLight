# NotLight 0.3 — v40_70 Release Polish

Base: v40_69 Spatial Alignment. Source-only development build for Godot 4.4.1.

## Hub

- Compact folder selector (All boards / Unfiled / named folders) and folder actions above the card grid; no sidebar. Folders are flat and local to the board storage root. Create, rename, delete, move via the board card menu. Removing a folder unfiles its boards, never deletes them. Creating/importing from a named folder assigns the new board there; duplicates inherit the source folder. The search applies to the selected folder; choose All boards for global search.
- `boards/board_folders.json` uses the repository's atomic JSON writer and backup. Existing workspaces require no migration. Board packages and manifest schemas remain unchanged; moving boards between folders does not load or rewrite their content. The sidecar is included in verified board-root tree migration, but is intentionally not exported with individual board packages.
- A fixed 24-card page replaces cumulative loading; previous/next controls are below the scroll area. Search updates after 180 ms of inactivity or Enter. Board changes while the Hub/board section is hidden are deferred. No actual FPS measurements are claimed.

## Mini-boards

- Pencil icon in the selected mini-board context toolbar opens the existing naming dialog. The existing `instance_title` field is updated by a dedicated undoable title-only command. The card and editor already render this field. No document/state schema changes or copying of the embedded document into command history.

## UI and settings

- New About text in RU/EN/UK/BE; same three contacts, fixed email target opens the default mail client, web links remain clickable. Removed the About footer and the Hub privacy/license tagline (license files and credits remain intact).
- About and Credits use the existing NoteRichText theme with real SystemFont weights rather than simulated bold, matching the AI typography fix.
- Settings target 1080 × 760, clamped to available viewport. Reset tab restores only the settings on that page; the storage paths, user presets, consent and unrelated settings remain intact. Performance tuning remains locked on the board as before; visible monitoring toggles may still reset. Storage reset only affects video compression preferences, not storage locations.

## Validation and manual checks

- Python suite: 547 passed, 1 skipped. Project and localization validators passed. Godot executable was unavailable in the build environment; the runtime smoke test was added but not executed.
- Run with Godot 4.4.1 after importing the project: `godot --headless --path . --script res://tools/v40_70_release_polish_smoke_test.gd`.
- Manually: create two folders, move a board, duplicate it, import into a folder, restart, rename/delete the folder, check that its boards remain accessible. With 100+ boards, navigate all pages, search within a folder and All boards, return from a board and verify the current filter. Check the menu and long names on a small window.
- Rename a mini-board, undo/redo, save/reopen, and verify its title and unchanged contents. Check About/Credits bold Cyrillic, all three contacts, Esc, settings on a small window, and reset one tab while other settings remain customized.
