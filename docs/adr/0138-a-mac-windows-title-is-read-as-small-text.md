# 0138 · A Mac window's title is read as small text, and a dark bar is the app's own

Accepted 2026-12-23. Claude, for Felix, from the trial of Ummira, whose window went back to the system's white bar over a terracotta floor. It adds to [ADR 0127](0127-a-mac-windows-title-bar-is-its-contents.md).

## Measured

A live `WindowGroup` window drawn active, macOS 27.3, on `#A0472B`, the bar's background hidden or that color:

| Asked in light | Title | Back |
|---|---|---|
| `toolbarColorScheme(.dark)`, for `.windowToolbar` or for none named | `#180B07`, 3.15:1 | dark on pale glass |
| `preferredColorScheme(.dark)` | `#F0E3DF`, 4.88:1 | light on dark glass, the content's colors dark too |
| the title bar's view given the dark appearance | `#F0E3DF`, 4.88:1 | light on dark glass |

In dark each reads as the last row. The last holds from one screen to the next, after a resize and after a change of appearance. A toolbar button with `keyboardShortcut` or `disabled` on it keeps the window's appearance, live and captured, unless it is given the dark `colorScheme` itself.

## Decision

The capture draws the title as a live window does: `toolbarColorScheme` changes nothing, and the appearance the content gives the title bar's own view is kept. `help layout` gives that view the dark appearance over a ground dark in light.

The host reads the window's title with its font, AppKit's semibold 15 pt, so `contrast` holds it to 4.5:1. Before, its size was not told, and a title between 3:1 and 4.5:1 was counted under `unjudged` alone.

`script_size` leaves the Mac window's title out: macOS sets it at one size in every script, and no app draws it larger.

## Rejected

The window's close button, two views down from that bar: a live window has it and the host's has none. AppKit asks the window for it at every layout of the bar, so a stand-in would be in every capture.

## Limits

The snippet finds the title bar's view by AppKit's name for it, which no one promises: a macOS that changes it leaves the title dark, and `contrast` tells. A window in full screen was not measured.
