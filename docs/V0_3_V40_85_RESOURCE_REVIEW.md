# v40_85 — Board Resource Review & Native Object Clipboard

Based on v40_84; cumulative patch also includes v40_84's catalog ordering/timestamp change for v40_83 users. Application version remains 0.3.0-rc1.

## Import
- The existing AssetImportPreflightDialog has a separate board mode. It displays the package name, resource names, kinds, primary sizes, reuse/repair status and checkboxes. With no assets it imports immediately.
- The service reuses a single read-only plan for review and import. The manifest digest must match at confirmation. Newly required writes must be explicitly approved. The original manifest, dependency closure and all payload hashes are still validated.
- The ordinary confirm action adds selected new resources and reuses valid existing ones. Board only omits all packaged resources, including local matches, without deleting anything from the library. Text placeholders preserve spatial IDs; rich image tokens are replaced; affected embedded previews are cleared; omitted note tabs are removed. A note that requires a declined SHA-pinned media dependency is also omitted rather than rewritten. Existing notes are not mutated.
- Thin packages that already fail because of missing external dependencies remain subject to the existing strict importer. The full import API remains backward compatible with existing programmatic calls.
- Rejected binary payloads are read for integrity checking but not committed; temporary note text may be staged for closure validation and is cleaned up. Cancel before import has no durable side effects.

## Clipboard
- Paste explicit JSON `notlight.object` v1 with `module_id` and `state` directly on a board. Only geometry, function graph and vector shape are accepted. Graphs are compiled by the bounded mathematical evaluator; normal undoable create commands are used. Existing graph/geometry rich Markdown tokens can also be pasted as standalone objects. Graph copy now preserves state as a token.
- Existing Markdown table/document and formula paste paths remain. No external module execution or asset importing through JSON object paste.

## Examples
`examples/NotLight_Optics_Colour_Lab_UK.notlight-board` includes 18 numbered Ukrainian optics sections plus a review appendix, two generated PNGs and a note, native planimetry, graphs, documents, tables, formulas, shapes, connectors and an embedded board. One image is referenced both on the board and inside a rich document.

## Verification
579 Python tests passed, 1 skipped; project and localization validation passed (3203 keys per language). The package's binary checksums and canonical dependency/asset closure passed offline validation. Added Godot smoke scenarios for selective import, board-only import, existing resource reuse, rich image omission and native clipboard objects. Godot 4.4.1 is not installed in the execution environment; compilation, UI and new runtime tests remain unverified. The earlier red debugger output was not supplied, so its root cause is not established.
