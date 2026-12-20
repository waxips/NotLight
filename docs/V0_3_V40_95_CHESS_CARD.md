# NotLight 0.3 / v40_95 — Chess card refinement

Base: v40_94. No change to board/state schema, quick-flip command, geometry, optional recognition tools or the build pipeline.

- Replace all twelve active PNGs with the project owner's supplied 320 × 320 RGBA PNGs from chess_pieces(1).zip (byte-for-byte). Remove twelve obsolete SVGs from the full source distribution. Update asset provenance documentation; redistribution rights and similarity to third-party art have not been independently reviewed.
- Remove side-to-move pill, indicator circle, and separate fill; use a simple theme-colored label aligned to the left edge of the board. Reduce header/padding, coordinate gutter, outer corner radius and wood rim; preserve square board and adaptive small-card behavior. Existing quick flip remains available on the context toolbar and preserves FEN. No new settings or dependencies.
- Update historical offline contracts to expect the active PNG assets instead of legacy SVGs and 256px illustrations; add checks for removal and caption. Windows export already includes imported resources; no build script changes required.
- Offline checks: project validation, localization (3429 keys, four languages), release hygiene and 36 focused pytest tests passed. Godot 4.4.1 and Windows are unavailable in this environment; actual UI rendering, import, binary export and runtime smoke tests not executed. The PNG preview is a separately composed mock of the renderer, not a Godot screenshot.
- Full ZIP excludes the old SVGs. Overlay patch users must remove the paths in DELETE_FROM_V40_94.txt after merging; do not delete the whole asset folder. Existing portable boards need no migration. Web Viewer not modified; a separate handoff prompt is supplied.
