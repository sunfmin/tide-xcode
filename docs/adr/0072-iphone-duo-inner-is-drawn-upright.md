# 0072 · iPhone Duo's inner display is drawn upright, 951 × 669

Accepted 2026-12-18, Claude for Felix. It amends [ADR 0070](0070-iphone-duo.md), whose inner display was 669 × 951, and follows [ADR 0071](0071-iphone-duo-unfolds-in-its-simulator.md), which unfolds the simulator either way.

## Decision

`iphone-duo-inner` is 951 × 669 points, the device upright as it opens; its store screenshot 2853 × 2007, which App Store Connect takes as it takes 2007 × 2853. The starter's split view stays as it is: there it stands beside the pane. `help design` says what the device does on its side, 669 × 951: the sidebar lies over the pane or hides behind its button, as an iPad's in a narrow window.

## Measured

2026-12-18, Xcode 27.3, iOS 27.3, a new iOS starter, the simulator unfolded, its `list-loaded`, `detail` and `add-item` at 669 × 951, light, `large`:

- as the starter is: the pane alone, the sidebar hidden; `list-loaded` and `add-item` show "No Item Selected", no list and no sheet;
- with its `UISplitViewController` at `preferredSplitBehavior = .tile`, reached as the starter reaches its sidebar's maximum: `detail` shows the sidebar over the dimmed pane, the others the pane alone;
- with `.tile` and `preferredDisplayMode = .oneBesideSecondary`: the pane alone in all three.

UIKit does not tile at 669 pt, whatever the app asks of it. At 951 × 669 the list stands beside the opened item.

## Rejected

Tiling the starter at 669 × 951: UIKit refuses it, above.

Keeping 669 × 951 and saying so: every app's inner screenshots would show an empty pane where its list belongs.
