# Конфигурация Pie в NotLight

Pie специально сделан data-driven. `AppActionRouter` по-прежнему владеет тем, **что реально делает команда**, а эти файлы описывают только язык управления: какие стабильные actions видны, в каком контексте и где они расположены.

- `actions.json` — ключ локализации, иконка, порядок дочерних действий, стиль sub-pie и правила доступности.
- `contexts.json` — корневой layout для каждого `InteractionContext.Surface`.

Корневые слоты фиксированы по часовой стрелке от севера:

`0 = N`, `1 = NE`, `2 = E`, `3 = SE`, `4 = S`, `5 = SW`, `6 = W`, `7 = NW`.

Для SIDE/HALF порядок элементов задаётся порядком `children` в `actions.json`, поэтому для экспериментов с моторной памятью достаточно переставлять строки в массиве — core-код и router менять не нужно.

Пользовательский текст сюда хардкодить не надо. `label_key` должен ссылаться на `localization/core/ru.json`. Таким образом расположение команд редактируется отдельно от текста и остаётся совместимым с общей системой локализации.

Отдельный surface `resource_preview` используется поверх просмотра ресурса и может независимо настраивать свои быстрые действия (play/pause, PDF-навигацию, SHA, закрытие).

Динамические данные не записываются в layout. Например, `dynamic_children: "recent_boards"` означает, что положение/стиль группы задаёт конфиг, а конкретные 1–5 досок приходят из текущего `InteractionContext`.

Сейчас известны правила `availability`:

- `recent_boards`;
- `selected_resource`;
- `selected_resource_hash`;
- `selected_module`;
- `board_selection`;
- `board_primary_media`;
- `resource_preview_playback`;
- `resource_preview_pdf_previous`;
- `resource_preview_pdf_next`;
- `resource_can_add_to_board`;
- `spatial_selected_resource`.

Глубина намеренно ограничена: `Pie → sub-pie/half-pie → action`. Вложенные sub-pie внутри sub-pie считаются ошибкой конфигурации.

`AppActionCatalog.reload_definitions()` можно использовать в developer/debug-сценарии для перезагрузки этих файлов. Неудачная hot-reload попытка не выбрасывает последнюю валидную конфигурацию.

## Граница конфигурации

JSON остаётся удобным форматом для ручных экспериментов, но внутри runtime значения `availability`, `label_policy`, `dynamic_children` и `submenu_style` сразу переводятся в строго типизированные enum. Неизвестное значение делает новую конфигурацию невалидной; при hot reload продолжает использоваться последняя валидная версия.

Конфигурационные JSON явно добавлены в `export_presets.cfg`, поэтому data-driven Pie не зависит от запуска проекта только из редактора.

## Параметры жестом

Pie-команда не обязана всегда завершаться бинарным действием. `spatial.adjust_scroll_speed` — первый эксперимент с типизированным аргументом: action открывает переиспользуемый `GestureValueOverlay`, а итоговое значение всё равно записывается в один `AppSettingsStore`. Обычный HSlider в Spatial Library и жестовый value-control поэтому никогда не имеют независимых состояний.
