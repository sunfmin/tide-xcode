# 0015 · The target's platform picks the host

Accepted 2026-12-13. Felix, control session: “这个不是快速开发反馈和高保真画面评审两个区别。如果做 iOS 的话，一定要用 iOS host.如果做 Mac 的话，用 Mac 的 host。” This supersedes any split by speed or review phase. Codex, for Felix, chose to build the iOS host as an adapter behind the host's commands. Claude built it for him.

## Decision

The iOS host draws iPhone and iPad targets, and the macOS host draws macOS targets, at every stage, development included. When a target's host cannot run, that target stops with the fix. The other host never stands in, and neither does a simulator or a virtual machine.

## The iOS host

`IOSHost` builds the prototype's library and the iOS host's app, `tide-ios-host`, for iOS with SwiftPM. It signs both for development with the host's credentials (`apple-dev-signing`) and a team profile on the Mac that lists the Mac. Each signing imports the identity into a keychain of its own, outside the search list, and deletes the keychain after. The app runs as an iOS app on a Mac with Apple silicon. iOS's UIKit and SwiftUI draw each session's production view in a `UIHostingController`, in a window of its own.

The app answers the macOS host's commands over its stdio, two named pipes. It is sandboxed, so the Mac side writes its captures. A reload rebuilds, signs and relaunches the app, then opens each session again on its run. A run is kept where the new state reads it, else reset with the reason. No new code is loaded into a running app.

## Limits

The app measures its runtime at launch (`HostRuntime`). The device idiom is iPad. An iPhone variant is a compact-width, phone-idiom trait override on its window. Text styles do not grow with the text size, so an xxxLarge capture is marked pending on a device. The screen is the Mac's, and there is no safe area, status bar or software keyboard. Each capture lists these.

[Moonlight protocol ADR 0006](https://github.com/sunfmin/moonlight-protocol/blob/main/docs/adr/0006-target-and-runtime.md) asks for a runtime on the device itself. Until a device runs them, these captures satisfy no iPhone or iPad target.
