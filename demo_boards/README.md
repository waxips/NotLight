# Bundled example boards (optional)

This directory deliberately contains no board packages in the source release.
Before building, copy any number of exported `.notlight-board` files directly here.
Use readable filenames, e.g. `01 - Stereometry.notlight-board` (the menu is sorted by filename).
Do not put packages in subdirectories. No manifest or code edits are required.
Use full portable exports with all required assets and native modules available in the target build.
The Windows export preset includes these raw files in the PCK; the existing `examples/` developer fixtures remain excluded.
On the Boards page, the Examples menu appears only if at least one package is present.
Choosing an example uses the normal validated import and asset-review flow, creates a new editable board, and opens it.
Each selection creates a new copy; the bundled source is never edited. No automatic import on startup.
Test the actual exported executable with an example containing assets before distributing it.

The build verifies the selected board filenames and SHA-256 hashes against the exported PCK in an isolated empty project. Use visible files with the lowercase `.notlight-board` extension. This check verifies inclusion and byte integrity, not the educational accuracy or completeness of a package.
