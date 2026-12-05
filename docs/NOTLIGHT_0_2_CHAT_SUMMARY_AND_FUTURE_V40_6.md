# NotLight 0.2 — итоги архитектурной/OCR проходки и идеи следующих экспериментов

> Состояние документа: после v40.6.
>
> Это **не roadmap** и не обязательство реализовать всё перечисленное. Документ
> фиксирует, что было сделано в этой серии проходок, какие архитектурные принципы
> подтвердились на практике и какие идеи сейчас выглядят естественными следующими
> экспериментами.

## 1. Что подтвердилось в идеологии проекта

NotLight 0.2 остаётся **Representation & Interaction Update** поверх local-first
ядра, а не попыткой превратить программу в набор независимых фич.

Ключевые границы, которые в этой проходке стали ещё важнее:

```text
Data is stable. Representation is fluid.
Input != Intent != Action != Feedback
View != Resource
Gesture != business logic
```

Motor/Pie/gesture layer — **не главный и не привилегированный интерфейс**. Он
равноправен обычному UI и обычным горячим клавишам. Разные способы ввода должны
сходиться к тем же semantic/domain actions, а пользователь сам выбирает, какой
способ сейчас удобнее.

Главный UX-критерий остаётся прежним: уменьшать расстояние между мыслью и
действием, не заставляя человека обслуживать интерфейс.

---

## 2. v39 — укрепление interaction architecture

Перед добавлением нового тяжёлого функционала была сделана отдельная
архитектурная проходка.

### Action handling

Центральный `AppActionRouter` перестал быть местом, где вручную перечисляется
бизнес-логика всех экранов. Доменные действия распределены по typed handlers:
Hub, Board, Library/Spatial, Resource Graph, Preview, Notes, Settings, Modules,
Formula и другим областям.

Публичный semantic action остаётся общим независимо от того, пришёл он из Pie,
обычного UI или hotkey.

### Surface providers

Глобальный interaction layer перестал вручную знать внутренности каждого экрана.
Surface/provider boundary позволяет будущим Feed и другим представлениям
подключаться без очередного огромного `if screen is ...` в AppRoot.

### Конфигурация motor layer

Pie layout продолжает жить в `config/pie/*.json`, а motor/gesture policy вынесена
в `config/interaction/*.json`. Конфигурация отвечает за расположение и способ
ввода; typed GDScript отвечает за смысл и проверку действий.

---

## 3. v40–v40.5 — локальный Formula OCR

Была реализована узкая ветка именно **математического OCR**:

```text
clipboard screenshot
→ local PP-FormulaNet_plus-S
→ LaTeX
→ существующий Formula Editor
→ существующий FormulaRenderService
```

Generic OCR обычного текста намеренно не добавлялся.

### Transient screenshot

OCR screenshot не является Resource. Он остаётся временным входом в памяти и не
попадает в Библиотеку ресурсов. Обычная вставка изображения на Board остаётся
отдельным conventional path и сохраняет изображение как Resource.

### Provider architecture

Godot не зависит от деталей Paddle API:

```text
FormulaRecognitionService
→ FormulaRecognitionProvider
→ PaddleFormulaRecognitionProvider
→ application-local sidecar
```

Тяжёлый runtime живёт рядом с NotLight и устанавливается first-run setup'ом. От
пользователя не требуется системный Python, PATH или ручной pip.

### Runtime lessons

Практическая Windows-проверка выявила несколько полезных правил для будущих
external tools:

- first-run installer обязан проверять **реальный конечный workflow**, а не только
  наличие файлов/packages;
- PowerShell 5.1 не должен быть транспортом для Python source/stdout/stderr — native
  процессы запускаются через явный process boundary;
- dependency graph должен быть pinned и минимальным;
- PaddleOCR package оказался слишком широким dependency umbrella для нашей узкой
  задачи, поэтому Formula OCR использует напрямую PaddleX OCR predictor;
- runtime после setup не должен иметь скрытого сетевого поведения;
- downloaded model/runtime и source release — разные сущности: тяжёлые binaries не
  должны случайно попадать в публичный source/archive.

### v40.5 transport

Большой PNG нельзя надёжно отправлять одним non-blocking Godot pipe write на
Windows. Поэтому memory-only data channel был переведён на authenticated
loopback TCP с bounded partial reads/writes. Screenshot всё равно не попадает на
filesystem.

---

## 4. v40.6 — Formula UX как полноценная часть motor language

### Нормальные подписи Pie

Formula actions теперь используют canonical localization bundle и больше не
проваливаются в generic `Действие`.

Formula Editor Pie показывает конкретные semantic actions:

- применить;
- редактировать LaTeX;
- копировать LaTeX;
- распознать screenshot;
- отменить/закрыть;
- Inline/Block;
- масштаб;
- цвет.

### Один motor language вместо конкурирующих pies

OCR review больше не имеет отдельного decision pie, который конкурировал с
Formula Pie за Space. Обычный Formula Editor Pie сам использует:

```text
↑ Apply
↓ Cancel
```

Поэтому `Space + ↑ / ↓` остаётся тем же моторным языком, но пользователь всё ещё
видит полноценные подписи и может выбрать действие мышью.

Внутри поля LaTeX используется `Ctrl+Space`, чтобы literal Space оставался обычным
вводом текста.

### Выбранная Formula на Board

Formula object теперь получает полноценный Formula-набор в contextual Pie:

```text
Edit LaTeX
Copy LaTeX
Inline
Block
Scale
Color
Duplicate
Delete
```

Это те же semantic actions, которыми пользуется Formula Editor/toolbar; отдельной
копии бизнес-логики для Pie нет.

### Scale gesture

`GestureValueOverlay` получает настоящее modal input ownership. Пока меняется
масштаб, глобальный Pie и Formula Editor не могут перехватить Space/Escape.

Для Formula Editor изменение остаётся live preview. Для уже размещённой Formula
на Board итоговое значение фиксируется одной `UpdateFormulaCommand`, чтобы
GestureValue не создавал историю из десятков промежуточных движений.

---

## 5. v40.6 — защита первого OCR после cold start

Реальное тестирование показало важный случай: первая пользовательская формула
после запуска predictor могла распознаться заметно хуже, хотя повтор того же типа
изображения через секунду давал хороший результат.

Вместо бесконечных retries введена ограниченная политика.

### Warm-up

Sidecar выполняет настоящий synthetic inference **до** `transport_ready`. То есть
пользовательский screenshot больше не является первым inference нового predictor
process.

### First-user stabilization

Первый пользовательский screenshot внутри процесса проходит максимум два inference
на **одном и том же декодированном изображении в памяти**. Если результаты
различаются, выбирается структурно более здоровый LaTeX.

Sanity policy не пытается решать математику. Она отбрасывает только явные признаки
сломавшейся структуры вроде повторных пустых `{}`, несбалансированных braces и
пустых placeholder-constructs.

После первого запроса обычный путь снова single-pass. Дополнительный pass делается
только если результат сам выглядит структурно подозрительно.

Cache contract изменён, поэтому потенциально плохой cold-start результат старой
версии не должен автоматически переиспользоваться.

---

# Идеи следующих проходок

## 6. Feed — локальный «кинотеатр собственного прошлого»

Feed логично строить не как новую базу, а как projection существующих Resources:

```text
Resource query / ResourceSequenceProvider
→ Feed projection
→ current / previous / next
```

Желаемый UX ближе к TikTok/Reels по удобству просмотра, но без recommendation
engine чужого контента.

Возможности:

- видео/изображения/другие подходящие media resources;
- фильтры по типу;
- Favorites/«лайк» как локальное свойство пользователя;
- Recently added;
- Forgotten / not viewed for N days;
- This time years ago;
- Current Board / Collection;
- UI + hotkeys + Pie/gestures как равноправные controls;
- бесшовный `Feed → Board`: возникла мысль — один action превращает потребление в
  создание, а тот же Resource уже находится на доске.

Feed не должен создавать копию Resource identity.

---

## 7. Shuffle — casino feel без casino mechanics

Shuffle может использовать тот же Resource query/sequence layer, что и Feed.

Колоды:

- Everything;
- Videos;
- Forgotten;
- Ancient;
- Favorites;
- This time years ago;
- Current Board;
- Chaos.

Из casino UX можно взять anticipation, acceleration/deceleration, ticks,
overshoot, reveal, impact и ABSURD feedback. Не брать ставки, искусственный
дефицит, autoplay, streaks или скрытое изменение вероятностей ради удержания.

Выбор Resource должен происходить семантически сразу, а театральный reveal — быть
feedback после действия.

---

## 8. Handwritten/Open LaTeX — позже отдельной проходкой

Когда Formula OCR стабилизирован, можно вернуться к strokes → LaTeX.

Главное правило — не растеризовывать Board strokes слишком рано:

```text
Stroke[]
→ InkExpression
→ online recognizer provider
→ LaTeX
```

Первый полностью открытый baseline по-прежнему может быть Seshat (GPLv3,
InkML/SCGINK → LaTeX), а современный raster Formula OCR остаётся fallback:

```text
InkExpression
→ deterministic high-resolution raster
→ FormulaImageProvider
```

Исходные strokes по умолчанию сохраняются; Formula является derived result с
provenance.

---

## 9. Сильный пересмотр Notes UX

### Папки как каркас, а не тюрьма

Иерархические folders полезны как структурный scaffold, но не обязаны быть
единственным способом видеть Note space. Одни и те же Notes/folders могут иметь:

- conventional tree;
- spatial projection;
- graph/local focus;
- named regions/collections;
- другие task-specific representations.

Folder relation и spatial layout при этом не должны становиться одной сущностью.

### Reading + Markdown одновременно

Стоит исследовать третий режим Note Editor между чистым source и чистым preview:
живой hybrid/live-preview, где Markdown markup и rendered representation могут
сосуществовать и мгновенно реагировать на изменения — по духу ближе к Obsidian,
но без потери полного source-control.

Ключевой вопрос для прототипа: можно ли уменьшить переключение «пишу ↔ читаю», не
превратив editor в непредсказуемый rich-text black box.

---

## 10. `.notlight-memory` / «фото-карточка»

Идея общего capture primitive для NotLight и будущих Godot-игр:

```text
MemoryCapture
├─ rendered screenshot
└─ .notlight-memory portable card
```

Карточка может хранить screenshot + versioned metadata/provenance и иметь
специализированную рамку/визуальное представление. Будущая игра вызывает тот же
корневой capture action, а NotLight умеет импортировать карточку и показывать её
как полноценный объект.

Пока не обязательно решать, является ли это:

- обычным Resource type;
- отдельной Memory Library;
- контейнером, который проецируется в Resource;
- или самостоятельной portable representation.

Сначала полезнее определить стабильный открытый формат и identity/provenance
границы.

---

## 11. Другие UX-направления, которые хорошо сочетаются с текущей архитектурой

- Semantic Zoom и LOD Resource Graph;
- Local Focus Lens;
- spatial breadcrumbs / history of focus;
- Radial Recent Resources;
- Gesture Trail / progressive learning;
- Command Palette как учитель motor language;
- Save States / «здесь я остановился»;
- Hover Peek;
- Ghost Placement + soft snapping;
- Pick Resource / Pick Style;
- loadouts, которые меняют набор доступных инструментов, но не ломают базовую
  пространственную грамматику управления.

---

# Короткий принцип для следующих экспериментов

Перед интеграцией новой странной UX-идеи стоит сначала назвать primitive:

```text
новое semantic Action?
новый Input?
новая Projection?
новый continuous Value?
новый Feedback profile?
новый Sequence provider?
новый portable representation?
```

И только потом давать ей место в core.

Цель остаётся прежней:

> **Один мир данных. Много способов его видеть. Несколько равноправных способов
> управления — обычный UI, hotkeys и motor layer — поверх одних semantic actions.**
