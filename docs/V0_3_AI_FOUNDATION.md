# NotLight 0.3.0-dev — AI Foundation (v40_54)

Experimental source update based on v40_53 Render & Ink. Existing board format,
render algorithms, installers and all original dependencies are retained. The
AI overlay is optional and lazily created. No model or additional runtime is
installed by NotLight. This is a developer preview, not a verified stable release.

## Быстрый старт: LM Studio

1. Распакуйте архив поверх предыдущего проекта (предварительно сделайте резервную
   копию). Откройте проект в Godot 4.4.1 и запустите главную сцену.
2. В LM Studio скачайте/загрузите обычную инструкционную модель для чата. Откройте
   Developer (Local Server в некоторых версиях) и нажмите Start server. По
   умолчанию сервер слушает localhost:1234; не включайте доступ из локальной сети,
   если он не нужен. Для OpenAI-compatible API используйте `/v1`.
3. В NotLight откройте доску. Кнопка AI в верхней панели открывает боковую панель;
   Ctrl+J открывает компактное окно возле указателя, Ctrl+Shift+J — боковую панель.
   Кнопка ⇆ переключает расположение того же диалога. Esc закрывает окно, когда
   оно владеет вводом. Ctrl+Enter отправляет вопрос.
4. В настройках подключения (шестерёнка) оставьте `http://127.0.0.1:1234/v1`.
   Нажмите «Модели». Выберите загруженную чат-модель в списке или введите точный
   идентификатор вручную. API-ключ для стандартного локального LM Studio обычно
   не нужен; если вы включили авторизацию, укажите токен в поле ключа.
5. В режиме «Обычный чат» спросите что-нибудь. Контекст по умолчанию выключен.
   Для вопроса по доске выберите «Выделение», «Видимая область» или «Выборка доски».
   Кнопка «Контекст» позволяет увидеть текущий JSON-снимок до отправки. Отправка
   формирует свежий снимок, поэтому последующие изменения будут учтены.
6. Для создания объектов выберите «Предложить объекты» и попросите, например:
   «Создай объяснение квадратного уравнения x² − 4 = 0, две формулы и связи между ними».
   В панели отображается содержание плана, на доске — рамки расположения. Нажмите
   «Применить» только после проверки. Ctrl+Z и Ctrl+Shift+Z работают через обычную
   историю доски (если текстовое поле не владеет фокусом). Обычный ответ можно
   перенести на доску кнопкой «На доску» с таким же предпросмотром.

Официальная справка: https://lmstudio.ai/docs/developer/core/server и
https://lmstudio.ai/docs/developer/openai-compat .

### Другие подключения

- Другие OpenAI-compatible серверы поддерживаются через базовый адрес API и ID модели.
  Например, совместимый локальный сервер на loopback с другим портом.
- Для удалённых API используется HTTPS; обычный HTTP разрешён только для
  `localhost` и `127.0.0.1`. Переадресации отключены. IPv6 и HTTP по LAN пока не поддержаны.
- Для OpenAI Chat Completions: `https://api.openai.com/v1`, API key, точный ID модели.
  Доступность модели и стоимость определяются вашим API-аккаунтом; подписка ChatGPT
  не заменяет API-ключ. Не все модели/провайдеры поддерживают одинаковые поля запроса.
- URL и модель сохраняются в `user://notlight_ai_connection.cfg` после выбора модели
  или успешного начала запроса. API-ключ не записывается туда и живёт только в памяти
  приложения. При смене адреса ключ очищается. После перезапуска ключ нужно ввести снова.

## Architecture

- `NotLightAiProvider`: bounded, asynchronous native HTTPRequest adapter. The
  response is JSON; no redirects, maximum body 1 MiB, model discovery timeout 20 s,
  generation timeout 180 s. Cancelling discards the client request, but the server
  may continue its own inference. Requests are not made implicitly.
- `NotLightAiContext`: read-only snapshots, no files or screenshots. Text and
  LaTeX, object IDs/types/geometry, titles of supported media and links between
  included objects. Board sampling uses existing packed transform IDs, viewport
  uses the spatial index. Up to 60 entities, 1,600 scanned IDs per pass, up to 1,800
  characters of content per entity and a 16,000-character entity JSON budget,
  with up to 80 link records in addition. This is a bounded sample, not a full
  semantic search or a guarantee of complete board awareness.
- `NotLightAiPlan` / `NotLightAiItem`: strict create-only JSON protocol
  `notlight.board.create.v1`; at most 12 objects, 20 links, 1,800 characters per
  object and 9,000 total characters. Only text and LaTeX are accepted; links use
  zero-based indices of new objects. No arbitrary commands, scripts, existing
  entity edits, deletions, filesystem access or automatic execution. Layout uses
  existing text sizing and spatial collision queries, with estimated formula
  sizes refined by the normal formula renderer. If space is occupied at apply,
  the plan is repositioned and requires another confirmation.
- `NotLightAiCreateCommand`: typed child commands through BoardSession history,
  batched runtime notifications; reverse-order rollback/undo and stable IDs for
  redo. No new board schema or per-object AI nodes.
- `NotLightAiPreview`: single non-interactive geometry overlay, active only for a
  pending plan. Full object contents are displayed in the panel, not typeset in
  the temporary rectangles.
- `NotLightAiPanel`: shared transient chat UI; 12 recent messages / 16,000 history
  characters, 4,000-character user prompt, context scope and endpoint shown.
  Board switch/close invalidates pending requests and plans. Changing scope,
  endpoint, model or secret clears the dialogue. Normal chat history is not saved
  to the board. Plan mode makes a separate request, does not send prior dialogue.
- BoardScreen/NativeBoardView: explicit input ownership for AI controls; no changes
  to v40_53 render or ink algorithms. AI is not an autoload.

## Privacy and limitations

The selected provider receives your question, current explicitly selected board
context, and (in normal chat) recent messages. Prior answers may themselves contain
information from earlier selections in the same scope. Clear the conversation
before sending a question you want isolated. A local endpoint is not a guarantee
that the server itself never forwards data. A cloud endpoint can incur costs and
retain data under its own policies. Context is untrusted reference data; the model
can still hallucinate or obey malicious text, so plans always require approval.

This iteration intentionally does not implement native streaming token-by-token,
autonomous tool loops, OCR/vision/PDF content extraction, RAG, persistent chat,
provider-specific Anthropic/Gemini APIs, integration with the existing Math
Contract, or Pie action rearrangement. Chat generation runs asynchronously but
full text is displayed on completion. The generated mathematical expressions
are not automatically verified by SymPy. Some small local models may fail to
produce valid JSON; the app rejects the plan and leaves the board unchanged.

## Testing

Run source checks as usual: `python -B -m pytest -q -p no:cacheprovider`,
`python tools/validate_localization.py`, `python tools/validate_project.py`,
`python tools/validate_release_compliance.py`.

With Godot 4.4.1 installed, run after importing the project:

```
godot --headless --path . --script res://tools/notlight_ai_smoke_test.gd
godot --headless --path . --script res://tools/render_motion_smoke_test.gd
```

Both tests are now invoked in `tools/build_windows.ps1` before export. The AI smoke
covers endpoint validation, model/response parsing, scope, plan schema, creation,
connector endpoints, undo/redo and initial panel construction. The current build
was prepared in an environment without a runnable Godot or LM Studio, so these
runtime checks and the GUI/network integration have not been executed there.

For deterministic manual UI/network testing without any LLM or API bill, run:

```
python tools/ai_mock_server.py --port 1235
```

Connect NotLight to `http://127.0.0.1:1235/v1`, choose `notlight-mock` and leave the
key empty. Chat returns a fixed response; proposal mode returns a fixed text/formula
plan with two connections. This is a test fixture, not an actual neural model.

Manual checklist: open both modes; model discovery; ordinary and selected-context
chat; wrong endpoint/invalid key; cancel; resize; board movement while chat is open;
keyboard isolation; create, reject, move preview when occupied, apply, undo, redo,
save/reopen; switch boards during a request; switch all four languages; regression
check zoom/drawing; restore the real LM Studio endpoint after mock testing.
