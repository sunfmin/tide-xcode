# 0071 · iPhone Duo unfolds in its simulator, through SpringBoard

Accepted 2026-12-18, Claude for Felix. It amends [ADR 0070](0070-iphone-duo.md), whose "No fold found" it answers.

## Decision

The iOS host's app unfolds its iPhone Duo simulator for an `iphone-duo-inner` variant and folds it for an `iphone-duo-outer` one, before it draws, so each is drawn on its own display. A capture whose simulator did not unfold still says it is a window on the outer display.

It asks SpringBoard itself (`Hinge`): SpringBoardServices' `SBSDisplayToolService`, whose `swapDisplayWithSettings:completionHandler:` SpringBoard answers to a client holding `com.apple.springboard.sbdisplay.service`. The app holds it in its `__TEXT,__entitlements` section, as Xcode gives a simulator's app its entitlements (`Simulator.entitlements`, linked by `IOSHost`).

Each sweep names a hinge position, open or closed, so one to where the hinge is does nothing; and an orientation: the inner display is 951 × 669 points with the device upright, 669 × 951 with it on its left side; the outer one 466 × 678 upright.

## Measured

2026-12-18, Xcode 27.3, iOS 27.3. SpringBoard checks that entitlement. A client holding it in `__TEXT,__entitlements` is answered; one signed `codesign --entitlements` is not launched by `simctl spawn` ("Security policy issue"). A sweep of 0.6 s replied in 1.22 to 1.29 s; the app's scene was then on the inner display, 951 × 669, regular width, or turned, 669 × 951. A sweep of 0 s left the inner display black.

The settings are `{qdqqBqdd}`: a mode, 0; the seconds; the orientation (`UIDeviceOrientation`); the hinge profile, 0; whether the reply waits; whether a position is given; the position, 0 closed, 1 open; an unused field. `SBFDisplayToolSwapSettingsFromArguments` fills another layout, so they are filled by hand.

## The starter's split view, unfolded

`NavigationSplitView(columnVisibility: .all)` with `.balanced`, drawn natively: at 951 × 669 the sidebar stands beside the pane; at 669 × 951, the size Apple's screenshots ask for, it lies over the dimmed pane, as an iPad's in portrait, with the default sidebar and with one of 240 pt.

## Rejected

A client of its own, spawned by `simctl spawn`: one more product to build for the simulator, folding the device behind the app's back, which alone knows its screen and the variant it draws.
