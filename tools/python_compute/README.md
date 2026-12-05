# NotLight Python Compute Runtime

This is a separate, application-local Python capability for structured school-math computations. It is intentionally independent from Formula OCR's Paddle runtime and never falls back to a system Python installation.

Math Contract v1 JSON crosses the process boundary. The sidecar constructs only allow-listed SymPy objects; raw Formula text/LaTeX is never evaluated as Python or passed to `sympify`/`parse_expr`.

## Windows project setup

For normal development/testing you do **not** need to run the whole release bootstrap.

From the project root, double-click:

`INSTALL_PYTHON_COMPUTE_WINDOWS.bat`

It provisions only the private Compute runtime (CPython 3.13.15 embeddable x64 + SymPy 1.14.0 + mpmath 1.3.0) and immediately runs the sidecar self-test. To re-check an already installed runtime without downloading it again, run:

`CHECK_PYTHON_COMPUTE_WINDOWS.bat`

The lower-level scripts live in `tools/python_compute/windows/` and are also used by the full dependency/bootstrap path.

Windows provisioning is pinned and SHA-256 verified in `windows/INSTALL_RUNTIME.ps1`. The downloaded `windows/python/` directory and readiness marker are runtime state, not source artifacts and must not be committed or bundled into bootstrap releases.

## Root wire contract

NotLight keeps root degree strictly typed as an integer inside Math Contract v1. `MathComputeWireV1` owns the JSON process boundary. Square roots use the stable protocol-v1 `sqrt` function spelling. Indexed roots use function-free arithmetic carriers made only from `div`, `pow`, `number`, and the recursively encoded radicand. For odd degree `n`, the carrier is `a / (a^(n-1))^(1/n)`; for even indexed roots it is `a^(1/n)`. The current sidecar recognizes these exact AST shapes immediately after validation and restores first-class root semantics before provider conversion, so the transport does not depend on `root`, `sign`, or `abs` helper functions. The odd carrier is never evaluated as the semantic expression by the current sidecar, which also preserves the correct value at `a = 0`.

The sidecar advertises an explicit build/wire identity in both `ready` and result events. Before `--serve` emits `ready`, it runs the GUI regressions `sqrt(x+1)=3`, `sqrt(x+1)+sqrt(x-2)=3`, and the indexed-root evaluation `root(-216,3)=-6` through the exact function-free indexed-root compatibility representation and an actual UTF-8 JSON encode/decode cycle. A process that cannot solve those root requests is not considered ready for Formula Actions.
