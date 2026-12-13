# 0017 · The iOS host

Accepted 2026-12-13. [ADR 0016](0016-target-host.md) holds Felix's rule that the target platform picks the host; this is the host it asks for iPhone and iPad. Codex, for Felix, chose to build it as an adapter behind the host's commands. Claude built it for him.

## Decision

The iOS host draws iPhone and iPad variants alone and refuses a Mac one, naming the macOS host. Without its signing credentials it stops with the fix, and no other host stands in for it.

## How it runs

`IOSHost` builds the prototype's library and the iOS host's app, `tide-ios-host`, for iOS with SwiftPM. It signs both for development with the host's credentials (`apple-dev-signing`) and a team profile on the Mac that lists the Mac. Each signing imports the identity into a keychain of its own, outside the search list, and deletes the keychain after. The app runs as an iOS app on a Mac with Apple silicon. iOS's UIKit and SwiftUI draw each session's production view in a `UIHostingController`, in a window of its own.

The app answers the macOS host's commands over its stdio, two named pipes. It is sandboxed, so the Mac side writes its captures. A reload rebuilds, signs and relaunches the app, then opens each session again on its run. A run is kept where the new state reads it, else reset with the reason. No new code is loaded into a running app.

## Limits

The app measures its runtime at launch (`HostRuntime`). The device idiom is iPad. An iPhone variant is a compact-width, phone-idiom trait override on its window. Text styles do not grow with the text size, so an xxxLarge capture is marked pending on a device. The screen is the Mac's, and there is no safe area, status bar or software keyboard. Each capture lists these.

[Moonlight protocol ADR 0006](https://github.com/sunfmin/moonlight-protocol/blob/main/docs/adr/0006-target-and-runtime.md) asks for a runtime on the device itself. Until a device runs them, these captures satisfy no iPhone or iPad target.
