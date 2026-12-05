<!-- SPDX-License-Identifier: GPL-3.0-or-later -->
# NotLight — описание проекта, состояние 0.2 и идеи после текущей серии проходок

> Этот документ — не жёсткий roadmap и не спецификация релиза. Он нужен как компактная карта проекта: что такое NotLight, какие архитектурные принципы уже закрепились, что было реализовано в текущем чате и какие направления выглядят естественными после завершения 0.2.

## 1. Что такое NotLight

NotLight — local-first рабочая среда для визуальных досок, заметок, локальных ресурсов, медиа, формул, модулей и пространственных представлений. Главная идея проекта — не набор отдельных «мини-приложений», а один мир объектов, над которым можно строить разные представления и операции.

Короткая модель:

```text
Resource → Relation → View → Action → Input → Feedback
```

Ключевые границы:

```text
Data is stable. Representation is fluid.
Input != Intent != Action != Feedback
View != Resource
Gesture != business logic
```

Один Resource должен сохранять identity независимо от того, где он показан: в Resource Library, Spatial Resource Library, Board, Notes, Resource Graph, Feed, Shuffle или будущем portable viewer. Представление может меняться, сам объект — нет.

NotLight сознательно остаётся local-first. Основные данные, библиотека ресурсов, формулы, медиа и переносимые контейнеры проектируются так, чтобы не требовать аккаунта или облачного backend. Внешние инструменты используются как заменяемые capabilities, а не как часть identity пользовательских данных.

## 2. Что отличает 0.2 от 0.1

Версия 0.1 в основном строила мир объектов, досок, ресурсов и рабочих поверхностей.

Версия 0.2 появилась из простой идеи попробовать Blender-подобное круговое меню, но быстро превратилась в более фундаментальный эксперимент: может ли NotLight иметь единый моторный язык взаимодействия, который переносится между разными инструментами и View.

Поэтому главный смысл 0.2 можно сформулировать так:

> 0.1 построила мир. 0.2 меняет физику взаимодействия с этим миром.

Pie — не просто radial menu. Это визуальный обучающий слой над semantic Actions. Новичок видит направления и подписи. Опытный пользователь постепенно запоминает расположение и превращает действие в motor chunk.

Обычный UI и hotkeys при этом не исчезают. Моторный слой должен давать высокий skill ceiling, а не поднимать skill floor.

Базовый принцип:

```text
Space / gesture → Intent context
cursor / direction → target or parameter
release / explicit confirm → Action
feedback → визуально подтверждает уже выбранный semantic outcome
```

Особенно важно, что Action не должен знать, пришёл он из обычной кнопки, hotkey, Pie или будущего альтернативного input adapter.

## 3. Архитектурные требования, которые уже стали контрактом

При следующих проходках имеет смысл считать это обязательными правилами:

- строго типизированный GDScript;
- строго Godot Engine 4.4.1 API;
- существующие typed Actions и сервисы переиспользуются вместо screen-specific копий логики;
- gesture/input semantics не должны жить в business logic;
- Resource identity не копируется ради нового View;
- conventional UI не должен становиться хуже из-за motor layer;
- search/text controls не получают keyboard focus без явного намерения пользователя;
- `Space` остаётся моторным trigger там, где пользователь не печатает текст;
- `Ctrl+Space` может служить escape hatch в text-input контекстах;
- Pie grammar должна быть предсказуемой и мелкой по глубине;
- animation/juice не определяют semantic result;
- local-first поведение и отсутствие скрытой сети остаются нормой;
- новые большие идеи сначала доказываются маленьким vertical slice.

## 4. Что было реализовано в этом чате

### 4.1. Рукописная формула + LaTeX Reference как единый companion UX

Первоначально LaTeX-справочник открывался рядом с рукописной формулой плохо: панели перекрывали друг друга, compact-режим скрывал rendered previews, а reference ощущался как независимый overlay, а не как часть одного рабочего контекста.

В текущей серии проходок это было перестроено:

- Handwritten Formula и LaTeX Reference получили companion-layout вместо взаимного перекрытия;
- при открытии справочника handwriting workspace сдвигается/перекомпоновывается и после закрытия возвращается;
- на узком viewport используется fallback без наложения поверх рабочей панели;
- rendered preview оставлен обязательной частью карточки справочника;
- syntax и render остаются горизонтально связанными;
- reference получает собственный motor/Pie context, когда открыт;
- search не ворует focus автоматически;
- hover выбирает current entry, но сам не выполняет вставку;
- закрытие корректно восстанавливает focus и геометрию;
- preview generation ограничивается видимыми/близкими карточками вместо бессмысленного полного прогрева каталога.

### 4.2. Исправление cold first-open layout

Был отдельный неприятный класс багов: сложные панели на первом открытии могли растягиваться вниз, терять кнопки и только после повторного открытия получать нормальную геометрию.

Причиной оказался неправильный подход к layout warm-up: скрытые Controls не проходили тот же реальный container layout, который происходил после показа.

Исправление было перенесено в переиспользуемый механизм первого показа:

- сложный surface участвует в настоящем layout до визуального появления;
- minimum sizes и Container sort стабилизируются на реальных process frames;
- пользователю панель становится видна только после этого;
- тот же класс защиты применяется к нескольким сложным всплывающим workspace, а не только к handwriting.

Это важно как общий UX-инвариант: первый open должен быть таким же корректным, как второй.

### 4.3. Video Feed как экспериментальный финальный слой 0.2

Feed добавлен как новый fullscreen View над существующими Video Resources.

Основные свойства текущего Feed:

- только Video Resources;
- Feed занимает весь viewport;
- aspect ratio видео сохраняется независимо от того, вертикальный ролик или горизонтальный;
- свободная область не остаётся чисто чёрной: используется ambient background, полученный из основных цветов preview/video;
- каждое открытие Feed строит свежую случайную очередь доступных видео;
- очередь замкнута: последний элемент по явной навигации ведёт к первому;
- история просмотров Feed пока не сохраняется;
- окончание ролика не вызывает navigation: каждое видео автоматически повторяется само по себе;
- navigation происходит только по намерению пользователя;
- Like — свойство самого Resource;
- Like отображается в Feed, Resource Library и Spatial Resource Library, но не добавляется в Board/Notes как отдельная визуальная сущность;
- Like доступен через UI, Pie и double-click по видео;
- активный Like показывается красным filled-heart;
- Share позволяет копировать SHA-256 и portable Markdown/resource reference;
- Feed Pie сохраняет обычные resource-reference actions, но не содержит teleport/add-to-board workflow;
- нижняя playback-панель выполнена в YouTube-подобной логике, вертикальная навигация и быстрые side actions — ближе к TikTok.

### 4.4. Последняя micro-UX проходка Feed

После runtime-снимка стало видно, что Like/Share выглядят слишком тяжело: большие чёрные круглые подложки визуально спорили с видео, а SVG-иконки из-за theme content margins выглядели смещёнными.

Последняя проходка меняет именно это:

- у Like/Share больше нет чёрных круглых фонов;
- сами SVG стали крупнее;
- иконки размещаются отдельными центрированными TextureRect внутри прозрачного hit-area, поэтому их положение больше не зависит от внутренних margin текущей Button theme;
- поверх любого видео сохраняется читаемость через мягкую shadow-копию самой SVG, а не через массивный круг;
- liked-heart остаётся ярко-красным;
- Share UI больше не зависит от отдельного PopupMenu-window: это собственная компактная surface внутри Feed;
- повторный click по Share закрывает уже открытую share-панель;
- если share-панель открыта, первый обычный click по видео только закрывает её и не ставит/снимает паузу;
- после закрытия share-панели обычный click снова работает как Play/Pause;
- нижний YouTube-style chrome автоматически исчезает после короткого бездействия во время playback;
- движение мыши, клавиатурное действие или gesture сразу возвращают chrome;
- в paused-state нижняя панель не должна самопроизвольно исчезать.

## 5. Feed как проверка философии 0.2

Feed ценен не сам по себе и не как попытка сделать социальную сеть. Его смысл — проверить, работает ли один и тот же motor/action язык в сильно отличающемся View.

В обычном GUI Feed должен быть понятен почти без обучения:

```text
scroll / vertical gesture → next / previous video
click → play / pause
double click → like
Like icon → like/unlike
Share icon → copy resource reference data
bottom controls → playback / seek / volume / exit
```

Для пользователя, уже освоившего NotLight, Pie должен давать те же semantic capabilities без отдельной «Feed-only» моторной системы.

Это хороший тест главной гипотезы 0.2: один раз выученный способ действия должен переноситься на новые surfaces.

## 6. Shuffle как естественный сосед Feed

Shuffle логично рассматривать как ещё один View над существующим миром Resources, а не как recommendation engine.

Возможная минимальная идея:

```text
selected resource set / library scope
→ randomized presentation
→ quick inspect / open / continue
```

Feed уже проверяет случайную closed-loop очередь только для Video. Shuffle может позже проверить ту же идею над более широким набором Resource types, но без social-retention механик, streaks и скрытого scoring.

Если Shuffle входит в завершение 0.2, лучше держать его маленьким и использовать уже существующие Actions/View transitions.

## 7. Что разумно оставить на начало 0.3

### 7.1. Capability / Tool Manager

В 0.1 публичный Windows workflow мог проверять внешние runtimes через `.bat`, скачивать недостающие инструменты и только потом запускать NotLight.

Для 0.3 логично перенести эту способность внутрь приложения и сделать инструменты выборочными.

Пользователь должен видеть capabilities, а не просто список exe:

```text
PDF Rendering
Video Processing
Formula Rendering
Formula OCR
Handwriting Recognition
Python Runtime
```

Каждая capability может иметь состояния:

```text
Installed
Missing
Update available
Broken / Repair
Optional
```

Важно: удаление runtime не должно повреждать Resource. Например, PDF остаётся PDF Resource даже без Poppler; становятся недоступны только операции, которым нужен конкретный backend. Cached preview, metadata, relations, SHA и исходный файл должны сохраняться.

Эта архитектура позднее естественно обслужит Python/SymPy/Manim без второй отдельной системы зависимостей.

### 7.2. Python Laboratory — не IDE, а operation runtime

Вычислительная среда может стать одной из главных ветвей 0.3, но её лучше начинать не с Jupyter-клона.

Первый vertical slice:

```text
Formula → Python/SymPy → Solve → result
```

Это проверяет:

- sidecar boundary;
- Formula ↔ symbolic math interchange;
- transient result;
- сохранение результата в Resource только по явному желанию пользователя.

Вторая основная библиотека — Manim:

```text
formula / explanation / Python code
→ Manim
→ rendered MP4
→ preview
→ optional Video Resource
```

SymPy отвечает за symbolic computation, Manim — за создание математических визуальных артефактов. Не нужно заранее строить универсальный Python package manager или полноценную IDE.

### 7.3. Transient artifacts

Не каждый промежуточный результат лаборатории должен автоматически попадать в Resource Library.

Полезная модель:

```text
operation
→ transient artifact
→ inspect / chain into next operation
→ optional Save as Resource
```

Это позволяет лабораторному столу быть временно «заваленному» результатами, не превращая постоянную Library в мусорную корзину.

### 7.4. Extract Action

Extract выглядит одним из самых сильных общих Actions для следующего этапа:

```text
Resource → Extract(part) → transient artifact → optional Resource
```

Примеры:

```text
Video → time fragment
Video → frame
Video → contact sheet
Audio → time fragment
PDF → page
PDF → page range
PDF → cropped region
Image → crop
```

Для Video здесь особенно естественен маленький специализированный editor, но именно как UI для `Extract(Video)`, а не как попытка построить полноценный Premiere/DaVinci.

Минимальный video Extract editor может иметь:

- timeline;
- in/out markers;
- frame-accurate preview там, где backend это позволяет;
- duration/size estimate;
- `Use transiently`;
- `Save as Video Resource`;
- provenance до исходного Resource.

Производный Resource желательно хранить с происхождением:

```text
derived_from: <resource_id>
operation: extract
range: 12:41–13:28
```

Это даёт `Open in source`, будущие цепочки преобразований и компактные exports.

### 7.5. Lightweight web viewer для portable artifacts

Идея — не web-port NotLight, а намеренно ограниченный read-only viewer.

Desktop NotLight делает тяжёлую работу заранее:

```text
render formulas
generate previews
extract required media
compress assets
calculate dependency closure
package relations + metadata
```

Viewer только читает готовый portable artifact:

```text
portable package → parser → generic portable model → browser renderer
```

Так преподаватель или автор может подготовить Board/Book/Teaching Artifact на PC, а другой человек открыть его на устройстве, где полного NotLight нет.

Лучше один generic viewer для portable artifact model, чем отдельные web-viewer implementations для Board, Book, Diary и будущих типов.

## 8. Другие полезные направления после 0.3

### Book / Diary

Фиксированные страницы вместо infinite canvas могут дать другой тип пространственной памяти. Интересная простая модель — конечная цифровая книга, например 100 страниц на том.

### Memory Artifact

Общее действие `Save this moment` может превращать текущий View/state в persistent artifact. Это потенциально связывает Board, Graph, Formula, Diary и отдельные игры/эксперименты.

### Presentation Layer

Semantic Resource и его визуальная подача должны оставаться разделёнными. Можно исследовать reusable presentation presets: frame, backdrop, typography, decals, glow, scale/rotation, но не превращать NotLight в Photoshop/Canva.

### Alternative input / hand tracking

Если motor language действительно отделён от устройства ввода, hand tracking должен быть всего лишь новым adapter:

```text
pinch / hand movement
→ existing Intent / Action model
```

Не стоит превращать основной NotLight в CV-проект до того, как маленький proof-of-concept докажет ценность такого input.

## 9. Антицели

Полезно продолжать явно фиксировать, чем NotLight не должен становиться автоматически:

- не Jupyter-клон;
- не Mathematica «на всякий случай»;
- не полноценный видеоредактор;
- не браузер внутри desktop-приложения;
- не TikTok с recommendation/retention machine;
- не social network;
- не набор отдельных mini-app с независимой identity данных;
- не UI, где motor layer ломает обычные controls;
- не каталог сотен жестов, которые невозможно запомнить.

Хороший вопрос для новой функции:

> Какую новую мыслительную или рабочую операцию она даёт пользователю и может ли она естественно использовать существующие Resource / Action / View primitives?

## 10. Ближайшая граница завершения 0.2

0.2 можно считать закрепившей свою идею, когда новый View перестаёт требовать отдельного объяснения управления.

Пользователь должен ощущать:

- Board, Graph, Formula, Media и Feed различаются предметом;
- semantic Actions остаются родственными;
- обычный GUI понятен новичку;
- Pie становится быстрее по мере обучения;
- новые surfaces не создают отдельные моторные языки;
- один и тот же Resource остаётся тем же объектом во всех представлениях.

Feed и будущий небольшой Shuffle хорошо подходят на роль финальной проверки этой версии, потому что они добавляют новые способы смотреть на уже существующий мир данных, а не строят ещё один новый мир.

После этого 0.3 сможет естественно сместить акцент с «как взаимодействовать» к «что ещё можно вычислить, извлечь, преобразовать и передать другому человеку».
