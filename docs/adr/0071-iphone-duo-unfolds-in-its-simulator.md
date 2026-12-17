# 0071 · iPhone Duo unfolds in its simulator, through SpringBoard

Accepted 2026-12-18, Claude for Felix. It amends [ADR 0070](0070-iphone-duo.md), whose "No fold found" it answers.

## Decision

The iOS host's app unfolds its iPhone Duo simulator for an `iphone-duo-inner` variant and folds it for an `iphone-duo-outer` one, before it draws, so each is drawn on its own display: the inner one natively, its capture no longer a window on the outer display. It asks SpringBoard itself (`Hinge`): SpringBoardServices' `SBSDisplayToolService`, whose `swapDisplayWithSettings:completionHandler:` SpringBoard's `SBDisplayToolService` answers to a client holding the entitlement `com.apple.springboard.sbdisplay.service`. The simulator's app holds it in its `__TEXT,__entitlements` section, as Xcode gives a simulator's app its entitlements (`runtime/Sources/tide-ios-host/Simulator.entitlements`, linked by `IOSHost`). A capture whose simulator did not unfold, on an iOS without that service, still says it is a window on the outer display.

The sweep names a hinge position, so it is idempotent: open for the inner display, closed for the outer, 0.6 s each. It names the device's orientation too: the inner display, 951 × 669 points as the device stands upright, stands 669 × 951 with the device on its left side, and the outer one 466 × 678 upright.

## Measured

2026-12-18, Xcode 27.3, iOS 27.3, a scratch iPhone Duo simulator. SpringBoard checks the entitlement named above (the string `swapDisplayWithOptions:completion:` asks `hasEntitlement:` of). A client with it in `__TEXT,__entitlements` is answered; one signed `codesign --entitlements` is not launched, `simctl spawn` refusing it ("Security policy issue"). A sweep took 1.22 to 1.29 s from the call to its reply; `simctl io screenshot --display=3` then showed the inner display, 2853 × 2007 px, the app's scene on a screen of 951 × 669, regular width; turned, 2007 × 2853 and 669 × 951. A sweep of 0 s (SpringBoard's "yoink") left the inner display black. A sweep to where the hinge is turns nothing.

The settings are `{qdqqBqdd}`: a mode left 0, the duration, the orientation (`UIDeviceOrientation`), the hinge profile (0, the selected one), whether the reply waits for the sweep, whether a position is given, the position (0 closed, 1 open), and an unused field. `SBFDisplayToolSwapSettingsFromArguments` parses SpringBoard's own arguments (`SBFDisplayToolSwapSettingsUsageDescription()` prints them) into another layout, so they are filled by hand.

## The starter's split view on the inner display

Drawn natively, a `NavigationSplitView(columnVisibility: .all)` with `.balanced`, its sidebar the default width or 240 pt: on the inner display upright, 951 × 669, the sidebar stands beside the pane; turned, 669 × 951, it lies over the pane, the pane dimmed behind it, as an iPad's in portrait. The device tiles where it is unfolded and held as it was folded, and the 669 × 951 capture Apple's specifications ask for shows the overlay a device shows too.

## Rejected

A client of its own, spawned in the simulator by `simctl spawn`: one more product to build and keep for the simulator, and the host would fold the device behind its app's back; the app knows its screen and the variant it draws.

A sweep of 0 s: SpringBoard's instant path left the inner display black.
