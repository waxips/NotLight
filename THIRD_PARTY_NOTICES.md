<!-- SPDX-License-Identifier: GPL-3.0-or-later -->
# Third-party notices

This file records third-party components present in the NotLight source tree, included in the Windows distribution, or installed by NotLight's first-run Windows dependency setup. It is a project-maintenance/compliance aid, not legal advice. Release packaging copies this file, `THIRD_PARTY_COMPONENTS.json`, `CORRESPONDING_SOURCE.md`, `RELEASE_COMPLIANCE.md`, and `THIRD_PARTY_LICENSES/` next to the exported application.

A component being listed here does **not** mean every release obligation has already been satisfied. `RELEASE_COMPLIANCE.md` is the publish gate and deliberately marks unresolved source/provenance work as a blocker.

## Godot Engine 4.4.1

NotLight is built with Godot Engine 4.4.1. Godot is distributed under the MIT license.

Copyright (c) 2014-present Godot Engine contributors.  
Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.

- Upstream: https://github.com/godotengine/godot
- Engine license: `THIRD_PARTY_LICENSES/Godot-MIT.txt`
- Godot 4.4.1 bundled third-party copyright/license inventory: `THIRD_PARTY_LICENSES/GODOT_COPYRIGHT.txt`

The `GODOT_COPYRIGHT.txt` inventory is kept with the same engine line so notices for libraries incorporated into the official export template are not lost.

## EIRTeam.FFmpeg GDExtension and its FFmpeg shared libraries

NotLight uses the EIRTeam.FFmpeg GDExtension wrapper, licensed under MIT.

Copyright (c) 2018 Álex Román (EIRTeam).

- Upstream: https://github.com/EIRTeam/EIRTeam.FFmpeg
- Upstream release: **v1.1.4**
- Release tag: `autobuild-2025-11-12-13-44`
- Commit: `270e661`
- Official asset: `eirteam-ffmpeg-1.1.4.zip`
- Verified asset SHA-256: `1a8dbc4d7524172ca72517dac4ffb24965025c2f19067882be35376b75bc107c`
- Wrapper license: `THIRD_PARTY_LICENSES/EIRTeam.FFmpeg-MIT.txt`
- Exact file-hash/provenance record: `addons/ffmpeg/SOURCE_INFO.md`

The Windows and Linux runtime binaries used by NotLight were compared with the
official v1.1.4 release asset and **all 16 runtime binaries match byte-for-byte**.
The local `ffmpeg.gdextension` only omits upstream Android/macOS entries for
platform binaries NotLight does not ship.

The same official asset contains FFmpeg shared libraries identifying build
`N-111611-g5b11ee9429-20230724`. Their embedded configure line uses
`--enable-version3`, `--enable-shared`, and does not use `--enable-gpl` or
`--enable-nonfree`; the FFmpeg library layer therefore identifies as an
**LGPLv3-or-later** build. The relevant LGPL text is retained at
`THIRD_PARTY_LICENSES/EIRTeam.FFmpeg-FFmpeg-LGPLv3.txt`. External-library
licenses linked into that FFmpeg build also remain applicable.

For the public **source repository**, NotLight intentionally does not commit the
EIRTeam DLL/SO runtime files. The public **Windows ZIP also does not contain
these DLLs**. `START_NOTLIGHT.bat` downloads the exact official v1.1.4 asset on
the recipient machine and verifies its SHA-256 before installing the Windows
runtime. If a future NotLight release directly bundles these FFmpeg libraries,
the applicable LGPL source/notice/replacement review must be reopened.

## FFmpeg CLI — Gyan.dev FFmpeg 8.1.2 Essentials

NotLight uses pinned Gyan.dev FFmpeg 8.1.2 Essentials Windows x64 `ffmpeg.exe` and `ffprobe.exe` as external tools. The selected build is GPLv3 and includes GPL-enabled encoding libraries such as libx264/libx265. These executables are **not included in the public source repository or the public Windows ZIP**; the first-run Windows setup downloads the pinned provider archive directly on the recipient machine and verifies its SHA-256.

- FFmpeg upstream/source: https://ffmpeg.org/ and https://github.com/FFmpeg/FFmpeg
- Build provider: https://www.gyan.dev/ffmpeg/builds/
- License: `THIRD_PARTY_LICENSES/FFmpeg-GPLv3.txt`
- Exact artifact/source/hash information: `tools/ffmpeg/SOURCE_INFO.md`
- Source-delivery map: `CORRESPONDING_SOURCE.md`

If a future NotLight package directly redistributes this object code, retain the license notices and provide the exact Corresponding Source/build material by a GPLv3-compliant method. The current public bootstrap package avoids that direct redistribution and instead downloads the pinned provider archive on the recipient machine.

## Poppler PDF tools and poppler-data

NotLight uses Poppler command-line utilities `pdfinfo` and `pdftoppm` as a local PDF backend. The Windows runtime is pinned to `oschwartz10612/poppler-windows` release `v26.02.0-0`, packaging Poppler 26.02.0 and conda-forge dependencies together with upstream `poppler-data` 0.4.12.

The local development/smoke-test runtime retains only the utilities, `poppler.dll`, and the dependency closure needed by those utilities. Unused provider DLLs are intentionally excluded. The public NotLight Windows ZIP does **not** contain this Poppler runtime; first-run setup downloads the pinned provider package directly on the recipient machine.

- Poppler upstream: https://poppler.freedesktop.org/
- Windows package provider: https://github.com/oschwartz10612/poppler-windows
- Pinned provider release: `v26.02.0-0`
- Provider release ZIP SHA-256: `993e4a94376ed712fafc7058d724ea0b943d118bbd2305cd9ed55174eb85cda5`
- Poppler license: GPL-2.0-or-later
- Poppler GPL text: `THIRD_PARTY_LICENSES/Poppler-GPL-2.0.txt`
- Retained Windows dependency notices: `THIRD_PARTY_LICENSES/Poppler-Windows-Dependencies/`
- poppler-data notices: `THIRD_PARTY_LICENSES/Poppler-Data-COPYING.txt`, `THIRD_PARTY_LICENSES/Poppler-Data-Adobe.txt`, `THIRD_PARTY_LICENSES/Poppler-Data-GPL-3.0.txt`
- Exact runtime provenance/refresh procedure: `tools/poppler/SOURCE_INFO.md`

The Windows binaries depend on the Microsoft Visual C++ v14 x64 runtime. NotLight does not redistribute ad-hoc copies of `MSVCP140.dll` or `VCRUNTIME140*.dll`; the supported Microsoft Visual C++ Redistributable is treated as a Windows prerequisite.

If a future NotLight package directly redistributes this Poppler object code, keep the matching Poppler source/build recipe available to recipients in accordance with the applicable GPL terms. The current public bootstrap ZIP installs Poppler from the pinned upstream provider on the recipient machine.

## qpdf 12.4.0 PDF optimization backend

NotLight uses qpdf as an optional local backend for conservative PDF optimization. The pinned Windows package is the official qpdf 12.4.0 `qpdf-12.4.0-msvc64.zip`, licensed under Apache-2.0.

qpdf is copyright (c) 2005-2021 Jay Berkenbilt and (c) 2022-2026 Jay Berkenbilt and Manfred Holger. The upstream NOTICE also records qtest, Rijndael/public-domain and sphlib notices.

- Upstream: https://github.com/qpdf/qpdf
- Release: `v12.4.0`
- License: `THIRD_PARTY_LICENSES/QPDF-Apache-2.0.txt`
- NOTICE: `THIRD_PARTY_LICENSES/QPDF-NOTICE.md`
- Pinned artifact/hash information: `tools/qpdf/SOURCE_INFO.md`

NotLight's release package includes only `qpdf.exe` and `qpdf30.dll`. Microsoft `concrt140.dll`, `msvcp140*.dll` and `vcruntime140*.dll` copied from the upstream ZIP are intentionally **not** redistributed; users install the supported Microsoft Visual C++ Redistributable x64 separately.

## Typst 0.15.1 + MiTeX 0.2.7 formula backend

NotLight renders formulas locally through a pinned Typst/MiTeX stack:

- Typst compiler 0.15.1 — Apache-2.0; the compiler NOTICE and third-party attributions are retained in `THIRD_PARTY_LICENSES/Typst-NOTICE.txt` and beside `typst.exe` where applicable.
- MiTeX package 0.2.7 — Apache-2.0; the package manifest names Myriad-Dreamin, OrangeX4, Enter-tainer and Shichien as authors.

Upstream projects:

- https://github.com/typst/typst
- https://github.com/mitex-rs/mitex
- https://typst.app/universe/package/mitex/

License copies are stored at `THIRD_PARTY_LICENSES/Typst-Apache-2.0.txt` and `THIRD_PARTY_LICENSES/MiTeX-Apache-2.0.txt`. `tools/typst/SOURCE_INFO.md` records pinned versions, hashes and the offline local-package contract.

The large `typst.exe` binary is not committed to the source repository or included in the public Windows ZIP. First-run setup downloads the pinned official Typst archive on the recipient machine and verifies its SHA-256. The small MiTeX package material is included with its Apache-2.0 license and provenance.


## Paddle Formula OCR — PaddlePaddle 3.0.0 + PaddleX 3.0.3 + PP-FormulaNet_plus-S

NotLight can optionally recognize a mathematical expression from an in-memory clipboard
screenshot using a project-local CPU runtime. The runtime is deliberately **not bundled**
in the source archive; Windows setup installs/downloads it into
`tools/paddle_formula/windows/` and verifies the selected model weights.

- CPython 3.10.11 x64 — Python Software Foundation license; downloaded application-locally from the official NuGet `python` package
- PaddlePaddle 3.0.0 — Apache-2.0
- PaddleX 3.0.3 with the OCR extra — Apache-2.0
- PaddleOCR Python package — **not installed**
- PP-FormulaNet_plus-S — Apache-2.0
- Model revision: `3d46f557e3a1752f4bf81202395af3b5ecfadfd2`
- Model `inference.pdiparams` SHA-256: `e464f94412feaa98f8791eacc84684f887b3569e30e80c52b8112e9cf7d4069b`
- License copy: `THIRD_PARTY_LICENSES/Paddle-Apache-2.0.txt`
- Exact runtime/data-boundary record: `tools/paddle_formula/SOURCE_INFO.md`

The NotLight sidecar is GPL-3.0-or-later project code. It calls PaddleX's public direct
formula predictor with an explicit local model directory. It does not install PaddleOCR's
unrelated IE/multimodal extras. After setup, runtime networking is blocked; PaddleX is
given a local Windows font so it cannot lazily download visualization fonts. OCR-only
clipboard screenshots are transferred in memory and are not imported into NotLight's
Resource Library.

## Python Compute Runtime — CPython 3.13.15 + SymPy 1.14.0 + mpmath 1.3.0

NotLight performs its first structured school-mathematics computations through a separate
application-local runtime under `tools/python_compute/windows/`. This runtime is independent
from Formula OCR and is not bundled in the public Windows ZIP; first-run setup downloads
and SHA-verifies the exact upstream artifacts on the recipient machine.

- CPython 3.13.15 x64 embeddable — Python Software Foundation license
- SymPy 1.14.0 — BSD-3-Clause
- mpmath 1.3.0 — BSD-3-Clause
- Exact artifact URLs and SHA-256 values: `tools/python_compute/SOURCE_INFO.md`

The NotLight compute sidecar is GPL-3.0-or-later project code. It accepts only the bounded
NotLight Math Contract v1 JSON AST, constructs SymPy objects explicitly, blocks networking,
and does not evaluate raw user-provided Python/SymPy source text. The installed runtime is
kept private and is intentionally excluded from the public bootstrap ZIP.

## NotLight ambient phrase reference catalog (CC0-1.0)

`localization/ambient/phrases.json` is retained as an author/reference catalog for the Hub ambient phrases. The running application resolves those phrases through the normal localization catalogs instead of loading this JSON file directly. The phrase texts in the reference catalog are dedicated under **CC0-1.0**.

- Catalog: `localization/ambient/phrases.json`
- License text: `THIRD_PARTY_LICENSES/CC0-1.0.txt`

## Optional handwritten-math runtime

The experimental Handwritten Open LaTeX adapter can invoke a **user-selected local Seshat runtime**. Seshat is not bundled in this source archive or in NotLight durable data. The recognition code performs no runtime download; the public `START_NOTLIGHT.bat` automatically invokes `tools/seshat/ensure_windows.ps1` (also available for source development), which can download pinned upstream Seshat source and official Boost 1.54.0 headers, verify the Boost archive SHA-256, and build a local Windows runtime on the user's machine. The NotLight Windows build profile intentionally supports only the SCGINK input path used by `InkExpression`: the temporary build source removes Seshat's unused InkML/Xerces input adapter, so Xerces is not linked or shipped. Recognition/model/RNNLIB/grammar code remains Seshat. Boost headers are temporary build inputs and are not copied into the installed runtime. Upstream: <https://github.com/falvaro/seshat>. Seshat is licensed under GNU GPL v3; a copy is retained at `THIRD_PARTY_LICENSES/Seshat-GPLv3.txt`.



## Release bootstrap / dependency inventory supplement (0.3 RC1)

The public ZIP contains the NotLight application, Godot export runtime, qpdf, MiTeX and project artwork. It does not include the downloaded FFmpeg/EIRTeam, Poppler, Typst executable, Python/Paddle/model or Python Compute runtime payloads. Do not redistribute an already-provisioned user directory as the public bootstrap ZIP.

- CPython 3.10.11 and 3.13.15: Python Software Foundation license; exact distribution license files remain in the upstream local runtime archives. See https://docs.python.org/3/license.html and the respective source information files. The project does not ship those interpreters.
- SymPy 1.14.0 and mpmath 1.3.0: exact version license texts retained in `THIRD_PARTY_LICENSES/SymPy-BSD-3-Clause.txt` and `THIRD_PARTY_LICENSES/mpmath-BSD-3-Clause.txt`.
- pip 25.3 is a first-run OCR installer input (MIT, https://github.com/pypa/pip); its wheel is downloaded and hash-checked, not shipped in the public ZIP.
- The OCR dependency set is listed in `tools/paddle_formula/windows/FORMULA_RUNTIME_LOCK.txt`; the actual installed versions are captured in `installed-packages.txt`. Wheel metadata and license files are retained in the private runtime. The version lock is not a full hash lock for every transitive wheel; the public ZIP contains no installed wheels. Model weights are separately hash-checked.
- Optional Seshat source build inputs: MSYS2 (https://www.msys2.org/, individual package licenses), Boost 1.54.0 (BSL-1.0, https://www.boost.org/LICENSE_1_0.txt). Neither toolchain nor installed Seshat binary is shipped. They are used by the automatic first-run source-build installer.
- Microsoft Visual C++ Redistributable x64 is a system prerequisite if not already present; the public package does not redistribute it. Official download: https://aka.ms/vc14/vc_redist.x64.exe .
- External AI services / user-supplied modules are not bundled model weights or project dependencies; their independent terms and licenses apply.

The inventory is a technical release checklist, not a legal certification. Re-audit exact bundled binaries, upstream notices and corresponding source obligations before changing from bootstrap distribution to direct redistribution.
