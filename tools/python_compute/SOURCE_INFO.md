# NotLight Python Compute runtime provenance

NotLight's first structured mathematics backend uses a dedicated application-local
runtime under `tools/python_compute/windows/`. It is deliberately independent from the
Formula OCR Python runtime and never falls back to a Python installation from PATH,
the Windows registry, or the user's site-packages.

Pinned runtime contract:

- CPython **3.13.15 x64 embeddable** — Python Software Foundation license
- SymPy **1.14.0** — BSD-3-Clause
- mpmath **1.3.0** — BSD-3-Clause
- Math Contract protocol **v1**
- NotLight compute sidecar protocol **v1**

Pinned upstream artifacts and SHA-256:

- `python-3.13.15-embed-amd64.zip` (official release artifact; 11,009,825 bytes)
  - https://www.python.org/ftp/python/3.13.15/python-3.13.15-embed-amd64.zip
  - `d1f04d990aee1253d8569e8e5104e30fa9f5fa830899f14843448872d936a2cf`
  - Important: this checksum belongs to the exact `*-embed-amd64.zip` file linked by the Python 3.13.15 release page; the similarly named `*-embeddable-amd64.zip` is not interchangeable.
- `sympy-1.14.0-py3-none-any.whl`
  - https://files.pythonhosted.org/packages/a2/09/77d55d46fd61b4a135c444fc97158ef34a095e5681d0a6c10b75bf356191/sympy-1.14.0-py3-none-any.whl
  - `e091cc3e99d2141a0ba2847328f5479b05d94a6635cb96148ccb3f34671bd8f5`
- `mpmath-1.3.0-py3-none-any.whl`
  - https://files.pythonhosted.org/packages/43/e3/7d92a15f894aa0c9c4b49b8ee9ac9850d6e63b03c9c32c0367a13ae62209/mpmath-1.3.0-py3-none-any.whl
  - `a0b2b9fe80bbcd81a6647ff13108738cfb482d481d826cc0e02f5b35e5c88d2c`

`INSTALL_RUNTIME.ps1` downloads those exact files, verifies every SHA-256, expands them
only inside NotLight's private compute directory, leaves the embeddable interpreter's
`import site` disabled, adds only its private `Lib/site-packages`, and runs a real
`2*x + 5 = 17 -> x = 6` sidecar smoke test before writing the readiness marker.

The sidecar accepts only NotLight Math Contract v1 JSON AST. Raw user strings are never
passed to `eval`, `sympify`, or `parse_expr`. Networking is blocked inside the sidecar
before SymPy is imported. The public bootstrap ZIP contains the installer/lock/sidecar,
but not the downloaded Python/SymPy/mpmath runtime.
