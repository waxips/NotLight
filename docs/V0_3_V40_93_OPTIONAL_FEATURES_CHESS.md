# NotLight 0.3 / v40_93 — optional recognition and chess diagrams

## Optional recognition (Windows)
The normal source dependency setup, exported application, and public bootstrap no longer require Paddle formula OCR or Seshat handwriting recognition. Other existing core prerequisites remain on their respective installation paths. Bootstrap readiness marker v8 does not depend on either recognizer. An explicit `INSTALL_ALL_WINDOWS.bat` remains available for developers who want both.

Settings → Additional features provides independent Install/Remove buttons for the two recognizers. Each operation starts a separate PowerShell process; the UI polls status and a rolling log, displays indeterminate progress and opens the complete log. Jobs use a per-installation/per-provider lock. A retry is possible after failure. Jobs are not cancellable from this UI. Seshat uses its existing temporary source-build path; OCR uses the pinned existing installer. Removing a tool removes only its installation-local managed files, not user boards, external runtime overrides or shared Python Compute. Linked paths are refused. Recognition actions check availability before opening or submitting recognition. An in-use recognizer cannot be removed through the settings UI until idle.

Fresh archives exclude heavyweight recognition runtimes. Upgrading an existing folder does not automatically delete installed recognition files. Exact deployed disk space, installation times and Windows execution must be measured on a real Windows system. There is no reliable combined percentage across downloads, package installation and source compilation, so progress uses a stage log instead.

## Chess diagrams
Native `notlight.native.chess` object uses a full six-field FEN, orientation, and optional coordinates. It renders a static diagram, not a game engine. It intentionally accepts composed positions without checking chess legality. The included texture was supplied by the project owner; the 12 piece SVGs are newly drawn for this change, not imported from Chess.com. The owner should confirm rights to the supplied board before distribution. See `examples/chess_positions.json` for batch insertion and `tools/chess_smoke_test.gd` for the Godot smoke test.

```json
{"schema":"notlight.object","version":1,"module_id":"notlight.native.chess","state":{"version":1,"fen":"rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1","orientation":"white","coordinates":true}}
```

No new board schema version. Web Viewer source is not included in the available handoff; the native module is not automatically supported there. The renderer contract is to decode the first FEN field into 64 cells (a8 through h1), reverse both axes for black orientation, use `assets/chess/walnut.webp` and map piece symbols to `assets/chess/{w,b}{p,n,b,r,q,k}.svg`. Uppercase symbols are white, lowercase black. The second FEN field is the side to move. The supplied board has a light top-left square.

## Verification
Static validators and Python contract tests are provided. Godot and Windows PowerShell execution are not available in the authoring environment; run the exported application and optional installation/removal smoke tests on Windows before publishing.
