# 0070 · iPhone Duo is drawn folded, and unfolded as a window on its outer display

Accepted 2026-12-18, Claude for Felix. Apple's screenshot specifications, read 2026-12-17, take iPhone Duo's outer display at 1398 × 2034 and its inner one at 2007 × 2853, and say: "Starting in April 2027, screenshots will be required for any app using the iOS 27.1 SDK or later". It amends [ADR 0025](0025-simulator-captures.md) and [ADR 0043](0043-trimmed-simulators.md).

## Decision

Every iOS app's evidence and store screenshots hold two more displays: `iphone-duo-outer`, 466 × 678 points, compact width, and `iphone-duo-inner`, 669 × 951, regular width, as a regular-width iPad's. Their variants name the device `iPhone Duo`, which runs iOS and draws on the iOS host (fixtures/platforms.json), in kept simulators of its own, `tide-xcode iPhone Duo` and its twin: the Duo's device type runs only on runtimes that list it, so they are made on the newest of those.

No simulator unfolds. The outer variant is the outer display itself. The inner one is a 669 × 951 window at regular width on the outer display, and each capture of it says so, and that the system lays its bars out as folded.

Until App Store Connect requires them, from 2027-04-01, a gap in their screenshots is `advised`, not `blocking`, and no flow's approval waits for their captures; from that day both do, with no change here. `review` judges them from the evidence all along.

## No fold found

Looked for an hour at most, on Xcode 27.3 and iOS 27.3. The inner display stays black with `simctl io <udid> screenConfig --display=3 power on` and `--display=1 power off`. `simctl` has no posture command, and Xcode ships no Simulator.app. SimulatorKit, CoreSimulator and DeviceHub name no hinge, fold or posture. iOS 27.3's SpringBoard does: `com.apple.springboard.sbdisplay.service` answers `swapDisplayWithOptions:completion:` and `replayHingeSamplesWithOptions:path:completion:`, to an entitled client only, and the runtime ships no client of it.

## Measured

FILL

## Rejected

Waiting for a fold before drawing the Duo at all: the outer display draws natively, and the inner one's size class and room are what the review needs. Where the bars stand unfolded is what it may miss, and it says so.

Requiring the Duo's approval now: an owner's review in progress would reopen for 16 more variants a scenario that Apple does not yet require.
