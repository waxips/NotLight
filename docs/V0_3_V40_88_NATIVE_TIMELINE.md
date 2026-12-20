# v40_88 · Native timeline (0.3.0)

- Native timeline model, retained renderer, localized editor, fixed viewport or expanded fit, horizontal/vertical orientations, list or chronological spacing, periods and independent tracks. Local scrolling via selected object's Shift+wheel or context arrows, editor slider; no persistent scroll offset.
- Events support text, chart, geometry, graph, shape, short asset-free Markdown document/table blocks. Full media players, assets and embedded boards remain independent entities; recursive timeline state is rejected.
- Native module picker on both levels, clipboard JSON and bounded rich token, rich editor and static fit previews; auto-resize on Apply as one undoable command. Existing format versions unchanged.
- Added portable validation, static contract tests, timeline smoke test scheduled before Windows export, and example board. Desktop version 0.3.0.
- Godot executable is unavailable in authoring environment. Static checks do not prove runtime/UI performance. Test actual import, camera interaction, long timelines, editing and undo/redo locally before release. Fixed viewport fits cross-axis rows by scaling; choose fewer visible events or larger viewport for crowded tracks. Rich preview is fit-only. Event Markdown has no async formula or external asset loading.
- Selected timeline toolbar also toggles Fit / Scroll directly (undoable entity transform).
- Verification in this environment: 589 Python contract tests passed, 1 skipped, one inherited Python escape warning; static project and four locale bundles passed; 7 example packages passed portable preflight. The smoke test is added but not executed here.
