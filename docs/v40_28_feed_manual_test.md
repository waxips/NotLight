# v40.28 Video Feed manual UX smoke test

The Feed is deliberately an experimental 0.2 view over existing Video Resources. It stores no viewing history and must never mutate Board/Notes placement.

## Entry and full-screen ownership

- Open **Resource Library → Feed**. Feed covers the complete application viewport, including the normal Hub/Board chrome.
- Open Feed again from the Resource Library Pie. It must produce the same full-screen surface.
- From a Board, open the compact Resource Library and repeat both entry paths.
- Press `Space` over the Feed: the Feed Pie owns the context. It must not expose Board placement/teleport actions.
- Exit from the bottom **Exit** button and from the Feed Pie. The previous screen regains focus/input correctly.

## Queue semantics

- With 3+ Video Resources, open Feed several times. Each opening reseeds and creates a fresh shuffled queue; consecutive openings must not reuse the exact same full order when more than one video exists.
- Scroll down through every item. From the final item, one more navigation advances seamlessly to item 1.
- Scroll upward from item 1. It wraps to the final item.
- Closing and reopening does not resume a previous Feed position and does not persist viewing history.
- With exactly one video, playback works and navigation does not break.
- With no videos, show the localized empty state and a working Exit button.

## Playback and navigation

- Vertical mouse wheel and vertical trackpad pan move one item at a time with snap-like transitions.
- `Down/PageDown` and `Up/PageUp` navigate next/previous.
- Single LMB click toggles play/pause; double LMB likes the current Resource without also pausing it.
- `Left/Right` seek by five seconds; `M` toggles mute.
- Every Feed video loops itself indefinitely. Reaching the end must restart the current video and must never navigate to another Resource; queue navigation only happens from explicit user input.
- Horizontal, vertical, square and unusual-aspect videos remain fully visible while preserving aspect ratio.

## Ambient presentation

- Each current video uses its generated video thumbnail to derive the Feed ambient palette.
- Empty space around the fitted video is a dark color-derived gradient, never plain letterbox black.
- On first thumbnail availability, the ambient palette updates without resizing or jumping the video surface.

## Like persistence

- Like using the right-side icon-only heart, Feed Pie and double LMB. Unlike using the UI heart and Feed Pie. The unliked heart/share icons must remain bright white over every video; the liked heart must be visibly red and filled.
- Close/reopen Feed: liked state persists because it belongs to the Resource catalog.
- The liked heart badge appears in **Resource Library** and **Spatial Resource Library**.
- Board, Notes and unrelated Resource representations do not gain a like badge.

## Share

- The right-side Share button opens only copy-oriented Resource actions for the current video.
- Copy SHA-256 matches the Resource catalog hash.
- Copy Markdown/resource reference matches the existing Resource reference format.
- The Feed Pie exposes the same Resource reference group.
- No Share/Pie option places the video on a Board or teleports to Board content.

## Failure and compatibility paths

- A video that needs the existing compatibility playback pipeline shows the normal preparing state and eventually plays the compatible variant.
- Missing/failed decoder/compatibility work leaves the Feed responsive: navigation, Exit, Like and Share remain usable where applicable.
- If a queued Resource disappears while Feed is open, navigating to that stale ID rebuilds from the durable library rather than trapping the queue on a dead item.
