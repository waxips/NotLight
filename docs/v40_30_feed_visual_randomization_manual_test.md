# v40.30 Feed visual / loop / shuffle smoke test

This pass specifically covers the runtime problems observed after v40.29. It does not broaden Feed scope.

## High-contrast chrome

- Open Feed on a very dark video and on a very bright video.
- The bottom transport bar must remain immediately readable: Exit, Play/Pause, Sound, volume, title, status, time, queue position and seek bar.
- The right-side Like and Share actions are icon-only. There is no `Like` / `Share` caption under either icon.
- The unliked heart and Share SVGs are bright white inside opaque dark circular controls with a visible border/shadow.
- Liking from UI, Pie or double-LMB switches to a filled red heart. Unlike restores the outlined white heart.
- Double-LMB heart feedback is red and never changes the current Feed item.

## Per-video loop

- Let several short videos reach their end without touching mouse, keyboard or trackpad.
- Every video restarts from 0 and keeps playing.
- End-of-stream must never call Feed next/previous and must never change the queue position.
- Wheel, vertical pan, Down/PageDown and Up/PageUp still change videos explicitly.

## Fresh queue on every opening

- Use at least four Video Resources.
- Open Feed, record the full order by scrolling through one complete cycle, then close it.
- Repeat at least six times.
- Each open reseeds from wall-clock microseconds + monotonic microseconds + instance/open entropy.
- Consecutive opens must never expose the exact same full order when at least two videos exist; if a random shuffle happens to reproduce it, the queue rotates to another start/order.
- Closing Feed still persists no viewing position/history.

## Closed-loop navigation

- Scroll forward through the final item. It wraps to the first item of that opening's queue.
- Scroll backward from the first item. It wraps to the final item.
- End-of-video looping is independent from this queue wrap.
