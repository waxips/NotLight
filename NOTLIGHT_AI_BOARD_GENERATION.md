# NotLight 0.3 — External AI board generation prompt

Target build: v40_87 (extends v40_85). Companion: `NOTLIGHT_AI_OBJECT_FORMATS.md`.

Experimental compatibility profile: container 1, package schema 2, board schema 13. Give this entire file to an AI along with a topic and, preferably, a successfully imported example board. No project source access is required for the subset below. This is not a guarantee of compatibility with other versions.

## Your role and deliverable

Create a meaningful, editable visual workspace, not a screenshot or essay. Return an actual `.notlight-board` binary file if you can execute code; otherwise return a complete executable Python generator. Never invent a download link. Use the user's language and level. For translated boards preserve geometry and mathematics, assign distinct board IDs, and allow for text expansion.

## Design the board

Plan sections, reading order, examples, diagrams, exercises and answers. Use native objects rather than flattening them into images. Choose a coherent palette and ample whitespace. Typical large lesson: 3 columns of 650–750 board units with 60–100 unit gutters, title 60–64 units, headings 32–38, body 24–30. Adapt to content, not a fixed template. Place the camera near the first meaningful section, not the center of a huge empty canvas. Check text length, graph ranges, table dimensions and unintended overlaps. Connectors may intentionally overlap their endpoints. Use mini-boards for focused examples, not merely decoration. Verify every calculation and exercise answer. For exam tasks distinguish supplied facts from assumptions and avoid inventing missing diagrams.

## Compatibility rules

The examples below are extracted from an Algorithm Complexity board reported to import successfully in NotLight 0.3. The resource policy is also checked against the v40_74 source archive importer. The importer accepts `all`, `none`, `custom`; this profile uses only `all`. Never use `inline_only`. Do not invent module IDs or fields. A working reference from the user's installed version takes precedence. The base template and inline validator cover asset-free boards only: no external files, notes, strokes, media, or arbitrary module packages. Other modules need their own verified state schemas. Keep all unused arrays present and empty. Use unique string entity IDs per document and string next_entity_id. Use fresh board metadata IDs and integer Unix seconds. Colors are eight-digit RGBA hex strings without #.

## Complete empty package template

Populate the document arrays and metadata; this is a template, not a finished board.


```json
{
  "schema": "notlight.portable_package",
  "schema_version": 2,
  "container_version": 1,
  "package_type": "board",
  "created_at_unix": 0,
  "producer": {
    "name": "NotLight (externally authored sample)",
    "godot": "4.4.1"
  },
  "board": {
    "metadata": {
      "id": "replace-with-unique-id",
      "name": "Replace with title",
      "created_at_unix": 0,
      "updated_at_unix": 0
    },
    "document": {
      "schema": "notlight.board",
      "schema_version": 13,
      "storage": {
        "transaction_id": "",
        "stroke_payload": ""
      },
      "runtime": {
        "next_entity_id": "1"
      },
      "core": {
        "entities": []
      },
      "view": {
        "camera_position": {
          "x": 1200.0,
          "y": 620.0
        },
        "zoom": 0.58
      },
      "content": {
        "text_blocks": [],
        "images": [],
        "videos": [],
        "audios": [],
        "pdf_blocks": [],
        "formulas": [],
        "module_objects": [],
        "note_portals": [],
        "strokes": [],
        "shapes": [],
        "frames": [],
        "connectors": []
      },
      "feature_data": {
        "object_groups": []
      }
    },
    "module_dependencies": [],
    "stroke_payload_key": "",
    "resource_policy": {
      "mode": "all",
      "include_derived_variants": true,
      "include_notes": true,
      "include_note_embeds": true,
      "note_embed_asset_ids": [],
      "omitted_note_ids": []
    }
  },
  "folders": [],
  "assets": [],
  "payloads": []
}
```

## Entity and content records

Every object requires a core.entities entry and exactly one matching content record. Position and size use x/y objects in board units. Use positive dimensions and finite numbers. IDs are strings. Increment z_order for normal objects; connectors in the reference use zero. Use matching type and content array: text/text_blocks, formula/formulas, module/module_objects, connector/connectors. The following are concrete examples, not IDs to reuse blindly.


```json
{
  "id": "1",
  "type": "text",
  "position": {
    "x": 0.0,
    "y": 0.0
  },
  "size": {
    "x": 2400.0,
    "y": 88.0
  },
  "rotation": 0.0,
  "z_order": 1,
  "flags": 1
}
```

### text_blocks

```json
{
  "entity_id": "1",
  "text": "Algorithm complexity: how work grows",
  "font_size": 64.0,
  "font_family": "Noto Sans",
  "alignment": 0,
  "style_id": 0,
  "layout_mode": 1,
  "background_color": "00000000",
  "text_color": "247b53ff",
  "base_style_flags": 1,
  "style_runs": [],
  "paragraphs": []
}
```

### formulas

```json
{
  "entity_id": "7",
  "source_latex": "T(n)=an+b",
  "display_mode": 1,
  "font_scale": 2.7,
  "foreground": "247b53ff"
}
```

### connectors

```json
{
  "entity_id": "29",
  "source_entity_id": "26",
  "target_entity_id": "27",
  "source_anchor": 2,
  "target_anchor": 0,
  "router_points": [],
  "color": "247b53ff",
  "width": 3.0,
  "direction": 1
}
```

Text: use base_style_flags 1 for the reference's bold heading and 0 for normal text. Transparent background is `00000000`. Formula source is LaTeX without surrounding dollar delimiters. Connectors: source and target must exist in the same document; the example uses bottom-to-top anchors (2 to 0). Compute a bounding box covering endpoints; do not treat connector bounding boxes as ordinary collision rectangles.

## Known module records

Each goes in content.module_objects with a matching core entity of type module. Keep state_schema_version 1. Add only the module IDs directly present in the top-level document to board.module_dependencies. Do not include nested-only modules or rich-content tokens. Recompute the entire list after every edit or before writing the binary. Use the following exact identifiers and state shapes.


### notlight.vector_shape

```json
{
  "entity_id": "26",
  "module_id": "notlight.vector_shape",
  "state_schema_version": 1,
  "instance_state": {
    "kind": "diamond",
    "fill": "e8f2e9ff",
    "stroke": "247b53ff",
    "filled": true,
    "width": 2.5,
    "opacity": 1.0,
    "sides": 6,
    "radius": 0.15,
    "label": "Is the array sorted?",
    "reverse_x": false,
    "reverse_y": false,
    "line_span_x": 1.0,
    "line_span_y": 1.0
  },
  "instance_title": "Is the array sorted?",
  "asset_ids": []
}
```

### notlight.function_graph

```json
{
  "entity_id": "9",
  "module_id": "notlight.function_graph",
  "state_schema_version": 1,
  "instance_state": {
    "expression": "y=x",
    "x_min": 0.0,
    "x_max": 64.0,
    "y_min": 0.0,
    "y_max": 68.0,
    "color": "305d86ff",
    "grid": true,
    "show_formula": true
  },
  "instance_title": "Linear operation count",
  "asset_ids": []
}
```

### notlight.rich-document

```json
{
  "entity_id": "17",
  "module_id": "notlight.rich-document",
  "state_schema_version": 1,
  "instance_state": {
    "version": 1,
    "source": "# Reading the curves\n\nEach row uses its own axis range. Compare the **shape and growth law**, not the absolute height of curves across different panels.\n\nA tight asymptotic bound can be written as $T(n)=\\Theta(g(n))$ when positive constants bound the ratio above and below for sufficiently large n.\n\n$$c_1g(n)\\leq T(n)\\leq c_2g(n)$$\n\nThe curves are idealized operation-count models, not measured execution times.",
    "column_widths": [],
    "row_heights": []
  },
  "instance_title": "Reading the curves",
  "asset_ids": []
}
```

### notlight.rich-table

```json
{
  "entity_id": "16",
  "module_id": "notlight.rich-table",
  "state_schema_version": 1,
  "instance_state": {
    "version": 1,
    "source": "| Quantity | Formula |\n| --- | --- |\n| Area | $a^2$ |",
    "column_widths": [
      250,
      300
    ],
    "row_heights": [
      65,
      100
    ]
  },
  "instance_title": "Growth classes",
  "asset_ids": []
}
```

### notlight.embedded_board

```json
{
  "entity_id": "21",
  "module_id": "notlight.embedded_board",
  "state_schema_version": 1,
  "instance_state": {
    "document": {
      "schema": "notlight.board",
      "schema_version": 13,
      "storage": {
        "transaction_id": "",
        "stroke_payload": ""
      },
      "runtime": {
        "next_entity_id": "1"
      },
      "core": {
        "entities": []
      },
      "view": {
        "camera_position": {
          "x": 1200.0,
          "y": 620.0
        },
        "zoom": 0.58
      },
      "content": {
        "text_blocks": [],
        "images": [],
        "videos": [],
        "audios": [],
        "pdf_blocks": [],
        "formulas": [],
        "module_objects": [],
        "note_portals": [],
        "strokes": [],
        "shapes": [],
        "frames": [],
        "connectors": []
      },
      "feature_data": {
        "object_groups": []
      }
    },
    "strokes": [],
    "preview": [],
    "resize_mode": "fit",
    "preview_size": [
      640,
      420
    ]
  },
  "instance_title": "A · Binary search trace",
  "asset_ids": []
}
```

Vector kinds observed in successful examples: `rounded`, `ellipse`, `diamond`. Graph expressions use parser syntax such as `y=x^2`, `y=2*x+1`, `y=12/x`, `y=ln(x)/ln(2)`. Do not assume arbitrary functions are supported. Avoid singularities in plotted domains. Rich documents use Markdown, `$...$` inline math and `$$...$$` display math. Rich tables use Markdown pipe tables; column_widths count equals columns and row_heights count equals header plus data rows (not the separator). Give graph rows enough height. 

Embedded boards: replace the empty document with a full nested document, with its own IDs. The working example uses `preview` as an array containing a Base64 PNG string, `preview_size` [640,420], and `resize_mode` `fit`. Generate a truthful preview of the actual nested content if possible. Empty preview is an unverified fallback, not a guaranteed supported state; disclose it or omit mini-boards if strict compatibility is required. Never copy an unrelated preview. Nested formula previews may differ from actual formula rendering.

## Native graphs inside tables

Use `![graph](notlight://graph/HEX)` where HEX is the hexadecimal encoding of compact UTF-8 JSON graph state, not a URL or image file. Example Python:

```python
import json
state = dict(expression='y=x^2', x_min=0.0, x_max=10.0,
             y_min=0.0, y_max=100.0, color='305d86ff',
             grid=True, show_formula=False)
token = '![graph](notlight://graph/' + json.dumps(state, separators=(',', ':'), ensure_ascii=False).encode('utf-8').hex() + ')'
```

## Palette

| Accent | Stroke/text | Fill |
|---|---|---|
| Green | 247b53ff | e8f2e9ff |
| Blue | 305d86ff | e6eef7ff |
| Teal | 226e76ff | e0f1f0ff |
| Gold | 926a27ff | fff1caff |
| Purple | 685394ff | eee9f8ff |
| Rose | 9a5068ff | f8e8eeff |

## Packaging and validation

The fixed header is 52 bytes: 8 ASCII bytes NLTPKG01, uint32 LE version 1, uint64 LE manifest byte length, raw 32-byte SHA-256, then UTF-8 JSON. No extra payload bytes in this asset-free profile. Use the following standard-library code with your populated manifest. It validates a conservative subset, not the complete application importer.

```python
import json, struct, hashlib, math, time, uuid
from pathlib import Path

TYPES = {'text_blocks':'text','formulas':'formula',
         'module_objects':'module','connectors':'connector'}
MODULES = {'notlight.vector_shape','notlight.function_graph',
           'notlight.rich-table','notlight.rich-document','notlight.embedded_board','notlight.geometry','notlight.chart'}

def validate_doc(d):
    assert d['schema']=='notlight.board' and d['schema_version']==13
    entities=d['core']['entities']
    ids={e['id']:e for e in entities}
    assert len(ids)==len(entities)
    assert all(isinstance(i,str) and i.isdecimal() for i in ids)
    assert int(d['runtime']['next_entity_id'])>max(map(int,ids),default=0)
    for e in entities:
        for axis in ('x','y'):
            assert math.isfinite(e['position'][axis])
            assert math.isfinite(e['size'][axis]) and e['size'][axis]>0
    seen=set(); deps=set()
    for key,typ in TYPES.items():
        for c in d['content'][key]:
            i=c['entity_id']; assert i in ids and i not in seen
            assert ids[i]['type']==typ; seen.add(i)
            if typ=='connector':
                assert c['source_entity_id'] in ids and c['target_entity_id'] in ids
            if typ=='module':
                mid=c['module_id']; assert mid in MODULES
                assert c['state_schema_version']==1 and c['asset_ids']==[]
                deps.add(mid)
                if mid=='notlight.embedded_board':
                    validate_doc(c['instance_state']['document'])  # validate nested document; do not merge dependencies
    assert seen==set(ids)
    for key,values in d['content'].items():
        if key not in TYPES: assert values==[]
    return deps

def write_board(path,m):
    assert m['schema']=='notlight.portable_package'
    assert m['schema_version']==2 and m['container_version']==1
    assert m['package_type']=='board'
    assert all(m[k]==[] for k in ('assets','folders','payloads'))
    b=m['board']; assert b['resource_policy']['mode']=='all'
    deps=validate_doc(b['document'])
    b['module_dependencies']=[dict(module_id=i,state_schema_versions=[1]) for i in sorted(deps)]
    now=int(time.time()); m['created_at_unix']=now
    b['metadata'].update(id=uuid.uuid4().hex,created_at_unix=now,updated_at_unix=now)
    raw=json.dumps(m,ensure_ascii=False,separators=(',',':'),allow_nan=False).encode('utf-8')
    Path(path).write_bytes(struct.pack('<8sIQ32s',b'NLTPKG01',1,len(raw),hashlib.sha256(raw).digest())+raw)
    data=Path(path).read_bytes()
    magic,version,n,digest=struct.unpack_from('<8sIQ32s',data)
    assert magic==b'NLTPKG01' and version==1 and len(data)==52+n
    assert hashlib.sha256(data[52:]).digest()==digest
    assert json.loads(data[52:])==m
    return path
```

Run without Python optimization so assertions execute. Separately check all table dimensions, graph tokens, module state fields, colors, nested previews, mathematical results and layout. If a reference is supplied, decode it with the same header structure and compare schemas. Do not treat checksums as proof of importability or authenticity. Do not embed executable code or untrusted module packages. Report what was checked, and distinguish structural checks from actual rendering and import tests. Never claim successful NotLight import unless actually tested. If import fails, ask for the exact error and a working exported sample; correct the cause rather than guessing new enum values.

## Native geometry (v40_80 development preview and later only)

Module ID `notlight.geometry`, state schema version 1. Its data is a self-contained construction, not a rendered image. Use only if the installed version supports it. Example instance state:

```json
{"version":1,"grid":true,"points":{"A":[0,0],"B":[2,4],"C":[6,0],"M":{"kind":"midpoint","refs":["A","C"]}},"elements":[{"kind":"polygon","refs":["A","B","C"],"fill":"237f5220"},{"kind":"segment","refs":["B","M"],"color":"527b9eff"},{"kind":"angle","refs":["B","A","C"],"measure":true}]}
```

Coordinates are Cartesian, positive Y up; finite values within ±100000. At most 64 points and 96 elements, identifiers 1–16 ASCII letters/digits/underscore. Point definitions are `[x,y]` or `{"kind":...,"refs":[...]}`. `midpoint` takes two endpoints; `projection` takes point, line start, line end; `intersection` takes two points on each infinite line; `bisector` takes side endpoint, vertex, other side endpoint and returns the internal bisector foot on the opposite side. Unresolved or cyclic points and dependent primitives are not rendered. Use valid independent coordinates and avoid degeneracy.

Element `refs` order: segment/line/ray `[A,B]`; polygon `[A,B,C,...]` (ordered boundary); circle `[center,radiusPoint]`; arc/sector `[center,start,end]` (minor signed arc with radius from start); angle `[arm1,vertex,arm2]` (minor angle). Optional fields: `color`, `fill` (RGBA hex), `width` (0.5–8), `dashed`, `measure` (segment length or angle), `right` (square marker only for a true right angle), `marks` (0–3 segment equality ticks or angle arcs), `parallel` (0–3 chevrons), `label` (up to 40 chars). Styles are not mathematical constraints. Use `segment` from a vertex to a computed midpoint/projection/bisector foot for medians/heights/bisectors.

To embed the same construction in a rich table cell or document source, encode compact UTF-8 JSON as lowercase hex: `![geometry](notlight://geometry/<hex>)`. The maximum hex length is 16000; rich source remains limited to 24000 characters and eight distinct geometries per layout. Graph tokens remain `![graph](notlight://graph/<hex>)`. Use a separate line in documents. Embedded visuals are independent editable copies, not live links. Only the enclosing table/document module is in the top-level dependency list unless there is also a standalone geometry object.

The portable dependency list is canonical for the **top-level** document only: sort and deduplicate its direct `module_objects` IDs and schema versions; validate nested documents separately. This includes native modules, but does not include primitive embeds inside rich source. The validation code above deliberately does not union nested dependencies.

## User task

Create the requested board now. Provide the file or executable generator, a brief description of sections and object types, and any unverified limitations. Prioritize a correct, useful board over maximal object count.

## Single native object clipboard (v40_85)

For adding a single native visual object to an existing board, return plain JSON
with `schema: "notlight.object"`, `version: 1`, `module_id` and `state` (the same
state dictionary as in a board module). The board's Ctrl+V handler accepts only
`notlight.geometry`, `notlight.function_graph`, `notlight.vector_shape` and `notlight.chart`, validates
state and creates a normal undoable object. Do not include executable code, local
paths, asset IDs or module packages. Example:

```json
{"schema":"notlight.object","version":1,"module_id":"notlight.function_graph","state":{"expression":"y=sin(x)","x_min":-6.3,"x_max":6.3,"y_min":-1.5,"y_max":1.5,"color":"237f52ff","grid":true,"show_formula":true}}
```

A single existing `![graph](notlight://graph/<hex>)` or
`![geometry](notlight://geometry/<hex>)` token is also recognized by board paste.
For a rich table use ordinary Markdown table source; for a document use Markdown
with a heading and prose. The existing rich-content heuristics decide whether to
create a table/document. The JSON envelope is only for the three visual modules.

Board import now reviews resources before committing them. Do not assume a user
will accept every payload. On rejection NotLight keeps geometry/text/formulas and
replaces omitted media with text placeholders (including rich image references).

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

## Embedded primary resources (v40_85 extension)

For media boards use the project `tools/validate_portable_board.py`, not the asset-free inline validator. The package header and manifest are identical, followed immediately by raw payload bytes in manifest.payloads order, with no separators or extra headers. For each distinct payload compute SHA-256 of actual bytes, key `blob_<sha>_<extension>`, relative path `blobs/<sha[:2]>/<sha[2:4]>/<sha>.<extension>`. Use lowercase extensions. The descriptor is `{"key":key,"byte_size":len(data),"sha256":sha,"purpose":"asset_blob"}`. Deduplicate identical payload keys. Each asset has a unique ID and the following structure (example from the Waves board; replace every ID/hash/size/path with generated values):

```json
{
  "embedded": true,
  "record": {
    "id": "18339f10-5b87-4820-8075-33d956bb233b",
    "hash_sha256": "a241e07960562f317c93ad060d0ec8d82dc18273e3c74ddf417daff40a4990eb",
    "blob_relpath": "blobs/a2/41/a241e07960562f317c93ad060d0ec8d82dc18273e3c74ddf417daff40a4990eb.png",
    "display_name": "Будова поперечної хвилі",
    "original_filename": "wave.png",
    "extension": "png",
    "kind": 0,
    "byte_size": 17804,
    "folder_id": "",
    "created_at_unix": 1797020987,
    "imported_at_unix": 1797020987,
    "updated_at_unix": 1797020987,
    "metadata": {}
  },
  "blobs": [
    {
      "source_relpath": "blobs/a2/41/a241e07960562f317c93ad060d0ec8d82dc18273e3c74ddf417daff40a4990eb.png",
      "hash_sha256": "a241e07960562f317c93ad060d0ec8d82dc18273e3c74ddf417daff40a4990eb",
      "extension": "png",
      "byte_size": 17804,
      "payload_key": "blob_a241e07960562f317c93ad060d0ec8d82dc18273e3c74ddf417daff40a4990eb_png"
    }
  ]
}
```

Use actual MIME-compatible bytes, correct dimensions/duration/page counts, integer timestamps, empty folder_id and folders for this profile. Resource kinds and content records are in the companion reference. Every referenced asset must exist and every packaged asset must be referenced, including nested boards and module asset_ids. Notes use kind 7 and note metadata from the reference. No external-only assets, derived variants or stroke sidecars in this validated profile. Keep `resource_policy.mode=all`; import review allows users to decline individual resources or all resources. Do not assume acceptance. Write the manifest hash after all changes and append the payloads in descriptor order. Run `python tools/validate_portable_board.py path.notlight-board` before delivery. This is structural preflight only.

### v40_88: native timeline
Use `notlight.timeline` schema 1 for historical sequences, tenses/aspect, learning plans and parallel processes. See the complete state, limits, sizing and embedding contract in `NOTLIGHT_AI_OBJECT_FORMATS.md` (Native timeline). Do not use unsupported timeline asset blocks; place actual audio, video, PDF, notes and embedded boards as sibling board objects. `mode: scroll` has fixed viewport dimensions; `mode: fit` must reserve the full computed entity extent. The top-level canonical dependency list includes `notlight.timeline` when a top-level module uses it; event blocks and rich tokens are not additional manifest module dependencies. `tools/validate_portable_board.py` validates timeline state and nested tokens. The Desktop version stays 0.3.0.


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

## v40_91: multiple clipboard objects

For solutions intended to be inserted into an existing board instead of an exported `.notlight-board`, supply one `notlight.objects` JSON envelope (version 1) with an `objects` array of standalone `notlight.object` records. A raw array or concatenated object records also works. New built-in stereometry uses `notlight.native.stereometry`; the old external ID is never implicitly mapped. Include independent geometry, stereometry, chart, timeline, function graph, vector shapes, self-contained rich documents/tables and formulas (`type: formula`, `state.source_latex`) as applicable. Existing board and embedded board receive separate objects laid out two per row in one undoable operation. See `NOTLIGHT_AI_OBJECT_FORMATS.md` and the six-object sample. Do not generate a whole board if the user requests clipboard objects only.
