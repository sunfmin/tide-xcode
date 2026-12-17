# 0079 · iPhone Duo's sidebar glass is the system's

Accepted 2026-12-18, Claude for Felix, after a trial (Grybai, on tide-xcode 0.1.98) had 85 of a review's 98 warnings `off_token` on one dark grey, #383D40: the stock sidebar of a `NavigationSplitView` on iPhone Duo's inner display, and every row on it. It extends [ADR 0036](0036-ios-host-linked-with-its-sdk.md).

## Decision

iPhone Duo unfolded is an iPhone at regular width, and its split view's sidebar is glass as an iPad's is: its column, its list and the rows that only show the glass carry no `background`, and a row or a column the app fills keeps its color.

An iPad draws that glass behind the column's own view, so drawing the view alone leaves it out. On the iPhone idiom UIKit draws it inside the view, as a visual effect's background (`_UIVisualEffectBackgroundView`) under the app's content. The host leaves that layer out of what the column draws, so the glass reads as clear in both.

A List's selected row on that glass is drawn the same way, on either device, so its grey under the row's content (#CED2DC on an iPad, #EBEBEB on the Duo, in light) is no `background` either: the system's selection, as [ADR 0076](0076-a-lists-selection-is-the-systems.md) has it. A row the app fills keeps its color.

## Rejected

Reading the glass's color by value: dark #383D40 and light #FFFFFF, and an app's own fill of either would pass. Keying the exemption to the iPad: the Duo's sidebar is the same.

## Limits

The layer is found by UIKit's private class name, measured on iOS 27.2's iPhone Duo simulator; a later iOS that renames it brings the warnings back, and the sidebar test in light and dark is the check.
