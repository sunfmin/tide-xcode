# 0073 · A session folds, its run and view kept

Accepted 2026-12-18, Claude for Felix. It builds on [ADR 0071](0071-iphone-duo-unfolds-in-its-simulator.md), which folds the Duo only between sessions.

## Decision

A flow folds or unfolds an iPhone Duo within one session. The host's `variant` command takes a project's own variant whole (`store`), as `open` does. The session is then shown on the other display, its run, presentation and view kept, and in a simulator `Hinge` sweeps it there. Over WebDriver it is tide-xcode's own `POST /session/<id>/tide-xcode/fold`, `{"variant": …}`. It is refused for a variant of another device, locale, appearance or text size: Select shows those. The generation stays, so a handle still finds its control where that control is shown.

A scroll place kept is the presentation's scroll target. A list made anew, as a split view is when it is shown again, scrolls to it as it appears.

The starter's split view shows its sidebar again when it appears. Collapsed at compact width, it leaves its columns detail-only, and unfolded, the list would stay hidden.

## Measured

2026-12-18, Xcode 27.3, iOS 27.3, the kept simulator `tide-xcode iPhone Duo`. The starter's `list-many` was drawn on the inner display at 951 × 669, with `item-third` opened and the list scrolled to `item-20`. It was then folded to 466 × 678 and unfolded again. Each of the three captures is drawn on its own display, with no approximation saying otherwise, and shows the opened item's title. Unfolded again, `item-20` is at [80, 86, 164, 44] points, as before the fold. Without the starter's change, unfolded again, the list was not shown. Three runs passed, the test taking 24 to 34 s.

On its side, 669 × 951, the split view lays the list over the item, and opening an item hides it: no place shows there to keep.

## Rejected

A step of the scenario's (`Step`): a scenario is drawn once, at its end, in each variant, and a fold changes the variant.
