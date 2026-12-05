# Experimental Handwritten Open LaTeX boundary

Handwritten math is intentionally an optional capability rather than part of Formula persistence.

```text
HandwritingInkCanvas
    ↓
InkExpression (ordered vector strokes)
    ↓
HandwrittenMathRecognitionService
    ↓ provider interface
SeshatHandwrittenMathProvider
    ↓ local process / SCGINK
LaTeX
    ↓
HandwrittenFormulaOverlay (editable source + local preview)
    ↓ explicit keep / replace decision
FormulaStore
```

## Removal contract

If the experiment is removed, durable Formula data must remain valid and no migration is required.
The removable feature slice is:

- `scripts/handwriting/`;
- `HandwrittenFormulaOverlay` wiring in `BoardScreen` / `AppRoot`;
- `board.create_handwritten_formula` and its Pie/localization entries;
- the Formula Editor entry button/signal;
- `tools/seshat/` setup/documentation and `INSTALL_SESHAT_WINDOWS.bat`.

`FormulaStore`, Board document schema, Resource identity, Formula rendering, Formula OCR and plain-text math do not depend on `InkExpression` or Seshat.

## Privacy / local-first contract

- The NotLight application never downloads Seshat at runtime and never sends handwriting to the network.
- A separate, explicitly launched Windows setup script may download the open-source Seshat source/toolchain inputs and build `seshat.exe` locally. Setup network activity is therefore visible user intent, not hidden application behavior.
- NotLight discovers a healthy runtime only from deterministic local locations (saved root, executable-adjacent runtime folders, and the project-local installer target). The user can still explicitly choose another local root; no broad filesystem scan is performed.
- Input is written as transient SCGINK under `user://notlight/cache/handwritten_seshat/`.
- The adapter invokes only the selected local executable.
- Request input/config files are removed after completion/cancel.
- Recognition output remains a draft until the user reviews the editable LaTeX beside the source ink and explicitly inserts it. The normal Formula Editor remains available for later editing but is no longer a mandatory second screen.

## Seshat adapter contract

The selected root must contain `seshat.exe` (Windows) or `seshat` and `Config/CONFIG` with the normal upstream `Config/` tree. The adapter creates a transient copy of `Config/CONFIG` whose `Config/...` resource references are rewritten to absolute paths, so Seshat does not depend on NotLight's current working directory.

The handwriting workspace keeps editable ink, editable LaTeX and the existing local Formula preview visible together. It is a first-class global Pie surface: commit, recognize, focus LaTeX, open the compact reference, undo a stroke, clear, switch keep/replace, and cancel all use the same `Space` motor grammar as the rest of NotLight (`Ctrl+Space` while a text field owns input). The ordinary Pen is the sole math-capable drawing style, so there is no ambiguous parallel “math pen”; highlighter, pencil and spray strokes are deliberately excluded from recognition. Selecting Pen strokes and choosing formula recognition opens the workspace and starts Seshat immediately. Existing board strokes pass through an adapter without changing Stroke persistence; formula creation and optional source deletion (including attached connectors) are one history command, so one Undo restores the exact pre-conversion board state.

Upstream Seshat parses CONFIG path tokens with whitespace-delimited `%s` fields. Because of that upstream format limitation, NotLight deliberately rejects a Seshat runtime root containing whitespace instead of launching a recognizer that will fail mysteriously. On Windows the provided installer defaults to the no-space project-local `tools/runtimes/seshat` path beside NotLight. This restriction belongs only to the optional Seshat adapter and does not affect Formula storage or the rest of NotLight.


## Optional Windows setup boundary

`INSTALL_SESHAT_WINDOWS.bat` / `tools/seshat/install_windows.ps1` is intentionally outside the runtime recognition layer. It resolves a pinned upstream Seshat revision, downloads and verifies the default source archive, prepares a fail-closed **SCGINK-only** Windows build profile, pins official Boost 1.54.0 headers for the bundled RNNLIB, and builds with project-local MSYS2 UCRT64. The temporary build profile removes only upstream Seshat's unused InkML/Xerces input adapter and applies the narrow C++03 source corrections required by standards-conforming modern GCC (two-phase range-stream lookup, dependent tuple `template` disambiguation and duplicate template-default removal); NotLight already sends every request as SCGINK, so the shipped recognition path loses no NotLight capability and no Xerces runtime is needed. The installer preflights all known compatibility boundaries with actual vector/tuple instantiation, then smoke-tests the produced Windows executable on upstream `exp.scgink` before atomic installation. Provenance records the exact commit/source SHA-256/build profile/compiler/toolchain packages in `.NOTLIGHT_SESHAT_RUNTIME.json`.

This setup path does **not** weaken the removal contract: no installer/download code is referenced by `scripts/handwriting/`, and the application still accepts any compatible local Seshat runtime selected by the user.
