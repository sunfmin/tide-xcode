# 0070 · iPhone Duo is drawn folded, and unfolded as a window on its outer display

Accepted 2026-12-18, Claude for Felix. Apple's screenshot specifications, read 2026-12-17, take iPhone Duo's outer display at 1398 × 2034 and its inner one at 2007 × 2853, and say: "Starting in April 2027, screenshots will be required for any app using the iOS 27.1 SDK or later". It amends [ADR 0025](0025-simulator-captures.md) and [ADR 0043](0043-trimmed-simulators.md).

## Decision

Every iOS app's evidence and store screenshots hold two more displays: `iphone-duo-outer`, 466 × 678 points, compact width, and `iphone-duo-inner`, 669 × 951, regular width, as a regular-width iPad's. Their variants name the device `iPhone Duo`, which runs iOS and draws on the iOS host (fixtures/platforms.json), in kept simulators of its own, `tide-xcode iPhone Duo` and its twin: the Duo's device type runs only on runtimes that list it, so they are made on the newest of those.

No simulator unfolds. The outer variant is the outer display itself, its bars on the side as the device stands them. The inner one is a 669 × 951 window at regular width on the outer display, and each capture of it says so. Its bars stand across, as the inner display's do in portrait; its split view lays the starter's sidebar over the pane, which the device may not.

Until App Store Connect requires them, from 2027-04-01, a gap in their screenshots is `advised`, not `blocking`; from that day it blocks, with no change here. No flow's approval waits for their captures: the inner one is drawn as no device shows it, and `review` judges both from the evidence.

A project made before this host draws no Duo variant: its own `TideScene` refuses the device. Those variants are left `uncovered`, naming `upgrade`, and every other is drawn.

## No fold found

Looked for 35 minutes, on Xcode 27.3 and iOS 27.3. The inner display stays black with `simctl io <udid> screenConfig --display=3 power on` and `--display=1 power off`. `simctl` has no posture command, and Xcode ships no Simulator.app. SimulatorKit, CoreSimulator and DeviceHub name no hinge, fold or posture. iOS 27.3's SpringBoard does: `com.apple.springboard.sbdisplay.service` answers `swapDisplayWithOptions:completion:` and `replayHingeSamplesWithOptions:path:completion:`, to an entitled client only, and the runtime ships no client of it.

## Measured

2026-12-18, a new iOS and iPadOS starter app, English, on a busy host: 0.1.94 drew 104 captures in 56 and 57 s; this, after `upgrade`, 208 in 87 and 86 s. So the Duo doubles an iPhone and iPad app's captures and adds about 30 s a run warm, and 48 s more the first time, booting its simulator. `failing` stayed empty: the starter's scenarios hold their expectations on both displays.

## Rejected

Waiting for a fold: the outer display draws natively, and the inner one's size class and room are what the review needs.

Requiring the Duo's approval: an owner's review in progress would reopen for the Duo's variants, one of them a picture no device shows.

## Amended

[ADR 0071](0071-iphone-duo-unfolds-in-its-simulator.md), the same day, answers "No fold found": the iOS host's app unfolds its simulator through SpringBoard, and the inner display is drawn on itself, no longer a window on the outer one.
