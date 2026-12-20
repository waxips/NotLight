# NotLight 0.3 — v40_61.1 / Resource Library parser hotfix

The Godot 4.4.1 editor log identifies `scripts/ui/asset_library_view.gd:437` as the root parser failure (`Expected expression for match pattern`). The final arm of a `match` inside an inline multiline signal callback shared a line with the outer `connect()` closing parenthesis. Other failures in HubScreen, BoardScreen and dependent action handlers followed from the unresolved `AssetLibraryView` class.

The compact views menu now connects to named, typed methods, with multiline match arms, explicit stable IDs, and a single list of localization keys. The four existing navigation signals and the language refresh on popup opening are preserved. No other board, AI, rendering, storage or localization runtime code is changed.

A source regression test and a Godot smoke test for actual menu construction, all four signals, unknown IDs and localized label refresh are included. The Windows build invokes the smoke test through the existing checked Godot runner. The runtime smoke test was not executed in the packaging environment because Godot 4.4.1 was unavailable and the official download host could not be resolved. Static tests do not establish that the full project compiles.

To verify locally after overlaying the archive, reload the project and run it. Open the resource library in a board, open the Views menu, and verify Feed, Spatial Library, Resource Graph and Notes Graph. Check the full library in the hub as well. A developer can run `godot --headless --path . --script res://tools/compact_library_menu_smoke_test.gd` after the editor has refreshed imports and global classes.
