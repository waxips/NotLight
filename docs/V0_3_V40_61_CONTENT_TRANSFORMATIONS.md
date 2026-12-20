# NotLight 0.3 — v40_61 Content Transformations (Developer Preview)

## Architecture

`scripts/transform/` owns the local extraction/paste conversion service, common plan and item types, board preview, transactional create command and local selection panel. It does not import the AI subsystem. The AI wire parser continues to enforce its original restricted create-only protocol. AI and local operations share geometry, preview and transactional creation; no new model requests are needed for local operations. The old three AI script paths are retained as inert compatibility files for overlay upgrades, not as active duplicate implementations.

## Usage

- Select a rich document or table and use the extraction icon on its context toolbar. Choose formulas, tables, code or all supported blocks. Formula extraction includes inline math and table cells; identical formulas are deduplicated. Combined mode also includes intact tables. Fenced program code becomes a separate rich document, never executable code. Inline code is not extracted as a block. Source object stays unchanged.
- Check/uncheck proposals, choose column/grid/row, review the actual board preview and apply. Creation is grouped into one history entry. Source-record and board changes are checked before applying. Whole-table copies preserve manual dimensions when source matches. A table extracted from a mixed document uses automatic dimensions.
- Ctrl+V retains automatic behavior. Ctrl+Shift+V opens the format picker; available choices depend on the input. Raw text is preserved, including Markdown syntax. CSV can be explicitly selected as a table without changing automatic paste rules. The previous clipboard history is available in this panel and via Ctrl+Alt+Shift+V. Native clipboard objects and image data retain the original paste path: confirmation (and a thumbnail for images), not the full spatial plan preview. There is no new HTML clipboard reader. Existing clipboard OCR shortcut Ctrl+Alt+V stays intact.
- Resource and module drawers use a common bounded 510-unit target width. The resource library groups its views under one menu and can use a two-column resource grid on sufficiently wide screens.
- Rich editors now use an in-tree Control overlay rather than a Window, centered and warmed up before display. Table content is centered where it fits, with scrolling for larger tables. The close button follows Source. The settings dialog opened from a board includes a hub exit action routed through the existing save-and-close path; hub settings do not include it.

## Constraints and verification

Local plan limits: 48 objects, 24,000 total source characters, 1,800 per standalone formula; oversized alternatives are not offered. The original source is not changed. AI wire limits are unchanged. Existing formats and non-rich object stores are retained. The extraction architecture is a foundation, not a fully general conversion graph: arbitrary document assembly, live source links and block-level prose decomposition remain future work.

No new dependencies. Four localized dictionaries updated. Python contracts and project/release validation run in this environment. Godot 4.4.1 is not installed and network retrieval failed, so compilation, UI behavior, FPS and the newly extended runtime smoke test have not been verified by executing Godot. See `tools/rich_content_smoke_test.gd` and `docs/V0_3_V40_61_TEST_CONTENT.md`.
