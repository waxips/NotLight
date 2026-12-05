# NotLight Paddle Formula OCR runtime (Windows)

Formula OCR is installed **application-locally**. The user does not need to install
Python, edit `PATH`, use an administrator account, or understand Paddle packages.
`INSTALL_FORMULA_OCR.bat` performs the setup inside this NotLight directory.

If NotLight lives on `D:`, the private CPython runtime, Paddle packages, model, package
cache, PaddleX cache, Python bytecode cache and temporary files also live on `D:`.

## v40.4 runtime contract

- CPython 3.10.11 x64, official `python` NuGet package
- PaddlePaddle 3.0.0 CPU
- PaddleX 3.0.3 with **only the `ocr` extra**
- dependency lock: `FORMULA_RUNTIME_LOCK.txt` (release-era PaddleX 3.0.3 Windows-compatible pins; NumPy 1.26.4, tokenizers 0.21.2)
- **no PaddleOCR package and no LangChain stack**
- PP-FormulaNet_plus-S
- model revision `3d46f557e3a1752f4bf81202395af3b5ecfadfd2`
- lock includes SciPy 1.15.3 (last release family here pinned with CPython 3.10 support)
- `inference.pdiparams` SHA-256 `e464f94412feaa98f8791eacc84684f887b3569e30e80c52b8112e9cf7d4069b`

PaddleOCR 3.0.3 is intentionally not installed: that package requests PaddleX's unrelated
`ie` and `multimodal` extras in addition to OCR. NotLight calls PaddleX's public formula
predictor directly, which is the smaller and more reliable dependency boundary for this
feature.

## Normal setup / migration

Double-click:

```text
INSTALL_FORMULA_OCR.bat
```

If a v40/v40.1/v40.2 private runtime exists, the installer detects the obsolete runtime schema,
removes **only** `windows/python/`, and rebuilds it with the current dependency contract.
The already downloaded PP-FormulaNet model and download cache are preserved, so there is
no reason to manually delete the 257 MB model.

A successfully installed v40.3 private Python runtime is dependency-compatible with v40.4.
The dependency lock is intentionally unchanged byte-for-byte, so v40.4 reuses that runtime,
re-runs the package checks through the new `System.Diagnostics.Process` boundary, and writes
the new ready marker only after the real offline inference succeeds.

After package installation the script runs `pip check`, verifies that forbidden
PaddleOCR/LangChain packages are absent, verifies the model SHA-256, loads the real model
and performs one actual in-memory CPU inference before writing the ready marker.

Advanced/manual PowerShell equivalent:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\INSTALL_CPU_RUNTIME.ps1
```

To validate an existing runtime without reinstalling it:

```powershell
.\CHECK_RUNTIME.ps1
```

## No hidden runtime downloads

PaddleX 3.0.3 normally resolves visualization fonts at import time and may download
PingFang/simfang. NotLight does not use PaddleX visualization. The sidecar supplies an
existing Windows system TTF before importing PaddleX and blocks all outbound sockets.
`CHECK_RUNTIME.ps1` additionally fails if startup output indicates an attempted model or
font download. Once setup is complete, Formula OCR is strictly offline.

## Runtime layout

```text
windows/
    python/                 # private CPython NuGet extraction
        tools/python.exe
        tools/Lib/site-packages/...
    model/
        PP-FormulaNet_plus-S/...
    cache/                  # pip/Paddle/Python/temp caches stay here
    installed-packages.txt
    .NOTLIGHT_RUNTIME_INFO.json
    .NOTLIGHT_RUNTIME_READY.json
```

Installed runtime/model/cache directories are excluded from NotLight source/release
archives. Public Windows releases install them on first run through NotLight's normal
bootstrap script.

## Privacy / Resource identity contract

Formula OCR receives clipboard pixels as an in-memory PNG byte buffer through the
persistent local Python process stdin. The screenshot is **not written to disk**, is
not passed to `AssetLibraryService`, and never becomes a Resource merely because OCR
was requested. The local recognition cache stores only LaTeX/result metadata.

Normal Board image paste remains separate and still imports the image as a Resource.
