# NotLight 0.2 — жестовая система и Spatial Resource Library

## 1. Общая идея управления

NotLight разделяет **контекст**, **действие**, **способ ввода** и **визуальный отклик**.
Одно действие не принадлежит конкретной кнопке или Pie: его можно вызвать из обычного UI, shortcut, Pie, жеста или в будущем из модуля.

Базовая цепочка:

```text
Input → InteractionContext → AppAction → domain API → Feedback
```

Pie поэтому является не второй бизнес-логикой приложения, а моторным интерфейсом к общим действиям.

## 2. Вызов Pie

- `Space` — быстрый вызов Pie там, где обычный пробел не нужен для ввода текста.
- `Ctrl + Space` — явный глобальный вызов Pie, в том числе из текстовых контекстов, если текущий modal-контекст это допускает.
- короткий `Space` может оставить Pie открытым;
- удержание + направление + отпускание работает как marking/gesture interaction.

В настройках можно выбирать:

- точное попадание в ячейки;
- жестовый выбор по направлению;
- открытие около курсора;
- постоянное открытие из центра viewport;
- стилистическую обводку Pie;
- уровень feedback/juice.

Root Pie использует устойчивые восемь направлений. Семантически наиболее стабильное правило сейчас: верхнее направление предназначено для `Create/Add`, если создание доступно в данном контексте.

## 3. Sub-pie / half-pie

Sub-pie — продолжение выбранного root-сектора, а не отдельное всплывающее меню.

Основные правила:

- максимум один уровень вложенности;
- smart placement старается полностью удержать submenu внутри viewport;
- вынесенное submenu сохраняет ownership жеста при переходе через промежуток от root;
- submenu не закрывается просто из-за ухода курсора с геометрии root;
- смена семейства происходит только при явном выборе другого root-сектора;
- в gesture-ray режиме длинный flick не требует точного попадания в визуальную ячейку.

## 4. Data-driven язык Pie

Расположение и состав Pie вынесены из UI-кода:

```text
config/pie/actions.json
config/pie/contexts.json
```

`actions.json` задаёт метаданные команд, children, порядок sub-pie и правила доступности.
`contexts.json` задаёт root slots конкретных поверхностей приложения.

Видимые подписи не хранятся в конфиге напрямую. Используется `label_key`, а русский текст живёт в централизованной локализации.

Исполнение команды остаётся в typed `AppActionRouter`: конфигурация может менять язык управления, но не получает доступ к доменной логике.

## 5. InteractionContext

Pie получает snapshot текущего места работы, например:

- Hub / Boards;
- обычная Resource Library;
- Module Library;
- Board;
- Settings;
- Resource Preview;
- Notes;
- Spatial Resource Library.

Контекст может содержать выбранный Resource, Note, Module, Board selection, координату мира доски и capabilities текущего представления.

Команда показывается только если она действительно имеет смысл. Например, Note не предлагает `Copy SHA-256` только потому, что у внутреннего storage может существовать технический hash.

## 6. Spatial Resource Library

Spatial Resource Library — **другое представление той же Asset Library**, а не отдельная библиотека данных.

Обычная библиотека остаётся точным conventional UI. Spatial View экспериментирует с моторной навигацией:

- крупные resource cells;
- hover сразу переводит пространственный focus на ресурс;
- LMB можно зажать в поле ресурсов, навести движение и отпустить для открытия;
- вертикальное положение мыши управляет автоматическим scroll;
- фильтры и параметры находятся в компактной левой зоне;
- само поле ресурсов не имеет отдельной верхней панели и продолжается от верхнего края до нижнего.

После закрытия открытого ресурса Spatial View сохраняет предыдущий focus и положение прокрутки.

## 7. Input ownership

Открытый ресурс всегда важнее пространства за ним.

Цепочка может выглядеть так:

```text
Spatial Library
    ↓
Note Workspace
    ↓
Resource Preview внутри заметки
```

Каждый следующий слой временно забирает input ownership у предыдущего. Spatial Library в suspended-state прекращает:

- собственный `_input`;
- auto-scroll;
- hover/cell input;
- ScrollContainer input;
- navigator/slider input.

После закрытия верхнего modal-слоя управление возвращается только тому слою, который реально снова стал верхним.

## 8. Spatial → Board

Если Spatial Library открыта с Board, NotLight запоминает **world center камеры в момент входа**.

Контекстное действие `Добавить на доску` использует существующий board placement pipeline и помещает ресурс в этот anchor:

- Image;
- PDF;
- Video;
- Audio;
- Note как Note Portal.

Spatial View не имеет отдельной копии логики создания board entities.

## 9. Безопасные действия Spatial View

В Spatial-контексте доступны только операции, подходящие моторному интерфейсу, например:

- открыть/preview;
- переименовать;
- Copy SHA для ресурсов, где это семантически уместно;
- добавить на текущую Board, если Spatial открыт из неё;
- фильтровать пространство;
- изменить скорость gesture-scroll;
- закрыть пространство.

**Удаление намеренно не является жестовой командой Spatial Library.** Деструктивные редкие операции остаются в conventional UI.

## 10. Gesture value — первый параметрический жест

`Скорость жестового скролла` имеет один источник истины в `AppSettingsStore`.

Её можно менять двумя способами:

```text
обычный HSlider ─┐
                 ├→ AppSettingsStore → Spatial scrolling
GestureValue UI ─┘
```

Pie-команда открывает fullscreen gesture-value overlay. Горизонтальное движение мыши выбирает значение в допустимом диапазоне; UI показывает фактическое текущее значение. Enter/LMB подтверждает, Esc/RMB отменяет и восстанавливает исходное значение.

Это первый prototype общего primitive для будущих действий вида **Action + continuous argument**, например масштаба, силы эффекта, opacity, brush size или параметра модуля.

## 11. Архитектурное направление дальше

Следующий логичный уровень — позволить модулям и новым представлениям регистрировать `InteractionProvider`/actions, не связываясь напрямую с Pie.

Тогда один action registry сможет обслуживать:

```text
Pie
Command Palette
Hotbar
Controller
Module controls
Spatial views
Resource Graph
Feed
```

Главный инвариант остаётся один: **данные и действия общие, представления и способы управления свободны**.

## 12. Resource Graph и общий cursor navigation (v31+)

Spatial Resource Library, Notes Graph и Resource Graph используют общий
`CursorSpatialNavigation`. Spatial ограничивает движение вертикальной осью,
графы используют 2D camera movement. Режим можно заморозить через UI/Pie, после
чего graph surfaces сохраняют обычное pointer panning.

Resource Graph — отдельная projection Asset Library. Его explicit relations
хранятся по logical Resource ID и никак не связаны с Board connectors. Semantic
relations и graph layout хранятся раздельно; удаление ресурса reconciles оба
store. Подробности: `docs/RESOURCE_GRAPH_AND_SPATIAL_NAVIGATION.md`.
