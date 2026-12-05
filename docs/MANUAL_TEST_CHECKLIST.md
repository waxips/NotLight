<!-- SPDX-License-Identifier: GPL-3.0-or-later -->
# Manual Test Checklist

Use this checklist on a clean supported Windows x64 installation for a release candidate. Automated/static checks remain mandatory; this list covers behavior that should be observed in the exported application.

## Startup and shell

- [ ] The application starts from the packaged `dist/` directory without relying on developer-machine paths.
- [ ] Hub, board creation/opening, settings, About, Credits, and Resource Library open without visible errors.
- [ ] Text in About/Credits is readable in the current theme.
- [ ] HTTP(S) links in About are visibly interactive and open in the system browser; non-HTTP(S) metadata is not opened.

## Boards and portable data

- [ ] Create, save, reopen, rename, and delete a test board.
- [ ] Add representative text, drawing, connector, image, audio, video, PDF, note, and module objects supported by the build.
- [ ] Export and re-import a `.notlight-board` package and compare content/state.
- [ ] Reject a deliberately malformed portable package without writing payload outside the intended destination.

## Resource Library and media

- [ ] Import representative image, audio, video, and PDF assets.
- [ ] Confirm Library-backed background audio can be selected and remains referenced while configured.
- [ ] Play foreground audio/video/voice media and confirm background music ducks and returns correctly.
- [ ] Verify PDF metadata/page rendering and thumbnails.
- [ ] If qpdf optimization is enabled, create an optimized PDF variant and confirm the original remains available.

## Formula rendering

- [ ] Render representative inline/display formulas with the bundled Typst/MiTeX stack while offline.
- [ ] Confirm missing/invalid formula input reports an error without corrupting the note/board.

## Localization and dialogs

- [ ] Switch among bundled locales and inspect Hub, Settings, About, Credits, Library, and representative board toolbars.
- [ ] Verify About GitHub link opens correctly.
- [ ] After replacing the Telegram placeholder with a full `https://t.me/...` URL, verify it is linkified and opens correctly.

## Runtime sidecars

- [ ] Run `CHECK_WINDOWS_EXPORT.bat` successfully from the assembled release.
- [ ] FFmpeg/ffprobe report the pinned expected version/build.
- [ ] Poppler `pdfinfo`/`pdftoppm`, qpdf, and Typst execute from packaged paths.
- [ ] Test on a machine with the supported Microsoft Visual C++ Redistributable x64 installed and no developer-only runtime directories on `PATH`.

## Release/compliance gate

- [ ] Run `python tools/validate_release_compliance.py` on the clean source tree.
- [ ] Resolve every item identified by `python tools/validate_release_compliance.py --public-release` before claiming a redistributed binary archive is compliance-reviewed.
- [ ] Confirm `.godot/`, caches, build directories, user data, and undocumented audio are absent from the source-release tree.
- [ ] Regenerate and verify `FILE_CHECKSUMS.sha256` only after the final release-source change.
- [ ] Confirm the exact license/notices and corresponding-source arrangement match the exact binaries being distributed.

## Handwriting + LaTeX reference companion UX

- [ ] At 1920×1080, 1600×900, 1366×768, and 1280×720, open Handwritten Formula and then LaTeX Reference; the panels are side-by-side with a visible gap and never overlap.
- [ ] Closing LaTeX Reference restores the handwriting workspace to its normal centered geometry without losing the draft.
- [ ] On a viewport too narrow for both minimum widths, LaTeX Reference becomes the readable foreground surface instead of overlapping the handwriting panel; closing it restores handwriting.
- [ ] Every visible reference card keeps syntax and rendered example horizontally paired; no compact mode hides the rendered example.
- [ ] Scroll through the reference and confirm previews appear for newly visible cards without a long full-catalog render stall.
- [ ] With LaTeX Reference open from handwriting, plain `Space` opens the reference Pie (Insert/Search/Close/Mode), not the handwriting Pie.
- [ ] Search receives keyboard input only after an explicit click or the Pie Search action; `Esc` closes the reference and returns focus to the prior handwriting control.
- [ ] Resize the window repeatedly while both surfaces are open; geometry remains non-overlapping and the current LaTeX/ink draft remains intact.

## Cold first-open modal geometry

- [ ] From a fresh process start, open Formula Editor once; its first visible frame uses the same bounded geometry as later opens and the action row is reachable.
- [ ] From a fresh process start, open Handwritten Formula once; the first visible presentation already matches a normal later reopen: no downward stretch, no clipped bottom, and Cancel/Recognize/Insert stay reachable.
- [ ] Without closing the first handwriting session, open LaTeX Reference once; its first visible companion presentation already matches later opens: both panels stay fully inside the viewport, never overlap, and reference cards remain horizontal.
- [ ] Close/reopen Handwritten Formula and LaTeX Reference and compare geometry; the cold-open and warm-open layouts should be visually equivalent apart from intentional opening animation.
- [ ] Open Settings once from a fresh process; its adaptive modal size is viewport-bounded on the first presentation rather than only after a resize/reopen.
- [ ] Recheck Possible Formula Paste from a cold process; its existing post-layout refit still keeps the review card bounded and all actions reachable.

## Video Feed v40.31 micro-UX

- [ ] Open Feed and confirm the Like and Share controls have no circular black button backgrounds; only large centered SVG icons are visible over the video/ambient field.
- [ ] Like an item from UI, Pie, and double-click. The liked state remains a Resource property and the Feed heart becomes a filled red heart.
- [ ] Open Share from its icon, then press Share again; the share panel closes instead of reopening/repositioning itself.
- [ ] Open Share, then single-click the video. The share panel closes and playback state does not change from that click.
- [ ] With Share closed, a normal single click still toggles playback and a double-click still likes the current video.
- [ ] Leave the pointer and keyboard idle while a video is playing. The lower YouTube-style playback chrome fades/slides away after a short delay while the side Like/Share icons remain available.
- [ ] Move the pointer or interact with the Feed after the lower chrome hides; controls return immediately and remain fully clickable.
- [ ] Pause the current video and remain idle; the lower controls stay visible rather than disappearing while paused.
- [ ] Let a video reach the end; it loops the same Resource and never advances the Feed automatically.
- [ ] Reopen Feed repeatedly with at least three videos. Each open builds a fresh randomized closed-loop queue; navigation remains explicit and the last item wraps to the first.
