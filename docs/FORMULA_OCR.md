<!-- SPDX-License-Identifier: GPL-3.0-or-later -->
# Formula OCR (v40.4)

NotLight Formula OCR is deliberately narrow: it recognizes a **mathematical expression
from a clipboard image and returns LaTeX**. It is not a generic document/text OCR
subsystem.

## User contract

There are three equal ways to invoke the same semantic action:

- Formula Editor button: **Recognize screenshot**;
- keyboard: **Ctrl+Alt+V** on the Board;
- contextual Pie: **Edit → Formula from screenshot**.

Conventional UI/hotkeys and the motor layer are peers. Formula OCR does not require
gesture input and gesture input does not own a separate OCR implementation.

The result opens in the existing Formula Editor. The source screenshot remains visible
as a temporary reference while the recognized LaTeX can be corrected. Rendering goes
through the existing `FormulaRenderService`/Typst+MiTeX pipeline.

## Transient clipboard boundary

OCR-only clipboard images are **not Resources**:

```text
Clipboard Image
    → Image.save_png_to_buffer()
    → in-memory PNG bytes
    → persistent local sidecar stdin
    → PP-FormulaNet_plus-S
    → normalized LaTeX/result metadata
    → existing Formula Editor/renderer
```

The screenshot is not written to a temporary file and is not passed to
`AssetLibraryService`. The Formula Recognition cache stores only the recognized result
and provider/model provenance. A normal image paste/drop onto the Board remains the
explicit action that imports the image into the Resource Library.

## Architecture

```text
FormulaRecognitionService
    → FormulaRecognitionProvider
        → PaddleFormulaRecognitionProvider
            → SidecarProcessRunner
                → application-local CPython
                → PaddlePaddle 3.0.0
                → PaddleX 3.0.3 direct formula predictor
                → explicit local PP-FormulaNet_plus-S model_dir
```

`FormulaRecognitionService` owns request limits, result caching, cancellation and
provider-independent result objects. The Paddle provider owns only the process/protocol
boundary. Board/Pie code never calls Paddle Python APIs directly.

The sidecar is persistent: the first request starts and loads the model; later requests
reuse the warm process until cancellation/shutdown/provider failure.

## Why v40.4 does not install PaddleOCR

The v40/v40.1 installer installed `paddleocr==3.0.3`. That package itself declares
`paddlex[ocr,ie,multimodal]>=3.0.3`, so an image-to-LaTeX feature accidentally inherited
unrelated information-extraction/LLM dependencies including LangChain. PaddleX 3.0.3
contains legacy LangChain import paths, which can break when pip resolves a modern
LangChain release.

v40.4 fixes the boundary instead of pinning random LLM packages: it installs only
`paddlex[ocr]==3.0.3` and calls PaddleX's public `create_predictor()` API directly. The
private runtime explicitly rejects PaddleOCR/LangChain packages and runs `pip check`.

## Windows runtime: no system Python

Pinned runtime:

- CPython **3.10.11 x64**, official `python` NuGet package;
- PaddlePaddle **3.0.0 CPU**;
- PaddleX **3.0.3 + OCR extra**;
- PP-FormulaNet_plus-S at revision
  `3d46f557e3a1752f4bf81202395af3b5ecfadfd2`;
- model weights SHA-256
  `e464f94412feaa98f8791eacc84684f887b3569e30e80c52b8112e9cf7d4069b`.

No registry registration, PATH modification or administrator-level Python install is
performed. Cache/temp/PaddleX paths are redirected below the same NotLight directory.
If NotLight is on `D:`, the OCR runtime and mutable caches stay on `D:`.

### Migrating v40/v40.1/v40.2

Run `tools\paddle_formula\windows\INSTALL_FORMULA_OCR.bat` again. Runtime schema 3 makes
this deterministic: the old private `python/` directory is rebuilt, while the verified
model/download cache is retained. Manual cleanup is neither required nor recommended.

### Public Windows build

The end user extracts the ZIP and double-clicks `START_NOTLIGHT.bat`. First-run setup
installs the private OCR runtime along with other external tools. Subsequent OCR is
strictly local.

## Offline enforcement and startup verification

PaddleX 3.0.3 can otherwise download visualization fonts during import. NotLight sets an
existing Windows system font before PaddleX import and disables eager repository setup.
The sidecar then blocks outbound socket connections entirely. Runtime recognition has no
legitimate network path.

The installer's final check does more than import packages:

1. verifies exact package contract and `pip check`;
2. verifies model files and weight SHA-256;
3. starts the real sidecar with networking blocked;
4. initializes `PP-FormulaNet_plus-S` from the explicit local directory;
5. performs one real in-memory formula inference;
6. writes the ready marker only after all checks pass.

## Failure and cancellation behavior

- No image in clipboard: the action explains what is missing.
- Oversized input: rejected before sidecar submission.
- Missing/obsolete runtime: explicit diagnostic; source users can run the included installer.
- First model load: progress UI remains cancellable with a longer bounded startup budget.
- Sidecar crash/protocol failure/timeout: request terminates, process is discarded and no partial Formula object is committed.
- Recognizer output is never accepted blindly: it opens as a rendered, editable draft.

## Provider/data provenance

Provider/model/preprocessing identity participates in the recognition cache key. A model
upgrade creates a distinct cache namespace rather than silently reusing older results.
See `tools/paddle_formula/SOURCE_INFO.md` and `THIRD_PARTY_COMPONENTS.json` for pinned
upstream/license information.

## v40.5 transport and Formula interaction integration

Formula OCR keeps screenshots transient and memory-only. On Windows, `OS.execute_with_pipe(..., false)` uses a small non-blocking pipe buffer, so v40.5 no longer sends PNG payloads through process stdin. The warm Python sidecar exposes an authenticated loopback-only TCP data channel (`127.0.0.1`, ephemeral port, per-process token); Godot streams PNG bytes with `StreamPeerTCP.put_partial_data()` and handles partial writes explicitly. The image is never imported into the Resource Library and is never persisted as an OCR source file.

The Formula Editor is now a first-class interaction context. Conventional buttons and keyboard shortcuts remain peers of the motor layer; Pie/marking gestures dispatch the same semantic Formula actions through `FormulaActionHandler`. Formula appearance changes reuse the existing `GestureValueOverlay` and color popover instead of introducing parallel UX primitives.

## v40.6 Formula UX and cold-start stabilization

v40.6 keeps the v40.5 memory-only loopback transport, but tightens the two places
that became visible only during real Windows use.

### Cold-start recognition policy

A freshly constructed Paddle predictor is no longer allowed to make the user's
clipboard image its first inference. The sidecar performs a real local warm-up
before it advertises `transport_ready`. The first user image is then evaluated
with a bounded stabilization pass: the same decoded in-memory image is predicted
a second time, and NotLight selects between the two outputs using a conservative
structural sanity score. The score only rejects obvious malformed LaTeX structure
(repeated empty placeholders, unbalanced braces and similar corruption); it does
not attempt to judge mathematical truth. Later requests stay single-pass unless
the first result is structurally suspicious.

The policy is intentionally bounded to one retry. It never uploads data, never
writes the screenshot to disk, and never creates a Resource. The recognition
cache identity was advanced so results from the pre-stabilization runtime are not
silently reused.

### Formula interaction language

The Formula Editor is a first-class Pie surface. North is Apply and South is
Cancel, so the ordinary Formula Pie itself provides the familiar `Space + ↑ / ↓`
motor grammar; there is no second competing OCR-only decision pie. While the
LaTeX TextEdit owns text input, `Ctrl+Space` opens the same Pie without stealing a
literal space character.

The selected Formula object on Board now reuses the same semantic Formula actions.
Its contextual selection Pie exposes Edit LaTeX, Copy LaTeX, Inline/Block mode,
Scale, Color, Duplicate and Delete. Ordering remains data-driven in
`config/pie/actions.json`; business behavior remains in typed handlers/domain code.

`GestureValueOverlay` has modal ownership while Formula scale is being adjusted, so
the global Pie and Formula Editor shortcuts cannot steal Space/Escape. This fixes
the mismatch where the hint promised `Space + ↑` confirmation but another input
layer could receive the gesture first.
