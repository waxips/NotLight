# NotLight 0.3 — AI object formats (v40_90)

Source profile: v40_90 Native Stereometry source archive, Godot 4.4.1, board schema 13. This is a practical authoring reference, not a promise that every internal storage feature is a public clipboard format. Pair with `NOTLIGHT_AI_BOARD_GENERATION.md` for binary packages. Prefer data, never executable scripts. Examples below are JSON unless marked Markdown. Copy only the contents of code fences.

## Choose the transport

| Object | Direct text paste | Board package |
|---|---|---|
| Geometry, graph, chart, timeline, stereometry, vector shape | `notlight.object` JSON | module record |
| Rich table | Markdown pipe table | rich-table module |
| Rich document | Markdown heading + prose | rich-document module |
| Formula | LaTeX (heuristic detection) | formulas |
| Plain text | plain text | text_blocks |
| Image, video, audio, PDF, note | use native file/import workflow | asset-backed record |
| Mini-board | no documented JSON clipboard envelope | embedded_board module |
| Connector | no documented JSON clipboard envelope | connectors |
| Strokes | native drawing / existing export | stroke sidecar; not covered by safe generator |

Only registered native visual module IDs are accepted by the external JSON clipboard parser. No batch JSON or arbitrary module execution. Paste a single object on the board, not inside a text field. For editor Source use the state alone, without the envelope. Rich content detection is heuristic; use the appropriate editor if paste is interpreted differently.

## Visual clipboard envelope

```json
{"schema":"notlight.object","version":1,"module_id":"notlight.function_graph","state":{"expression":"y=sin(x)","x_min":-6.3,"x_max":6.3,"y_min":-1.5,"y_max":1.5,"color":"237f52ff","grid":true,"show_formula":true}}
```

### Function graph — `notlight.function_graph`

All state keys are shown above. Expression max 384 characters, one line, explicit `y=` or `f(x)=` (also g/h), independent variable x. Bounds finite within ±1000000; each span at least 0.0001. Defaults x −6..6, y −4..4, color 237f52ff, grid and show_formula true. Use explicit multiplication, radians, `^` for powers. Examples: `y=x^2`, `y=exp(-0.15*x)*sin(3*x)`, `y=ln(x)/ln(2)`. Evaluator supports sin/cos/tan/cot/sec/csc, asin/acos/atan/acot, sqrt, exp, abs, sign, ln/lg/log, min/max, factorial/binomial; parser acceptance of every spelling/arity is not guaranteed. Prefer tested syntax. AST budget 128, 512 samples. No arbitrary scripts, implicit curves or parametric 3D. Avoid singularities and misleading clipping.

### Vector shape — `notlight.vector_shape`

```json
{"kind":"rounded","fill":"dcebe0ff","stroke":"237f52ff","filled":true,"width":3,"opacity":1,"sides":6,"radius":0.15,"label":"Example","reverse_x":false,"reverse_y":false,"line_span_x":1,"line_span_y":1}
```

Kinds: rectangle, square, rounded, ellipse, circle, triangle, diamond, polygon, star, line, arrow. Width 0.5–40; opacity 0.05–1; sides 3–32; radius 0–0.5; label max 240 characters. Line/arrow spans 0–1, relative to bounding rectangle; default diagonal rises right. `line_span_y:0` horizontal; `line_span_x:0` vertical; reverse_x/reverse_y flip axes. Set filled false for lines. Use square bounds for circle/square. For mathematical constructions prefer geometry, not separate vector lines.

## Native geometry — `notlight.geometry`


Module ID `notlight.geometry`, state schema version 1. Its data is a self-contained construction, not a rendered image. Use only if the installed version supports it. Example instance state:

```json
{"version":1,"grid":true,"points":{"A":[0,0],"B":[2,4],"C":[6,0],"M":{"kind":"midpoint","refs":["A","C"]}},"elements":[{"kind":"polygon","refs":["A","B","C"],"fill":"237f5220"},{"kind":"segment","refs":["B","M"],"color":"527b9eff"},{"kind":"angle","refs":["B","A","C"],"measure":true}]}
```

Coordinates are Cartesian, positive Y up; finite values within ±100000. At most 64 points and 96 elements, identifiers 1–16 ASCII letters/digits/underscore. Point definitions are `[x,y]` or `{"kind":...,"refs":[...]}`. `midpoint` takes two endpoints; `projection` takes point, line start, line end; `intersection` takes two points on each infinite line; `bisector` takes side endpoint, vertex, other side endpoint and returns the internal bisector foot on the opposite side. Unresolved or cyclic points and dependent primitives are not rendered. Use valid independent coordinates and avoid degeneracy.

Element `refs` order: segment/line/ray `[A,B]`; polygon `[A,B,C,...]` (ordered boundary); circle `[center,radiusPoint]`; arc/sector `[center,start,end]` (minor signed arc with radius from start); angle `[arm1,vertex,arm2]` (minor angle). Optional fields: `color`, `fill` (RGBA hex), `width` (0.5–8), `dashed`, `measure` (segment length or angle), `right` (use a square marker at a right angle), `right_only` (v40_94: show the angle annotation only while the angle is within approximately 0.57° of 90°; explicit false retains an ordinary arc), `marks` (0–3 segment equality ticks or angle arcs), `parallel` (0–3 chevrons), `label` (up to 40 chars). Styles are not mathematical constraints. Legacy unmeasured `right:true` angle markers without a label (or labeled 90°) are treated as conditional perpendicularity markers. For a live angle use `measure:true`; for an ordinary unlabeled arc specify `right_only:false`. Use `segment` from a vertex to a computed midpoint/projection/bisector foot for medians/heights/bisectors.

To embed the same construction in a rich table cell or document source, encode compact UTF-8 JSON as lowercase hex: `![geometry](notlight://geometry/<hex>)`. The maximum hex length is 16000; rich source remains limited to 24000 characters and eight distinct geometries per layout. Graph tokens remain `![graph](notlight://graph/<hex>)`. Use a separate line in documents. Embedded visuals are independent editable copies, not live links. Only the enclosing table/document module is in the top-level dependency list unless there is also a standalone geometry object.

The portable dependency list is canonical for the **top-level** document only: sort and deduplicate its direct `module_objects` IDs and schema versions; validate nested documents separately. This includes native modules, but does not include primitive embeds inside rich source. The validation code above deliberately does not union nested dependencies.

## Native chart — `notlight.chart` (v40_87 / NotLight 0.3.0)

Chart is a built-in data visualization, not a Function Graph or a raster image. State schema version 1. Example state, suitable for a module record or the `state` field of the `notlight.object` clipboard envelope:

```json
{"version":1,"kind":"bar","title":"Experiment results","x_label":"Group","y_label":"Time (ms)","labels":["A","B","C"],"series":[{"name":"Before","color":"237f52ff","values":[24,42,36]},{"name":"After","color":"527b9eff","values":[18,31,20]}],"grid":true,"legend":true,"values":true,"bins":8}
```

- `kind`: `bar`, `horizontal`, `line`, `area`, `pie`, `donut`, `scatter`, `radar`, `stack`, `histogram`, `box`, `heatmap`.
- `labels`: 1–120 strings, max 64 characters each. All series must have exactly the same number of numeric `values`. 1–8 series. Numbers must be finite, absolute value at most 1e12; no nulls or NaN. `name`: max 64 characters. `color`: RGBA hex. `title`: max 120 characters, `x_label`/`y_label`: max 64. `grid`, `legend`, `values`: booleans. `bins`: integer 2–30, defaults to 8. `slice_colors`: optional list of up to 8 category colors in RGBA hex; default palette green, blue, gold, mauve, teal, terracotta, lavender, olive. The chart editor normalizes missing colors to defaults.
- Bar, horizontal bar, line, area and stack allow signed values. Line/area use equally spaced ordered categories; scatter interprets labels as actual finite decimal X coordinates, with each series supplying Y. Stacked columns accumulate positive and negative values separately. Area fill is relative to zero. Pie/doughnut show only the first series; require 1–8 categories, nonnegative values and positive total; doughnut center displays the total. Radar requires at least three categories, nonnegative values and a positive maximum, with a shared zero-based scale.
- Histogram uses raw observations from the first series (labels are observation IDs). Bins are equal-width from min to max, with the maximum included in the last bin; a constant sample gets a small nonzero range. Box plot: one sample per series, quartiles by linear interpolation at p*(n−1), whiskers min–max (not Tukey outliers). Heatmap rows are series, columns are categories; color encodes the overall min–max range. These are native statistical charts; do not generate fake binned histogram counts as raw observations.
- `values` displays labels in supported chart types; dense layouts may suppress labels. Radar, stacked and box plots do not use this toggle. Heatmap, histogram and box plots use their own labels instead of the series legend. Pie/donut use category legends and category colors. Keep titles short; use concise labels and reasonable board dimensions (default 560×400; 620×390 also works).
- The editor supports direct cell editing, adding/removing the final row/series, CSV/TSV/Markdown table import, live preview, visual settings and editable JSON source. Imported data must include a header row and a first category/X column. Numeric decimal points or commas in TSV/semicolon-separated data are accepted; use a dot for scatter X labels. No multiline CSV cells. Data imports are local and do not execute code.

Paste a native chart directly onto the board (including a mini-board) as JSON:

```json
{"schema":"notlight.object","version":1,"module_id":"notlight.chart","state":{"version":1,"kind":"scatter","title":"Measurements","labels":["1","2.5","4","7"],"series":[{"name":"Y","color":"237f52ff","values":[2,4.7,8.2,13.8]}],"grid":true,"legend":true,"values":false,"bins":8}}
```

For a rich table cell or document source, encode the chart state (not the clipboard envelope) as compact UTF-8 lowercase hex: `![chart](notlight://chart/<hex>)`. At most 16000 hex characters; total rich source max 24000 characters, at most eight distinct chart definitions per layout. Large standalone charts may exceed the embed limit; reduce data or use standalone JSON. Chart embeds are independent copies. A standalone `notlight.chart` record appears in the canonical top-level dependency list; chart tokens in rich source and chart records in nested boards do not add dependencies to their enclosing top-level document. Existing container/board schema versions are unchanged. Older Desktop builds and Web Viewer implementations without chart support must display a safe unsupported-object fallback rather than pretending to render a chart.

## Rich content

Module IDs `notlight.rich-table`, `notlight.rich-document`. State: version 1, source string, column_widths and row_heights arrays. Source max 24000 characters, 64 rows including header, 16 columns, 512 cells per table. Use empty dimensions for documents; explicit positive widths/heights for tables. Markdown headings, prose, emphasis, code, pipe tables, inline `$...$` and display `$$...$$` math. Use a separate line for embedded visuals in documents. Layout budgets: 48 distinct math records, 24 images, 8 graphs, 8 geometries and 8 charts. Asset image token `![alt](notlight://asset/ASSET_ID)` requires an actual library asset; include ID in module asset_ids and package closure. No arbitrary remote URLs as native media.

```python
import json
def token(kind, state):
    assert kind in ('graph','geometry','chart')
    h=json.dumps(state,ensure_ascii=False,separators=(',',':'),allow_nan=False).encode('utf-8').hex()
    assert len(h)<= (4096 if kind=='graph' else 16000)
    return f'![{kind}](notlight://{kind}/{h})'
```

## Package records

Each record below requires a matching core entity with string ID, type, position, size, rotation, z_order, flags. Colors use RRGGBBAA without #. Board coordinates are distinct from geometry Cartesian coordinates. Examples are extracted from the successfully opened Waves and Sound board, not standalone clipboard payloads. Replace IDs with real references.

### text_blocks

```json
{
  "entity_id": "1",
  "text": "Хвилі та звук",
  "font_size": 64.0,
  "font_family": "Noto Sans",
  "alignment": 0,
  "style_id": 0,
  "layout_mode": 1,
  "background_color": "00000000",
  "text_color": "237f52ff",
  "base_style_flags": 1,
  "style_runs": [],
  "paragraphs": []
}
```

### images

```json
{
  "entity_id": "4",
  "asset_id": "18339f10-5b87-4820-8075-33d956bb233b",
  "instance_title": "Будова поперечної хвилі",
  "pixel_width": 800,
  "pixel_height": 450
}
```

### videos

```json
{
  "entity_id": "16",
  "asset_id": "a45fb507-246c-4a68-b42a-5f292b072f1a",
  "instance_title": "Рух поперечної хвилі",
  "pixel_width": 800,
  "pixel_height": 450,
  "duration_msec": "4000",
  "playback_flags": 2
}
```

### audios

```json
{
  "entity_id": "12",
  "asset_id": "21c561e9-677f-4bb8-84f3-3ba85d6ba8b6",
  "instance_title": "220 Гц → 440 Гц",
  "duration_msec": "4000",
  "playback_flags": 0
}
```

### pdf_blocks

```json
{
  "entity_id": "28",
  "asset_id": "5006d482-b768-442d-8a0d-7dd772287866",
  "instance_title": "Лабораторія хвиль",
  "page_index": 0,
  "page_count": 1,
  "page_width": 595,
  "page_height": 842
}
```

### formulas

```json
{
  "entity_id": "8",
  "source_latex": "y=A\\sin(kx-\\omega t)",
  "display_mode": 1,
  "font_scale": 2.2,
  "foreground": "237f52ff"
}
```

### note_portals

```json
{
  "entity_id": "37",
  "asset_id": "7e6d55cd-68a7-48b3-99d5-95d532e4d18b",
  "view_mode": 0,
  "scroll_offset": 0.0,
  "workspace_tabs": [],
  "workspace_active_index": 0
}
```

### connectors

```json
{
  "entity_id": "33",
  "source_entity_id": "30",
  "target_entity_id": "31",
  "source_anchor": 2,
  "target_anchor": 0,
  "router_points": [],
  "color": "237f52ff",
  "width": 3.0,
  "direction": 1
}
```

### Module records


#### notlight.vector_shape

```json
{
  "entity_id": "30",
  "module_id": "notlight.vector_shape",
  "state_schema_version": 1,
  "instance_state": {
    "kind": "rounded",
    "fill": "e8f2e9ff",
    "stroke": "237f52ff",
    "filled": true,
    "width": 2.5,
    "opacity": 1.0,
    "sides": 6,
    "radius": 0.15,
    "label": "Джерело коливань",
    "reverse_x": false,
    "reverse_y": false,
    "line_span_x": 1.0,
    "line_span_y": 1.0
  },
  "instance_title": "Джерело коливань",
  "asset_ids": []
}
```

#### notlight.function_graph

```json
{
  "entity_id": "7",
  "module_id": "notlight.function_graph",
  "state_schema_version": 1,
  "instance_state": {
    "expression": "y=sin(x)",
    "x_min": -6.4,
    "x_max": 6.4,
    "y_min": -1.5,
    "y_max": 1.5,
    "color": "237f52ff",
    "grid": true,
    "show_formula": true
  },
  "instance_title": "Синусоїда",
  "asset_ids": []
}
```

#### notlight.rich-table

```json
{
  "entity_id": "10",
  "module_id": "notlight.rich-table",
  "state_schema_version": 1,
  "instance_state": {
    "version": 1,
    "source": "| Quantity | Value |\n| --- | --- |\n| Frequency | 440 Hz |",
    "column_widths": [
      250,
      250
    ],
    "row_heights": [
      60,
      80
    ]
  },
  "instance_title": "Фізичні величини",
  "asset_ids": []
}
```

#### notlight.rich-document

```json
{
  "entity_id": "19",
  "module_id": "notlight.rich-document",
  "state_schema_version": 1,
  "instance_state": {
    "version": 1,
    "source": "# Frequency\n\nFrequency is measured in hertz.",
    "column_widths": [],
    "row_heights": []
  },
  "instance_title": "Частота та графік",
  "asset_ids": []
}
```

#### notlight.geometry

```json
{
  "entity_id": "21",
  "module_id": "notlight.geometry",
  "state_schema_version": 1,
  "instance_state": {
    "version": 1,
    "grid": true,
    "points": {
      "I": [
        -3,
        3
      ],
      "O": [
        0,
        0
      ],
      "R": [
        3,
        3
      ],
      "N": [
        0,
        4
      ],
      "L": [
        -4,
        0
      ],
      "D": [
        4,
        0
      ]
    },
    "elements": [
      {
        "kind": "segment",
        "refs": [
          "L",
          "D"
        ],
        "width": 3
      },
      {
        "kind": "segment",
        "refs": [
          "I",
          "O"
        ],
        "color": "527b9eff"
      },
      {
        "kind": "segment",
        "refs": [
          "O",
          "R"
        ],
        "color": "b48b2fff"
      },
      {
        "kind": "segment",
        "refs": [
          "O",
          "N"
        ],
        "dashed": true
      },
      {
        "kind": "angle",
        "refs": [
          "I",
          "O",
          "N"
        ],
        "measure": true,
        "color": "527b9eff"
      },
      {
        "kind": "angle",
        "refs": [
          "N",
          "O",
          "R"
        ],
        "measure": true,
        "color": "b48b2fff"
      }
    ]
  },
  "instance_title": "Падіння та відбиття",
  "asset_ids": []
}
```

#### notlight.embedded_board

```json
{
  "entity_id": "40",
  "module_id": "notlight.embedded_board",
  "state_schema_version": 1,
  "instance_state": {
    "document": "REPLACE with full nested schema-13 document",
    "strokes": [],
    "preview": "REPLACE with array of base64 PNG chunks",
    "resize_mode": "fit",
    "preview_size": [
      640,
      420
    ]
  },
  "instance_title": "Відлуння · задача",
  "asset_ids": []
}
```

## Media and notes

Asset kind values observed: image 0 (PNG), video 1 (MP4), audio 2 (WAV), PDF 3, Markdown note 7. Video/audio playback_flags: bit 0 loop, bit 1 muted. Duration in milliseconds as decimal string. PDF page_index is zero-based. Note portal points to a separate Markdown asset, not a rich document. Example note metadata: `{"notlight_note":{"schema_version":2,"explicit_links":[],"link_aliases":[]}}`. Never invent asset IDs without including matching bytes/records. See companion guide for packaging. Import may omit resources at user request.

## Internal / unsupported authoring

Stroke records contain entity_id, style_id, color, width, spray_spread, original_width, original_height, point_offset, point_count; points live in a separate binary arena. Do not invent its encoding. Legacy shapes/frames arrays are retained in the document schema; use vector_shape instead and leave legacy arrays empty. External modules need their own verified contract. For timeline see the board-generation guide; for stereometry see the v40_90 section below.

## Source map and checks

- `scripts/visual/visual_objects.gd`: visual defaults, normalization, clipboard and graph token.
- `scripts/visual/geometry_model.gd`: construction rules and geometry token.
- `scripts/visual/function_graph.gd`: bounded evaluator.
- `scripts/rich/rich_content.gd`, `rich_markup.gd`, `rich_content_layout.gd`, `rich_clipboard.gd`: rich syntax, limits, paste.
- `scripts/core/*_store.gd`, `board_document_schema.gd`: canonical records.
- `scripts/portable/notlight_portable_package_service.gd`: import and resources.
- `tools/validate_portable_board.py`: offline preflight, not a runtime render test.

Validate references, numeric ranges, geometry dependencies (no cycles or degenerate lines), actual mathematical values, token lengths and resource closure. Never claim runtime success without opening in NotLight.

## Native timeline (`notlight.timeline`, v40_88)

Module state schema 1; clipboard object envelope `{"schema":"notlight.object","version":1,"module_id":"notlight.timeline","state":{...}}`. The native object is not a custom module dependency; portable manifest canonical dependencies still include it when present at the top level, and must not include visual kinds merely nested inside its state. `asset_ids` must be empty. No changes to the portable container or board document schema.

Example state (JSON):

```json
{
  "version": 1,
  "title": "A learning sequence",
  "orientation": "horizontal",
  "mode": "scroll",
  "spacing": "chronological",
  "tracks": ["Theory", "Practice"],
  "card_width": 300,
  "card_height": 180,
  "gap": 28,
  "time_scale": 1,
  "visible_cards": 3,
  "viewport_length": 920,
  "viewport_cross": 560,
  "axis_color": "719c80ff",
  "show_dates": true,
  "show_periods": true,
  "show_tracks": true,
  "events": [
    {"time": 0, "end": 0, "date": "Day 1", "title": "Recall", "body": "Attempt a question without hints.", "track": 0, "color": "237f52ff", "blocks": []},
    {"time": 2, "end": 5, "date": "Days 3–6", "title": "Practice", "body": "Try a worked example and a new problem.", "track": 1, "color": "527b9eff", "blocks": [{"kind":"rich-table","source":"| Stage | Task |\n| --- | --- |\n| 1 | Solve |\n| 2 | Explain |"}]}
  ]
}
```

- `orientation`: `horizontal` or `vertical`; `mode`: `scroll` (fixed outer extent, default 920 × 560 along/across axis) or `fit` (extent computed from entire layout). `spacing`: `even` preserves array order and equal index steps, `chronological` stable-sorts ascending numeric time and positions by elapsed time. The human-readable `date` string is never parsed for time. Use consistent numeric units (days, years, lesson indexes, seconds), including BCE negative values where useful. `end` defaults to `time`, must be >= time; nonzero duration is a colored period bar. Even-mode period length is schematic, not a quantitatively accurate time axis.
- Up to 64 events, six named tracks, three blocks per event. Time/end finite within ±1e9. Track zero-based. Date ≤72 chars, title ≤100, description ≤520, track name ≤48. Timeline title ≤120. Colors are RGBA hex. `card_width` 180–520, `card_height` 130–460 (minimum, auto-enlarged uniformly to accommodate descriptions and blocks), `gap` 12–100, `time_scale` .25–4, `visible_cards` 1–6, `viewport_length` 320–2600, `viewport_cross` 240–1800. Default values as in example except card width defaults 260.
- Event `blocks` kinds: `text` (`text`, max 240 chars); `graph`, `geometry`, `chart`, `shape` (`state` is the same normalized state as standalone native object, without envelope); `rich-document`, `rich-table` (`source` Markdown, ≤1600 chars, no `notlight://` tokens or asset references). No arbitrary code, recursive timeline, embedded board, audio/video/PDF/image assets in an event. Rich block rendering does not start the async formula service; use Unicode/plain text for crucial math in event blocks, or a standalone Formula object. Place multimedia and full mini-boards beside timeline events as separate board objects.
- Total normalized state ≤120000 UTF-8 bytes; rich embedding additionally limited to 16000 lowercase hex characters (8 KB UTF-8), and existing 24000-character rich-source limit. Token: `![timeline](notlight://timeline/<compact UTF-8 JSON encoded as lowercase hex>)`. Rich embedding is rendered as all-events fit overview, not an interactive scroll surface. Very long embedded timelines become small; prefer standalone timeline. Clipboard JSON is suitable for large native timelines. Native module state is normalized by `NotLightVisualObjects` on import.
- Desktop `scroll`: select and use previous/next context arrows or Shift+wheel over the selected card. Offset is local/transient, not serialized. Renderer shows full cards only; scrolling snaps to event anchors. The editor preview provides a slider. `fit`: when switching mode or changing layout, editor Apply resizes entity via undoable `NotLightRichEditCommand`. For generated fit objects set entity size to `NotLightTimelineModel.extent(state)`; consult `scripts/visual/timeline_model.gd` for exact row packing. For scroll choose `(viewport_length,viewport_cross)` horizontally or swapped vertically. Other entities retain their position; leave room for expanded timelines.
- Layout: common event height grows with descriptions and number of visual blocks. Main/cross axes swap with orientation. Greedy independent rows per track keep card/period extents disjoint; events at the same time retain order but get different rows. Chronological event start `((time-min_time)/max(1e-6,max_end-min_time))*length`, where `length=(main+gap)*max(1,event_count-1)*time_scale`. Even start `index*(main+gap)`. Viewport shows full cards only. Read implementation for exact cross padding and sizing. Rendering cached on camera motion by `NotLightTimelineRetainedCard`.

The selected-object context toolbar also offers an undoable Fit/Scroll switch. This keeps the original fixed viewport dimensions in state when switching back. Fit/Scroll does not reflow unrelated board entities.


### v40_89 — rich layout and timeline rendering
Table column_widths are logical PIXELS, not fractions or percentages: e.g. `[420, 260]` or `[0, 0]` for auto. Row heights are logical pixels, `0` for auto. Legacy complete positive vectors summing to one are repaired against the 604-unit default inner width; do not generate them. For tables with embedded charts/timelines, give the visual column at least 420 logical pixels and allocate enough vertical room for its aspect ratio. Avoid miniature text and verify actual card aspect ratios, not just outer bounding boxes. Timeline event headings can wrap; nested rich/graph/geometry blocks are prepared and retained per canvas. No schema change.


## Native stereometry — `notlight.native.stereometry` (v40_90 / NotLight 0.3.0)

Standalone visual module, state schema version 1. Paste a **single** `notlight.object` JSON envelope on a main or embedded board, not inside a text field. For a portable board, use the same state in the usual module record. No new board schema version is needed. A separate set of working-format authored fixtures is under `examples/stereometry_objects/`.

```json
{"schema":"notlight.object","version":1,"module_id":"notlight.native.stereometry","state":{"version":1,"title":"Spatial vector","points":{"A":[0,0,0],"B":[3,4,0]},"elements":[{"kind":"segment","refs":["A","B"],"arrow":true,"measure":true,"color":"259f83ff"}],"yaw":35,"pitch":25,"perspective":false,"labels":true,"faces":true,"axes":true,"hidden_edges":true,"hidden_labels":[]}}
```

- Coordinates are XYZ, Z up; finite within ±100000. At most 384 named points, 640 elements and 4096 total reference entries. IDs contain 1–16 ASCII letters, digits or underscore. Use independently named bodies; no executable code or resources.
- `segment`: two distinct point IDs; optional `arrow`, `dashed`, `measure` (Euclidean length), `label` (80 characters), `color` (RRGGBBAA). `face`: ordered polygon boundary, 3–64 unique IDs, optional `color` and `fill`; for proper convex hidden-edge classification use outward-oriented winding. `section`: ordered planar polygon, same fields as face, optional `measure` (area, use only for simple planar polygons) and `label`. A section is an overlay, not a Boolean mesh operation.
- `yaw` in degrees wraps to 0–360; `pitch` is clamped to ±89. `perspective`, `labels`, `faces`, `axes`, `hidden_edges` are booleans. `hidden_labels` hides point dots and labels, useful for curved meshes. `title` up to 120 characters. Body templates expand into explicit points and faces; cylinder, cone and sphere are polygonal approximations.
- Editor supports orbit, XYZ coordinate edits, segment/vector creation, and convex closed-mesh section generation from a plane through three named points (optional fourth point selects the body). Generated section vertices are saved explicitly; recompute after moving original vertices. No symbolic geometry engine, dynamic constraints, general CSG or automatic occlusion for intersecting bodies.
- Direct clipboard JSON limit 120000 characters for this module's own copy command. Board-wide clipboard parser has the existing 131072-character ceiling. Default board extent 560×400; use a larger card for multiple bodies. No inline rich table/document or Timeline stereometry token in this iteration. Web Viewer 0.1 RC predates this module and must add its own renderer using the same schema.

## v40_91: native stereometry namespace and clipboard batches

Use `notlight.native.stereometry` only for the built-in stereometry. The old `notlight.stereometry` is reserved for the external experimental module. Optional state properties: `zoom` (0.35–3), `point_names` (vertex ID → display name), `body_names` (first face vertex ID → body display name), `body_types` (first face vertex ID → preset kind), face `mesh` (smooth internal mesh edges suppressed). Body components are connected through face vertex IDs. Existing explicit point/face/section data remains valid after explicit native-ID migration.

Multiple independent native objects can be pasted as `{"schema":"notlight.objects","version":1,"objects":[...]}`, a JSON array, or consecutive complete `notlight.object` JSON objects. Use existing module states for visual objects. A rich document/table entry uses `module_id` `notlight.rich-document` / `notlight.rich-table` and `state` with `version:1`, `source`, `column_widths`, `row_heights`; only self-contained content without local asset references. A formula entry is `{"schema":"notlight.object","version":1,"type":"formula","state":{"source_latex":"x^2=4"}}`. 32 objects, total 1 Mi characters, max 131072 per entry; row layout, two items per row, 32 units apart. Validate all entries before creating the bundle. Do not mix external modules in a batch. See `examples/stereometry_batch/Pyramid_6_objects_UK.json`.

### Static chess position (v40_93)

`module_id: notlight.native.chess`, state schema version 1. State: `{"version":1,"fen":"rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1","orientation":"white","coordinates":true}`. Use complete six-field FEN. Orientation is `white` or `black`; coordinates is boolean. The diagram does not enforce move legality. In v40_94, the context toolbar can flip orientation without opening the editor; runtime piece artwork is twelve PNGs. Use the existing `notlight.object` or `notlight.objects` envelope; see `examples/chess_positions.json`.

### v40_95 chess appearance

No state change. Active textures in `assets/chess/` are the twelve 320 × 320 RGBA PNGs and walnut.webp. The side-to-move caption is board-aligned plain text, no pill; orientation changes only board perspective.
