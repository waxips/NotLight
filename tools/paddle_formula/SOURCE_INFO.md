# Paddle Formula OCR runtime provenance

NotLight v40.4 uses a replaceable local Formula Recognition provider. The Windows
provider is a pinned CPU-only Paddle stack; none of the Python runtime or model weights
are committed to the source archive.

## Pinned runtime

- Python runtime: **CPython 3.10.11 x64**, official NuGet `python` package (application-local)
- PaddlePaddle: **3.0.0**, Apache-2.0
- PaddleX: **3.0.3** with the `ocr` extra, Apache-2.0
- dependency lock: `FORMULA_RUNTIME_LOCK.txt` (release-era PaddleX 3.0.3 Windows-compatible pins; NumPy 1.26.4, tokenizers 0.21.2)
- PaddleOCR Python package: **not installed**
- Model: **PP-FormulaNet_plus-S**, Apache-2.0
- Model repository: `https://huggingface.co/PaddlePaddle/PP-FormulaNet_plus-S`
- Model revision: `3d46f557e3a1752f4bf81202395af3b5ecfadfd2`
- `inference.pdiparams` SHA-256:
  `e464f94412feaa98f8791eacc84684f887b3569e30e80c52b8112e9cf7d4069b`

### Why PaddleOCR itself is not installed

PaddleOCR 3.0.3 declares `paddlex[ocr,ie,multimodal]>=3.0.3`. The `ie` extra pulls a
LangChain stack that is unrelated to formula recognition and whose modern releases are
incompatible with legacy import paths used by PaddleX 3.0.3. NotLight therefore uses
PaddleX's public `create_predictor(..., model_dir=..., device="cpu")` formula predictor
directly and installs only `paddlex[ocr]==3.0.3`.

This is a narrower dependency closure for the exact feature NotLight uses. The runtime
checker explicitly rejects PaddleOCR and LangChain packages so a partially migrated or
unexpected environment cannot be marked ready.

## Offline runtime boundary

NotLight always supplies an explicit local `model_dir`. Before PaddleX is imported, the
sidecar:

- sets `PADDLE_PDX_EAGER_INIT=0`;
- points PaddleX/Python/temp caches into the application-local runtime;
- supplies an existing Windows system TTF through `PADDLE_PDX_LOCAL_FONT_FILE_PATH`,
  preventing PaddleX 3.0.3 from downloading its visualization fonts;
- sets common offline flags; and
- blocks outbound socket connections for the life of the sidecar.

After setup, Formula OCR has no legitimate networking requirement. Any future accidental
runtime download attempt fails loudly instead of silently contacting a server.

## Runtime layout

```text
tools/paddle_formula/
    sidecar/notlight_formula_ocr_sidecar.py
    windows/
        python/tools/python.exe
        cache/
        model/PP-FormulaNet_plus-S/
```

The source ZIP contains the GPLv3+ NotLight sidecar and setup/check scripts, but excludes
`python/`, `cache/`, downloaded model files, and other generated/heavy runtime material.
The Windows installer downloads CPython 3.10.11 from the official NuGet package, verifies
SHA-256 `7c6f99b160a36a7e09492dfcff2b0a3a60bb5229ca44cdcc3ecb32871a6144d0`,
and installs the pinned Paddle packages directly into that private interpreter. No system
Python, registry registration, PATH modification or administrator install is required.

## Data boundary

Clipboard screenshots used for Formula OCR are encoded by Godot with
`Image.save_png_to_buffer()` and transferred directly through the persistent sidecar
stdin. No screenshot file is created and no OCR input is imported into the Resource
Library. The recognition cache persists only normalized LaTeX plus provider/model
provenance. Normal Board image paste remains the explicit Resource-creation path.
