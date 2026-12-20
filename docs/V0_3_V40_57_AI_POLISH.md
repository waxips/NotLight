# NotLight 0.3 — v40_57 AI Polish & Context

Developer Preview, based on v40_56. GPL-3.0-or-later. No new external dependency or board file format change.

## Fixed lifecycle and layout

The reported recursion (`close_panel` -> `_set_settings_visible` -> `_update_geometry` -> `BoardScreen._sync_spatial_input_ownership` -> `close_panel`) was synchronous. The close path now has a reentrancy guard, hides before updating settings, does not cancel the HTTP request, and only saves the profile when settings are actually dismissed. Board input ownership coalesces nested notifications. Escape closes an open context dialog, settings, or chat in that order, including when the pointer is over the board. Opening uses a scroll boundary and two layout frames before the first painted frame; obsolete opens are rejected by a serial. The quick popup is up to 480 × 650 UI units, limited by available space. This change covers the AI panel and its views; it does not refactor every other application dialog.

The composer uses a 42 × 42 arrow icon and a stop icon during generation. Enter/Ctrl+Enter sends, Shift+Enter inserts a newline. A follow-up draft can be entered while the current response arrives. Plan editing temporarily occupies the chat viewport and hides ordinary context/composer controls; apply/reject are still accessible. The previous chat remains intact. Focus outlines are suppressed only on AI rich text and its scroll boundary, while text selection remains enabled.

## Message typography and formulas

AI rich text inherits the NoteRichText theme (real system font weights and italics instead of synthetic emboldening). Display equations use separate, sized TextureRect blocks, with the existing Typst/MiTeX texture service. Inline formulas use the small inline rendering path. Failed or unsupported formulas retain source text. The renderer is not a full Markdown or TeX engine; complex Markdown spanning inline math, unrecognized formats and very long equations can still need manual correction. Theme/visual changes have not been verified by running Godot in the build environment.

## Context and conversation

Each sent question contains an immutable copy of the explicitly captured board snapshot (scope, objects, source text/LaTeX, IDs, links and truncation). A context chip opens a bounded dialog with a readable list; Copy JSON includes the exact captured fields. It is not a fresh query against the board, so later changes do not replace the original context. Quick actions on old answers attach the selected answer to the new draft, rather than copying thousands of characters into the composer. The user must still explicitly send the request. The reference is capped at 12,000 characters, or 3,200 in light mode, with an explicit truncation marker; the actually sent reference is inspectable on the message.

Model-facing history keeps up to six complete user/assistant pairs and 32,000 characters (two pairs and 3,200 characters in light mode), including historical board context when it fits. Oversized pairs retain the question and a bounded answer rather than cutting a JSON snapshot halfway; the provider receives a truncation notice. Scope switches clear model-facing history and references, retaining on-screen cards. Provider/model/key changes and changing boards clear the conversation. History and context snapshots are session-only. No API keys or conversation data are persisted by this change. A deliberate old-answer reference may contain material from earlier scopes; the user sees the attachment before sending.

## Local conversion vs model actions

"To board" and "Text and formulas" use the same scanner as the rendered chat. It handles dollar/bracket delimiters, explicit math fences, selected standalone TeX environments and conservatively recognized bare equations. Regular code fences, dates and prose are not intentionally promoted to math. Inline single variables/numbers are preserved as text. NotLight currently represents substantial expressions as separate native formula objects, not arbitrary embedded math in text objects.

Local answer conversion and subsequent plan editing accept up to 48 objects and 24,000 source characters, with per-object 1,800-character limit and whitespace-aware splitting. Model-supplied JSON remains capped at 12 objects, 20 links and 9,000 characters, create-only. Existing objects are not changed without confirmation. Preview can be relocated without an additional LLM request; layout searches in multiple directions, tests individual blocks if the bounding area contains objects, and retains existing coordinates on failure. Approved changes remain a single undoable command. A bounded plan can still fail if there is no suitable free area. Huge answers beyond the local limits require a smaller excerpt.

## Verification

- `python -m pytest -q tools` — includes seven new source/regex tests and updated budget contracts.
- `python tools/validate_project.py`
- `python tools/validate_localization.py`
- `python tools/validate_release_compliance.py` (after removing test caches).
- Godot runtime regression: `godot --headless --path . --script res://tools/notlight_ai_smoke_test.gd`. The test includes a reentrant close callback, first geometry checks, snapshot/history tests, math texture block and long export. The panel test overrides profile persistence so it does not modify the user's actual connection settings. The existing Windows build script already runs it.

Godot executable is not available in the build environment and the binary download was blocked. Runtime test execution, actual GUI appearance, API round-trips and measured FPS are not confirmed here. The prior OpenRouter/LM Studio HTTP and SSE providers, native formula renderer, drawing and board DOD stores were not modified.

## Recommended interactive checks

1. Open a board, Ctrl+Shift+J. Open settings, change a parameter, return, pan, then press Esc. Repeat while the pointer is over the board and while a request is running. Reopen; the request should continue.
2. Compare the first open of quick/docked/settings/plan views. Test a reduced window size; scroll rather than allowing panels to expand outside the window.
3. Send a selected formula to the model. Select a different formula, then open the first message's context chip. It must show the original selection. Follow up without changing scope; then switch to no-board and verify the history reset notice.
4. Request an equation with Markdown bold headings and seven equations. Check compact formula blocks, selected text and no overflowing focus frame. Try all local insertion actions, modify the plan, relocate and apply. Ctrl+Z should remove the generated objects only.
5. Request a long answer with more than 12 but no more than 48 locally extracted objects. Verify plan editing, formula-only extraction and the mixed transfer. Normal code fences should remain text.
6. Use the existing OpenRouter configuration and free model. Test optional SSE separately; no transport change is required.
