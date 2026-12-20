# Local Seshat runtime for Handwritten Open LaTeX

NotLight's experimental Handwritten Open LaTeX capability uses **Seshat** as a removable local recognition provider. Seshat is open-source GPL-3.0 software and recognizes online handwriting from stroke sequences into LaTeX. NotLight itself serializes `InkExpression` exclusively as **SCGINK**. Upstream also supports InkML input through Xerces-C, but the NotLight Windows runtime intentionally omits that unused input adapter so the local build does not depend on Xerces at all. The recognition model, bundled RNNLIB, grammar/config data and SCGINK parser remain Seshat's implementation.

Upstream project: https://github.com/falvaro/seshat

## Windows: automatic local setup

Public Windows packages install Seshat automatically when the user double-clicks `START_NOTLIGHT.bat`. It downloads the pinned source and builds locally without further prompts. Re-running setup reuses a smoke-tested runtime. For source development or repair, from the NotLight source/archive root run:

```text
INSTALL_SESHAT_WINDOWS.bat
```

or directly in PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\seshat\install_windows.ps1
```

The setup script is intentionally an **explicit install-time network action**, not runtime network behavior inside NotLight. It:

1. resolves the requested Seshat revision from the upstream GitHub repository (the default is pinned to commit `84c677cf3b916646ea122003236b5ca96039ff2a`, never moving `master`);
2. downloads that exact source archive, verifies the SHA-256 of the default pinned commit, and records its SHA-256 + resolved commit;
3. prepares a fail-closed **NotLight SCGINK-only Windows build profile**: it removes only the 12 Xerces includes and the `loadInkML()` implementation from `sample.cc`; if the pinned source shape does not match exactly, setup stops rather than applying a fuzzy patch;
4. downloads official Boost **1.54.0** from `archives.boost.io`, verifies the published SHA-256, and uses it only as build-time headers for Seshat's 2013/2014-era RNNLIB;
5. supplies a temporary build-only `values.h` shim mapping the removed legacy POSIX header to standard `<climits>` and `<cfloat>`;
6. applies a fail-closed modern-GCC compatibility patch to the pinned RNNLIB source: range streaming is declared before `str()`, dependent tuple access uses `template get<N>()`, and duplicate template default arguments are removed from two definitions;
7. compiles the Seshat/RNNLIB code in its native C++03 model with modern MinGW-w64;
8. runs compiler preflights for `online.cc`, `featureson.cc`, the transformed SCGINK-only `sample.cc`, `WeightContainer.cpp`, and an executable-use probe of the real `Helpers.hpp`; the probe instantiates both vector and tuple streaming and additionally asserts that **exactly Boost 1.54.0 + C++03** are active;
9. builds with `LINK=-lm`, so Xerces is neither linked nor copied into the runtime;
10. copies the required compiler runtime DLL closure beside `seshat.exe`;
11. executes the produced **Windows `seshat.exe`** against upstream `SampleMathExps/exp.scgink` and requires the normalized result `(x+y)^{2}` (or the commuted equivalent); installation is committed only if that real recognition smoke test succeeds;
12. atomically installs the result and writes `.NOTLIGHT_SESHAT_RUNTIME.json` provenance metadata describing the exact Seshat commit, Boost archive/hash, compiler identity/packages and SCGINK-only build profile.

### Why the Windows runtime is SCGINK-only and uses build-era Boost

The previous experimental setup path proved two independent compatibility problems: current Boost no longer matches the C++03 assumptions of Seshat's bundled RNNLIB, and current Xerces no longer provides a useful compatibility target for Seshat's old InkML parser under the same C++03 build. Neither dependency is needed for NotLight's actual handwriting path: upstream documents Boost as headers-only, and Xerces is used specifically for **InkML input**, while NotLight always writes SCGINK.

The Windows build therefore reproduces the dependency model that NotLight actually needs instead of porting unused 2014-era adapters at install time. Boost is pinned to official 1.54.0 (2013), and the optional InkML/Xerces input adapter is removed from the temporary build source. The final runtime still uses Seshat's recognizer, models, grammar, RNNLIB and SCGINK input path. An upstream Seshat build can still retain InkML support; the limitation applies only to the removable NotLight Windows runtime profile.

The installer does **not** use `winget`. If the build toolchain is missing, it discovers the newest **stable** dated MSYS2 x86_64 release (never the moving `nightly_x86_64` release), downloads the official self-extracting base archive, and verifies the published SHA-256 when that release exposes one. If GitHub release discovery is unavailable, it falls back to the official `repo.msys2.org` distribution index. No handwriting samples are transmitted by this process; network access is only for downloading the open-source build inputs during this explicit setup step.

For project-local MSYS2 on a non-system drive, setup deliberately uses the official `msys2_shell.cmd` UCRT64 launcher for every login/build command. Before the first shell starts, the installer also seeds MSYS2's `/etc/hosts`, `/etc/protocols`, `/etc/services`, and `/etc/networks` using the corresponding tiny Windows system files. MSYS2 normally performs this copy itself on first launch; doing it natively in PowerShell avoids a known fragile path-conversion edge case where a post-install script can hand GNU `cp` a literal `C:\Windows\...` path when the MSYS2 root lives on another drive. This reads only a few kilobytes from Windows and does not install payloads on `C:`. MSYS command output is forced to `C.UTF-8` so failures remain readable in Windows PowerShell.

MSYS2 core updates have one unusual lifecycle rule: when `msys2-runtime` itself is upgraded, pacman intentionally terminates every process using the old runtime, including the shell that launched the update. The installer models this as an explicit restart state rather than treating the native exit code as a generic failure. It accepts that restart only when MSYS2 emitted its documented core-update restart message and a newly launched independent shell subsequently passes a `bash`/`pacman`/`msys2-runtime` health check; then it continues the full upgrade until a pass exits normally. Any other non-zero update is still fatal. This matches MSYS2's documented requirement to relaunch the shell after a core upgrade.

Every MSYS command, compiler identity and native exit code are written to `tools/seshat/install-latest.log`. On failure the console shows a bounded list of the first compiler/build errors plus the final diagnostic lines instead of flooding the terminal with thousands of candidate overload messages; the complete output remains in that log. A healthy toolchain retained after a failed build is reused on the next attempt, and if the required compiler packages are already present the installer deliberately does **not** perform another system upgrade before retrying the source build.

MSYS2 is only a **build dependency**. After any successful smoke-tested install, the project-local toolchain is removed by default even if it came from an earlier failed attempt; use `-KeepToolchain` only if you deliberately want to retain it. If setup fails while the toolchain is healthy, it is kept for the next retry instead of downloading/bootstrapping it again. A conservative **~3 GB of free space** on the NotLight drive remains recommended during a first build, but the SCGINK-only profile is smaller than the previous Xerces-based attempt and permanent usage is only the final Seshat runtime + compiler DLL closure.

Default project-local locations:

```text
<NotLight>\tools\runtimes\seshat
<NotLight>\tools\toolchains\msys64   (temporary by default)
<NotLight>\tools\.notlight-setup-temp   (temporary; removed after setup)
```

So if NotLight lives at `D:\New_Home_Branch\NotLight`, the Seshat runtime is created at:

```text
D:\New_Home_Branch\NotLight\tools\runtimes\seshat
```

After setup, open **Handwritten Formula**. NotLight first checks the saved location and then the standard project-local `tools/runtimes/seshat` location, validates the executable plus every `Config/...` resource referenced by `Config/CONFIG`, and connects it automatically. **Choose Seshat** remains available as an explicit fallback for a compatible runtime stored elsewhere.

For automation you may choose other no-space project/local paths or a revision:

```powershell
.\tools\seshat\install_windows.ps1 `
  -InstallRoot D:\New_Home_Branch\NotLight\tools\runtimes\seshat `
  -ToolchainRoot D:\New_Home_Branch\NotLight\tools\toolchains\msys64 `
  -Revision 84c677cf3b916646ea122003236b5ca96039ff2a `
  -AcceptToolchainInstall `
  -KeepToolchain   # optional; normally omit this
```

Use `-Force` only when intentionally replacing an existing local runtime.

## Runtime layout

NotLight expects:

```text
<seshat-root>/
  seshat.exe
  Config/
    CONFIG
    Grammar/...
    SymRec/...
```

On Windows the local recognition bridge uses relative CONFIG paths and sets the process working directory to the runtime folder. This allows spaces and Unicode in the package path without changing Seshat's parser. The legacy non-Windows path still uses absolute CONFIG rewriting and requires a root without whitespace. No handwriting data is uploaded.

MSYS2 itself needs a short ASCII real path without spaces. The automatic `ensure_windows.ps1` uses the existing project-local compiler when the project path is suitable; otherwise it creates a private temporary NTFS workspace, builds there and smoke-tests the runtime after copying it to the actual package path. Automatic MSYS2 setup requires a verified provider SHA-256 (detached hash or GitHub asset digest) or a valid Authenticode signature. The temporary workspace is removed after the attempt; if that alternate-path build fails it may need to download the compiler again. The diagnostic log is retained. The final runtime remains separate from durable Formula/Board data.
