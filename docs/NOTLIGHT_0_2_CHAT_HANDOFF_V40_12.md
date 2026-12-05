# NotLight 0.2 — handoff после проходки v40.7 → v40.12

> Документ для продолжения работы в новом чате/контексте ИИ.
>
> Это не жёсткий roadmap. Здесь зафиксированы архитектурные договорённости, реально реализованные изменения этой серии проходок, найденные регрессии и идеи, которые обсуждались как естественные следующие эксперименты.

## 1. Что такое NotLight в текущем понимании

NotLight нужно рассматривать не как набор независимых экранов/фич и не как «ещё один PKM», а как personal/local-first information environment, где **данные сохраняют устойчивую identity, а представления над ними могут свободно меняться**.

Короткая модель:

```text
Resource → Relation → View → Action → Input → Feedback
```

И несколько обязательных границ:

```text
Data is stable. Representation is fluid.
Input != Intent != Action != Feedback
View != Resource
Gesture != business logic
```

Один и тот же Resource должен естественно жить в Library, Board, Note, Resource Graph, Feed, Shuffle, Spatial Library/Hub и будущих представлениях без копирования identity и без screen-specific бизнес-логики.

Motor/Pie layer — не «главный» интерфейс и не замена GUI. Обычный UI, hotkeys и motor language являются равноправными способами вызвать одни и те же semantic actions.

## 2. Неподлежащие размыванию требования к коду

При любой дальнейшей работе считать это частью контракта проекта:

- строго типизированный GDScript;
- **строго Godot 4.4.1 API**, а не просто «какой-то Godot 4.x»;
- переиспользование существующих сервисов, typed actions, command/history primitives и interaction surfaces;
- не помещать gesture/input semantics в business logic;
- новые странные UX-идеи сначала классифицировать как Action / Input / Projection / continuous Value / Feedback / Sequence / portable representation;
- не плодить копии Resource identity;
- сохранять local-first и отсутствие скрытого сетевого поведения;
- conventional UI не должен деградировать от появления motor layer;
- search/text controls **никогда сами не захватывают keyboard focus**, если пользователь явно не выразил намерение печатать/искать;
- `Space` остаётся удобным Pie trigger там, где курсор не занят текстовым вводом; `Ctrl+Space` — универсальный escape hatch в text-input контексте;
- Pie grammar по возможности стабильна: **вверх = создать/добавить/применить**, **вниз = отменить/удалить/закрыть/вернуться**;
- не уходить глубже одного sub-pie/half-pie уровня;
- selection/animation/juice не должны определять semantic outcome: действие определяется сразу, feedback только показывает результат;
- UX должен иметь низкий skill floor и высокий skill ceiling.

## 3. Что было реализовано в этой серии проходок

### v40.7 — Board rotation + plain-text math + начало Formula reference

#### Вращение Board objects

Добавлено вращение объектов на доске как полноценная часть transform architecture:

- rotation хранится как часть Board object state/persistence;
- rotation учитывается render path, hit testing, spatial geometry и connector attachment geometry;
- resize после поворота сделан rotation-aware;
- UI получил Miro-подобный rotation handle у выделенного объекта;
- motor/Pie path использует общий continuous `GestureValueOverlay`;
- live preview во время gesture не засоряет Undo;
- commit фиксируется одной transform command;
- scale/rotation не реализованы отдельными business-logic ветками для Pie.

#### Обычный математический текст → Formula

Добавлены отдельные typed primitives:

```text
plain text
→ PlainMathParser
→ FormulaTextInputInterpreter
→ FormulaTextInterpretation
→ LaTeX
→ существующий Formula Editor / Formula pipeline
```

Поддерживается консервативная арифметика/алгебра вроде:

```text
-4x + (-4)*2 = -20
x^2 + 5x + 6 = 0
sqrt(x+1) = 3
sin(x)^2 + cos(x)^2 = 1
```

Для Text object можно использовать выделенный fragment; если выделения нет — весь текстовый блок. Исходный text не уничтожается автоматически.

#### Первый LaTeX reference

Создан typed catalog частых LaTeX constructions с syntax + render preview через существующий `FormulaRenderService`.

---

### v40.8 — LaTeX reference становится полноценным surface

Первоначальная маленькая вложенная панель Formula Editor была признана плохим UX и заменена отдельным board-surface overlay:

- справочник открывается поверх Board слева;
- обычный вариант большой, spatial вариант ещё шире;
- карточка показывает читаемый literal LaTeX syntax и настоящий render preview;
- есть поиск, прокрутка, обычный mouse UI;
- reference не является внутренним child Formula Editor — Editor только запрашивает открытие surface;
- вставка возвращается через semantic boundary;
- display/inline formula mode переименован в понятные UX-термины «Компактный набор» / «Полный набор» вместо неочевидного «строчный LaTeX»;
- rotation handle стал визуально похож на circular rotation arrow, а не на точку.

---

### v40.9 — Formula motor UX

LaTeX reference доведён ближе к motor-language идеологии:

- Search **не получает focus при открытии**;
- hover только выбирает current reference entry, ничего сам не вставляет;
- `Space` открывает контекст справочника, после чего пользователь подтверждает действие;
- обычный click и Enter остаются conventional explicit actions;
- каталог расширен примерно до нескольких десятков полезных конструкций: fractions, roots, powers, indices, sums/products, integrals, derivatives, matrices, cases/aligned, vectors, accents, trig/log, Greek, relations/arrows и т.д.;
- spatial reference использует cursor-driven scrolling с center deadzone и progressive velocity.

#### Possible Formula Paste

Панель «В буфере, возможно, формула» была переработана:

- first-open layout больше не должен уходить за экран;
- `Space` не означает автоматическое approve;
- появился отдельный semantic decision context:
  - вставить готовую Formula;
  - открыть в Formula Editor;
  - отменить;
  - вставить как обычный Text;
- панель пытается показывать Formula render **до перехода в Editor**;
- direct-create и Editor-create используют общий path, а не две копии создания Formula.

#### Deselect

`Снять выделение` через Pie доступно для любого Board selection, включая Formula-specific context.

---

### v40.10 — spatial Board/Graph + media motor integration

#### Общий spatial cursor primitive

Появился `CursorSpatialNavigation`:

- cursor offset от центра interaction rect → velocity;
- центральная deadzone;
- progressive response после deadzone;
- surface сам решает, как применить displacement к camera/scroll/world;
- primitive не содержит domain logic конкретного View.

#### Board

Добавлено экспериментальное cursor-driven spatial управление:

- пространственное перемещение по Board курсором;
- hover-selection как motor target;
- spatial Board zoom через continuous value primitive;
- spatial scale выбранного объекта;
- обычный UI toggle остаётся доступным.

#### Graphs

Resource Graph и Notes Graph получили:

- cursor navigation;
- hover target/selection;
- spatial zoom через тот же continuous-value подход.

#### Video / Audio / PDF через Pie

Для выбранного media object:

- Video: Play/Pause, seek, volume, fullscreen/restore через Pie;
- Audio: Play/Pause, seek, volume;
- PDF: previous/next page + spatial page scrubber;
- continuous operations используют один interaction-value mechanism;
- PDF page scrub commit пишет одну command в историю.

Media controls были отделены от generic Selection controls, чтобы specialized Pie **не вытеснял** copy/duplicate/rotate/scale/deselect/delete и другие уже существующие действия.

#### Video fullscreen

Fullscreen реализован как semantic toggle:

- выбранное видео можно развернуть через Pie;
- в expanded state action меняет смысл/label на «Вернуть на доску»;
- закрытие fullscreen также остаётся частью того же motor language.

#### Live Video/Audio surface regression

Исправлялась геометрия materialized live surfaces:

- retained Board object и live Control должны иметь один pivot/центр;
- zoom bucket/layout zoom больше не должен визуально сдвигать player относительно Board record;
- общая projection geometry переиспользуется для других live surfaces;
- добавлен deferred re-center после первого materialization nested Containers.

#### Seek stabilization

Video/Audio seek был переработан, чтобы UI/decoder refresh не возвращал slider к старой позиции:

- user target временно authoritative;
- UI programmatic refresh использует `set_value_no_signal()`;
- paused seek сохраняет выбранную позицию;
- bounded retry/ack policy, без бесконечных циклов;
- motor seek и slider используют общий typed seek API.

---

### v40.10.1 — Video parse hotfix

Runtime Godot 4.4.1 обнаружил parse error: `VideoBoardPlayer` подключал `-10/+10` buttons к `_seek_relative.bind(...)`, но function отсутствовала после seek refactor.

Исправлено:

```text
_seek_relative(delta_seconds: float) -> void
→ seek_to(...)
→ существующий общий seek path
```

Добавлен regression contract на named callbacks, подключаемые внутри `VideoBoardPlayer`.

---

### v40.10.2 — Pie definition integrity hotfix

Runtime обнаружил, что две новые spatial graph actions ссылались на `cursor.svg` вместо полноценного `res://assets/icons/cursor.svg`.

Из-за strict `PieDefinitionRepository` это делало action catalog invalid и ломало Pie глобально.

Исправлено:

- resource paths заменены на canonical `res://...`;
- project validator теперь проверяет, что каждая непустая Pie icon:
  - является `res://` path;
  - реально существует в source tree;
- добавлен regression contract на Pie icon integrity.

---

## 4. v40.11 — Spatial input ownership + semantic icons + Spatial Folders v1

### 4.1 Spatial input ownership

Главный UX-инвариант новой проходки:

> **cursor-driven spatial movement — foreground input, а не фоновая анимация.**

Если над Board/Graph/Spatial Library открывается другое interactive surface, нижнее пространство больше не имеет права продолжать читать положение того же курсора.

`CursorSpatialNavigation` получил разделение:

```text
enabled          = пользователь хочет spatial cursor navigation
input_suspended  = сейчас pointer принадлежит верхнему surface
```

То есть открытие overlay **не меняет preference**, а лишь временно блокирует sampling.

Это применено к:

- Native Board;
- Spatial Resource Library;
- Resource Graph;
- Notes Graph;
- обычному Asset Library cursor navigation;
- Module Picker cursor navigation;
- spatial LaTeX reference scrolling.

`BoardScreen` координирует pointer ownership между Board и своими overlays: Formula Editor/reference, formula paste decision, Settings, Search, OCR, GestureValue overlays, history/clipboard overlays, color popover, voice/microphone surfaces, Resource Preview, Notes, Graph, Spatial Library, Library drawer, Module picker.

`HubScreen` аналогично не даёт Spatial Library / Graph / Notes Graph / cursor-driven Library двигаться за Settings/Preview/верхними представлениями.

Отдельно **global Pie также считается foreground motor surface**: пока Pie открыт, текущий Hub/Board spatial layer заморожен. Это важно, потому что cursor в этот момент выбирает направление Pie и не должен одновременно двигать мир на фоне.

### 4.2 Semantic Pie icons

Вместо неинформативных одинаковых slider-grabber/black-dot glyphs появились отдельные иконки:

- `rotate.svg` — rotation;
- `scale.svg` — size/scale;
- `seek.svg` — playback position;
- `pages.svg` — PDF page scrub;
- `enter.svg` — activation/enter current spatial focus.

### 4.3 Spatial Folders v1

Это **экспериментальный первый слой**, а не финальная spatial file system.

Главное архитектурное решение: folder identity/hierarchy остаётся в существующем `AssetLibraryService`. Spatial Folders — только projection.

Добавлен `SpatialFolderPortal`:

- крупная folder/portal card;
- имя;
- количество ресурсов/дочерних папок;
- hover/focus response;
- лёгкий visual «portal mouth»;
- click = войти;
- hover = current motor target;
- никаких скрытых text-focus действий.

`SpatialResourceLibraryOverlay` теперь умеет:

- root-level folder portals;
- direct child folders текущей папки;
- current folder path;
- UI back/up;
- фильтрацию ресурсов по текущей folder identity;
- reset scroll при входе/выходе;
- безопасный reset к root, если текущая папка удалена;
- взаимно исключающий focus Resource/Folder.

На spatial root показываются root folders и общий resource field. Внутри папки — её direct child folders + resources текущей папки.

#### Pie для Folder/Resource focus

Не создавались две конкурирующие actions в одном static slot.

Вместо этого введён один semantic action:

```text
spatial.activate_focus
```

Его availability:

```text
Spatial surface + (selected folder OR selected resource)
```

Dynamic label:

- folder focus → «Открыть папку»;
- resource focus → «Просмотреть ресурс».

Handler решает semantic target из `InteractionContext.selected_folder_id` / selected resource identity. Таким образом Pie остаётся с одним slot и без special-case UI logic.

### 4.4 Проверки v40.11

На момент handoff:

- `python tools/validate_project.py` — passed;
- `python tools/validate_localization.py` — passed;
- `pytest -q` — **210 passed**;
- release hygiene после удаления generated caches — passed, 0 warnings.

В окружении ИИ **нет установленного Godot executable**, поэтому реальный Godot 4.4.1 editor/runtime smoke-test выполняет пользователь после получения ZIP. Это важно не скрывать.


## 4.5 v40.11.1 — compile hotfix input ownership boundary

Реальный запуск в Godot 4.4.1 обнаружил строгую типовую ошибку: `MicrophonePermissionDialog` наследуется от `Window`, а helper `_bind_spatial_input_ownership_control()` принимал только `Control`. Из-за этого `board_screen.gd` не парсился и каскадом падали handlers/app root.

Исправление принципиально не ослабляло типизацию до `Node`/`Variant`:

```text
_bind_spatial_input_ownership_control(control: Control)
_bind_spatial_input_ownership_window(window: Window)
```

`MicrophonePermissionDialog` теперь подключается через Window-boundary, обычные overlays — через Control-boundary. Добавлен regression contract, запрещающий снова передавать microphone dialog в Control helper.

## 4.6 v40.12 — Spatial Folders UX pass

Первая версия Spatial Folders показала правильное архитектурное направление, но UX был слишком легко случайно активируемым: overlay ловил любой ЛКМ в resource field и на release открывал ресурс, который последним получил hover-focus. Из-за этого клик по кнопке возврата или другому chrome мог внезапно открыть Preview.

### Локальная активация вместо глобального click-capture

Теперь hover и activation разделены:

```text
Hover → motor focus/context
Click exact resource card → preview этого ресурса
Click exact folder portal → войти в эту папку
Enter → активировать текущий focus
Space / Ctrl+Space → Pie текущего focus
Click elsewhere → ничего не активирует
```

`SpatialResourceCell` получил собственный typed `activate_requested(asset_id: String)`. Глобальная `_selection_armed` схема полностью удалена из `SpatialResourceLibraryOverlay`. Это важный UX-инвариант для будущих spatial views: **hover может задавать target, но чужой click не имеет права активировать этот target**.

### Sticky folder navigation

Folder path + кнопка вверх вынесены из scrollable content в отдельный sticky header над пространством. Поэтому даже после длинного spatial scroll путь назад остаётся всегда доступным. Header сам владеет pointer input и не участвует в cursor-driven scrolling.

Дополнительно:

- кнопка `↑ level` скрыта в root и появляется только внутри папки;
- полный path остаётся в tooltip, если текст пришлось обрезать;
- папки и ресурсы получили отдельные визуальные section labels;
- divider показывается только когда одновременно есть и folders, и resources;
- resource field начинается ниже sticky header, чтобы back navigation не смешивалась со spatial scroll.

### Контекстный Back как часть Pie grammar

Южный slot `4 = S` в Spatial Library теперь всегда является семантикой **Back**:

- внутри folder → `На уровень выше`;
- в spatial root → `Закрыть пространственную библиотеку`.

Используется один action `spatial.close` с typed label policy `SPATIAL_BACK`; surface сам решает, означает ли Back переход к parent или выход из Spatial Library. То же поведение у `Esc`. Это сохраняет грамматику проекта: **вниз = назад/закрыть/отменить**.

`InteractionContext` получил `spatial_can_go_up`, но business logic не ушла в catalog: catalog использует флаг только для label, а само действие вызывает `SpatialResourceLibraryOverlay.action_back()`.

### Ориентация при путешествии по hierarchy

При входе/выходе Spatial Library теперь хранит scroll-position каждой посещённой folder-space. При возврате в parent восстанавливается её предыдущая позиция, а portal папки, из которой пользователь только что вышел, становится текущим motor focus.

Это маленький, но важный шаг к идее spatial memory: возврат должен ощущаться как **«я вышел обратно туда, откуда пришёл»**, а не как новый случайный экран.

### Sidebar title containment

`Пространственная библиотека` больше не имеет права рисоваться за пределами левой панели: title использует bounded size, word wrap, clipping и ellipsis. Одновременно subtitle обновлён под новую модель explicit activation/back.

### Проверки v40.12

На момент handoff:

- `python tools/validate_project.py` — passed;
- `python tools/validate_localization.py` — passed;
- `pytest -q` — **214 passed**;
- добавлен отдельный `test_v40_12_spatial_folders_ux_contract.py` на local activation, sticky navigation, south/back Pie grammar, scroll memory и bounded sidebar title.

В окружении ИИ по-прежнему нет Godot executable; реальный Godot 4.4.1 runtime/editor smoke-test выполняется пользователем.

## 5. Что особенно нельзя сломать дальше

1. Не возвращать background cursor drift под overlays/Pie.
2. Не давать search controls автоматически хватать focus.
3. Не создавать media/PDF-specific копии continuous gesture engine.
4. Не делать отдельную database/model для Spatial Folders.
5. Не смешивать folder relation и spatial coordinates.
6. Не делать Feedback/animation источником semantic result.
7. Не вытеснять generic selection controls specialized Pie-контекстами.
8. Не делать больше одного sub-pie уровня.
9. Сохранять motor grammar вверх/вниз.
10. Проверять новые Godot API именно против 4.4.1.
11. В spatial views hover задаёт motor target, но activation должен происходить только из явного локального UI/action intent; клик по чужому chrome не активирует последний hover target.
12. Back/close в spatial hierarchy должен оставаться доступен независимо от scroll position и жить на южном Pie-направлении.

## 6. Следующие идеи / примерный план

### Приоритет 0 — runtime stabilization

Перед крупной новой системой:

- открыть свежий ZIP именно Godot 4.4.1;
- пройти Pie на Hub/Board/Spatial Library/Graph/Reference;
- проверить spatial freeze при открытом Pie/Preview/Settings/Formula reference;
- проверить folder enter через click, Enter и Pie;
- проверить Video/Audio seek в playing и paused состояниях;
- проверить fullscreen → Pie → restore;
- проверить Formula preview cold-first-open.

---

### Spatial Folders v2 + Spatial Notes

Не превращать это в «tree, разложенный карточками».

Направление:

```text
Folder identity / hierarchy  ≠  Spatial layout
```

Текущая папка должна ощущаться как место/пространство, child folders — как portals/regions, parent — как путь назад.

Возможные следующие шаги:

- persistent per-folder spatial layout;
- auto-layout при первом входе + personal layout после ручного перемещения;
- semantic zoom / LOD:
  - далеко → folders/regions;
  - ближе → resources;
  - ещё ближе → previews/relations;
- hover peek папки без полноценного входа;
- spatial breadcrumbs/history of focus;
- мягкие camera transitions «провалиться внутрь папки»;
- один folder identity одновременно виден как Tree, Spatial Library и Notes Space;
- Notes Space как projection тех же Note Resources, а не новая Note database.

#### Пространственный Drag & Drop — концепт `Grab → Carry → Drop`

Спонтанная, но очень естественная идея:

```text
hover target
→ Grab
→ cursor carries ghost proxy
→ travel through spatial hierarchy
→ Drop / Cancel
```

Важно не делать motor path просто копией «зажал ЛКМ и тащи».

Предлагаемый UX:

- hover на Resource/Folder определяет target;
- semantic `Grab` включает carry mode;
- оригинал пока не меняет durable data;
- у курсора появляется ghost/proxy;
- folder под курсором слегка раскрывается как drop target;
- удержание/движение внутрь portal может мягко проводить пользователя в child folder, **не отпуская carried object**;
- `Drop` фиксирует один domain move/link action;
- `Cancel` уничтожает ghost и не изменяет данные;
- conventional drag&drop/Move dialog остаются.

Архитектурно этот primitive потом можно переиспользовать для Board placement, Feed → Board, spatial regions, Note linking и hand tracking.

---

### Более глубокая motor integration

Motor language постепенно должен становиться маленькой грамматикой, покрывающей всё больше систем.

#### Navigation

Развивать общие primitives, а не screen-specific gestures:

- cursor navigation;
- hover focus;
- spatial zoom;
- semantic back/forward focus history;
- LOD/focus lens;
- одинаковое ощущение Board / Resource Graph / Notes Graph / Spatial Library.

#### Media

Продолжить unified media actions:

- video/audio play/pause;
- seek;
- volume;
- speed;
- fullscreen/restore;
- PDF page scrub;
- возможно page mode/book mode;
- одинаковая continuous Value machinery.

#### Drawing

Перейти от только «ЛКМ и рисуешь» к optional motor tool:

```text
Pie → arm cursor with Drawing tool
→ cursor movement = инструмент
→ spatial value = width / opacity / other parameter
→ confirm/cancel/change tool через motor grammar
```

Conventional mouse drawing остаётся.

#### Hand tracking — дальняя перспектива

`Space` не должен быть фундаментом motor language. Это лишь текущий физический binding для intent.

Желательная абстракция:

```text
physical trigger / pinch / pose
→ Motor Intent
→ direction / continuous value / target
→ commit / cancel
→ semantic Action
```

Тогда portable hand tracking в будущем заменяет keyboard/mouse source без переписывания business logic.

---

### Feed — следующая большая projection-проходка после стабилизации spatial primitives

Не переусложнять v1.

Предлагаемый первый scope:

- **только видео**;
- TikTok/Reels-like лёгкость вертикального просмотра;
- ощущение собственного кинотеатра/архива;
- likes;
- возможно Favorites, если реально нужны;
- без обязательных Forgotten / last-viewed / retention features;
- один Resource identity;
- `Feed → Board` как смена representation, а не копирование ресурса;
- обычный UI + hotkeys + Pie как равноправные controls.

Архитектурно полезно сначала выделить маленький reusable sequence/query primitive, но не строить recommendation engine заранее.

---

### Shuffle

Должен использовать тот же Resource/sequence layer, что Feed.

Можно заимствовать из casino UX:

- anticipation;
- ticks;
- acceleration/deceleration;
- overshoot;
- reveal/impact;
- ABSURD feedback.

Не брать:

- ставки;
- artificial scarcity;
- autoplay;
- streaks;
- hidden probability manipulation для удержания.

Semantic resource выбирается сразу; reveal — только feedback.

---

### Формулы

#### Plain-text math parser

Развивать осторожно, только когда detection уверенный:

- Unicode `× ÷ ≤ ≥ ≠ ± √`;
- более богатые функции;
- multiline transformation chains/systems;
- не превращать эвристику в бесконечный regex bag;
- detector / parser / renderer / editor review остаются раздельными.

#### Handwritten/Open LaTeX

Правильная архитектура:

```text
Stroke[]
→ InkExpression
→ online recognizer provider
→ LaTeX
→ Formula Editor
```

Не растеризовывать strokes слишком рано.

Raster fallback:

```text
InkExpression
→ deterministic high-resolution raster
→ существующий Formula OCR provider
```

Исходные strokes сохраняются, Formula — derived result с provenance. Первым open-source baseline можно исследовать Seshat, но выбор recognizer делать после качества/Windows packaging tests.

---

### PDF / Notes UX

#### PDF

Backend уже достаточно зрелый; интереснее representation:

- reusable spatial discrete page slider;
- single page;
- two-page spread / book;
- continuous/filmstrip modes;
- prefetch;
- различать:
  1. transient viewer page;
  2. resource reading progress;
  3. page конкретного Note embed.

#### Notes

Folders должны оставаться structural scaffold, но не быть единственным способом мышления.

Возможные representations:

- conventional tree;
- spatial note space;
- local graph focus;
- named regions/collections;
- Reading / source Markdown / hybrid live-preview.

Hybrid editor должен уменьшать переключение «пишу ↔ читаю», но не превращаться в opaque rich-text black box.

---

### Read-only browser viewer / «порт»

Не переносить NotLight в браузер.

Идея:

```text
NotLight desktop
→ export portable representation
→ маленький read-only browser renderer
```

Browser viewer должен понимать stable exported model: layout, transforms, relations, text, image/video/audio references, etc.

Тяжёлые desktop binaries не надо тащить в Web runtime:

- Formula export может содержать source + готовый SVG/PNG fallback;
- PDF браузер умеет показывать сам;
- media — обычными web codecs при поддержке;
- exporter закрывает platform-specific dependency work заранее;
- viewer остаётся «тупым», read-only и portable.

Это может сильно улучшить доступ к учебным Board/будущим Book views с мобильных устройств, не превращая проект в web app.

---

### `.notlight-memory`

Дальняя идея общего portable artifact между NotLight и будущими Godot-играми:

```text
MemoryCapture
├─ screenshot/rendered image
└─ versioned metadata/provenance
```

Фото, маршруты, записи, найденные объекты и игровые воспоминания могут стать Resources/portable cards, которые живут дольше конкретной игровой сессии.

---

## 7. Исследовательский/HCI вектор

NotLight всё больше подходит как экспериментальная площадка для вопросов:

- может ли маленькая context-dependent motor grammar заменить большую часть визуального поиска GUI;
- можно ли одновременно иметь низкий skill floor и очень высокий skill ceiling;
- как spatial memory помогает навигации в personal information environment;
- насколько далеко можно развести stable data и fluid representations;
- может ли серьёзный productivity/learning tool ощущаться как музыкальный инструмент или хорошо освоенная игра без manipulation/retention mechanics;
- как motor language переносится с keyboard/mouse на hand tracking.

## 8. Короткий ориентир для следующего ИИ

Перед новой реализацией задавать вопрос:

```text
Это новый Resource?
Relation?
Projection/View?
Semantic Action?
Input binding?
Continuous Value?
Feedback profile?
Sequence provider?
Portable representation?
```

И только потом добавлять код.

Если новая функция требует огромной screen-specific `if`-цепочки, отдельной копии business logic для Pie или новой identity тех же данных — скорее всего, потерян правильный primitive.

Текущий наиболее естественный путь после runtime-проверки v40.12: **продолжить Spatial Folders как эксперимент → проверить Grab/Carry/Drop и Spatial Notes → затем Feed v1 как первый новый большой media projection.**
