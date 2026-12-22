# 0127 · A Mac window's title bar takes what its content asks

Accepted 2026-12-22. Claude, for Felix, from a trial of Dudhiya, whose captures twice showed the reviewer a near-white band over the app's own ground that its window does not have. It adds to [ADR 0024](0024-mac-host-linked-with-its-sdk.md).

## Decision

SwiftUI gives a title bar what the content asks with `toolbarBackground` for `.windowToolbar` only in the windows it makes for an app (macOS 27.3). The macOS host reads what was asked from its hosting view, by reflection, and gives its own window the same: a clear bar where the background is hidden or a color, and that color across the bar unless hidden.

A macOS whose SwiftUI does not tell what was asked is named among the capture's approximations, and the bar is then the system's.

A scroll view's pocket is drawn only where the views over it leave it in view: that of a scroll view clipped at the bar's foot, nowhere.

## Consequences

A color asked for `.windowToolbar` and a hidden background are reviewed as the app shows them. What SwiftUI keeps is no public interface: a macOS that moves it turns the host's tests red.
