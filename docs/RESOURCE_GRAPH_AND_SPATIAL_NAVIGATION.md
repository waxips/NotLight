# NotLight 0.2 — Resource Graph и общий spatial navigation

## 1. Архитектурный инвариант

Resource Graph — отдельное представление общей Asset Library. Он не создаёт
вторые копии ресурсов и не использует Board connectors.

```text
AssetCatalog logical Resource ID
        │
        ├── Library/Grid
        ├── Spatial Resource Library
        ├── Board projection
        ├── Notes/embeds
        └── Resource Graph node
```

Связь Resource Graph хранится как пара logical Resource IDs. CAS SHA-256 остаётся
идентичностью содержимого blob и не используется как идентичность узла графа.
Заметки входят в Resource Graph наравне с другими AssetKinds, но их обычные
wiki/explicit Note relations остаются отдельной семантикой Notes Graph.

Board connector — визуальная сущность конкретной доски и намеренно не попадает
в Resource Graph автоматически.

## 2. Semantic relations и spatial layout разделены

Durable состояние Resource Graph хранится в двух независимых документах внутри
корня Asset Library:

```text
resource_relations.json      # semantic resource↔resource edges
resource_graph_layout.json   # positions by logical Resource ID
```

Это разделение важно и концептуально, и для latency: перетаскивание одного узла
не переписывает потенциально большой файл semantic relations.

При удалении Resource `AssetLibraryService` reconciles оба store. Dangling edges
и сохранённая позиция удалённого Resource исчезают автоматически.

## 3. DOD / rendering budget

Resource Graph переиспользует dense graph primitive Notes Graph вместо создания
`Control` на каждый Resource.

Общие safety budgets находятся в `DenseGraphLimits`:

- максимум 20 000 materialized graph nodes;
- максимум 120 000 materialized graph edges.

Модель использует packed index-addressed arrays, `resource_id → dense int index`
и spatial buckets. Canvas отдельно ограничивает количество объектов, реально
обрабатываемых/рисуемых в viewport.

Domain store может содержать больше relations, чем одна visual projection. View
обрезает snapshot на своей performance boundary и показывает LOD/truncation,
вместо того чтобы менять domain identity.

## 4. Общий CursorSpatialNavigation

`CursorSpatialNavigation` — motor primitive, общий для:

- Spatial Resource Library — vertical axis only;
- Notes Graph — full 2D;
- Resource Graph — full 2D.

Primitive отвечает только за:

```text
pointer offset
→ deadzone
→ response curve
→ velocity
```

Surface сама решает, куда применить displacement: ScrollContainer или graph
camera. Поэтому input semantics не дублируются между представлениями.

Скоростной gain общий и пока сохраняется под backwards-compatible settings key
`spatial_library_scroll_speed`. Включённость режима — локальное состояние
конкретной поверхности.

## 5. Freeze / обычное pan управление

Cursor navigation можно на ходу включать и выключать.

- Spatial Library: при выключении прекращается cursor auto-scroll, но выбор и
  открытие Resource продолжают работать.
- Notes/Resource Graph: при выключении cursor navigation остаётся обычное
  middle/right-button panning и wheel navigation.

Toggle доступен через conventional UI и contextual Pie/AppAction. Для graph
canvas также существует быстрый `C`.

## 6. Resource Graph interactions v1

- LMB — выбрать Resource;
- double LMB — открыть/preview;
- Shift + LMB drag from node to node — создать Resource relation;
- Ctrl/Command + RMB по explicit edge — удалить Resource relation;
- drag node — изменить spatial layout и сохранить position;
- MMB/RMB drag — обычный pan;
- wheel — существующая graph zoom/navigation семантика;
- `F` — fit graph;
- `C` — toggle cursor navigation;
- `Space` / `Ctrl+Space` — contextual Pie.

Resource Graph Pie использует тот же Action system, что Library/Board/Spatial.
Resource-specific operations (`Preview`, `Copy SHA`, `Copy Markdown reference`)
не реализованы повторно внутри graph UI.

## 7. Clipboard/resource references

Runtime clipboard access централизован в `ClipboardService`. UI/domain adapters
больше не обращаются к `DisplayServer.clipboard_*` напрямую.

Markdown reference format централизован в `ResourceReferenceFormatter` и
переиспользует `NoteResourceEmbed.syntax_for_hash(...)`, поэтому Pie и обычная
Library не расходятся по синтаксису resource embed.

Это является подготовкой к будущему radial clipboard/history: новый selector
должен поставлять payload в существующий paste pipeline, а не создавать вторую
систему вставки.

## 8. Input ownership

Resource Graph — modal spatial surface. Preview/Notes, открытые поверх него,
временно suspend graph input. При закрытии верхнего слоя ownership возвращается
только реально верхней поверхности.

На Board underlying board input не включается, пока открыт хотя бы один из:
Resource Preview, Notes workspace, Spatial Library или Resource Graph.

## 9. Следующие архитектурные шаги

Первая версия намеренно не пытается объединить Resource Graph relations с Notes
relations. Следующий общий слой лучше строить как typed relation query/projection,
а не как смешение storages.

Также AppActionRouter пока остаётся центральным typed dispatcher, который знает
HubScreen/BoardScreen. По мере появления Feed/Resource Graph actions/modules
следующий безопасный refactor — InteractionProvider/action-handler registry,
где Pie/gesture/command palette работают только с registry и context snapshot.
