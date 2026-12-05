# NotLight interaction architecture (v39)

## Invariant

Input is not intent, intent is not action, and action is not feedback.
Conventional UI, keyboard shortcuts, Pie/marking gestures, and future interaction
surfaces are peers. None of them owns domain/business logic, and no input surface
is required to impersonate another one.

```text
Conventional UI / application hotkey
  -------------------------------------> shared semantic screen/domain action

Contextual / motor input
  -> InteractionContext
  -> AppActionInvocation
  -> AppActionRouter
  -> AppActionHandlerRegistry
  -> domain handler -------------------> shared semantic screen/domain action

shared semantic action -> feedback/presentation appropriate to the caller
```

The important convergence point is the semantic/domain action, not the Pie router.
This keeps conventional controls independent and fully supported while allowing a
full motor layer to exist beside them.

## Action handlers

`AppActionRouter` is intentionally a thin stable facade. Built-in action families
live under `scripts/interaction/handlers/` and implement `AppActionHandler`.
Adding a future action family (for example Feed or Formula Recognition) should
normally mean adding a handler and registering it, not extending one central
`match` block.

Handlers do not encode gesture geometry or Pie presentation. A conventional
button/hotkey does not need to manufacture an `AppActionInvocation`; it may keep
using the same underlying semantic screen/domain action directly.

## Surface providers

`InteractionSurfaceProviderRegistry` adapts concrete top-level surfaces to the
shared interaction layer. Hub and Board providers currently supply:

- global interaction availability;
- `InteractionContext` construction;
- `AppActionEnvironment` construction;
- result presentation.

A future Feed surface should add a provider instead of adding a new `elif
_current_screen is FeedScreen` branch to `AppRoot`.

## Configuration

Pie action identity and layout remain data-driven:

- `config/pie/actions.json` — labels, groups, availability and sub-pie contents;
- `config/pie/contexts.json` — root slots per interaction context.

Motor/presentation policy is now also data-driven:

- `config/interaction/motor.json` — Pie geometry/timing, binary decision geometry,
  and OFFICIAL/JUICE/ABSURD/WHY motion profiles;
- `config/interaction/gestures.json` — optional motor-layer trigger/cancel keys.

The eight-slot Pie grammar and typed semantic action IDs remain code invariants.
Configuration is validated before use. Runtime reload keeps the last valid
configuration instead of replacing it with a malformed edit.

Changing a Pie cell order should require editing only `contexts.json`. Changing
motor geometry/feel should require editing only `motor.json`. Changing the Pie or
binary-decision trigger should require editing only `gestures.json`.

## Future Formula OCR boundary

Formula recognition should remain a semantic action/provider family. A clipboard
screenshot used only for recognition does not need to become a Resource: the
recognition handler/service can consume a transient clipboard image, return LaTeX,
and send it through the existing Formula renderer. Importing/placing the image on a
Board is the explicit boundary at which it becomes persistent Library data.
