# 0016 · The target platform picks the host, at every stage

Accepted 2026-12-13. Felix, control session: “这个不是快速开发反馈和高保真画面评审两个区别。如果做 iOS 的话，一定要用 iOS host.如果做 Mac 的话，用 Mac 的 host。” It amends ADRs 0002, 0007, 0010, 0011 and 0014, which let a macOS host draw every platform with approximations. [moonlight-protocol ADR 0006](https://github.com/sunfmin/moonlight-protocol/blob/main/docs/adr/0006-target-and-runtime.md) records it for the profile.

## The rule

A variant's platform alone picks its host. iOS and iPadOS need an iOS host and macOS the Mac host. [fixtures/platforms.json](../../fixtures/platforms.json) holds the table, read by the Swift and MoonBit tests. A size, name, label, phase, setting, slow result or available host never moves a variant. A missing host stops its platform with the remedy, and nothing falls back, in development either. A device no table names is refused, and so is a platform the project does not target.

## Enforced

The macOS host refuses every non-Mac variant in its sessions, its library's render, captures and store shots. Previews, the dev loop, scenarios, review, WebDriver, recording, replay, measure, hot reload and exports inherit it.

A catalog run draws its own host's variants and names the rest `uncovered`, so a mixed project keeps each host's results. Captures name their platform and host. Each is refused unless its frame has its variant's size and appearance; nothing is cropped or resized. macOS takes no [Dynamic Type](https://developer.apple.com/documentation/swiftui/environmentvalues/dynamictypesize), so a Mac variant keeps `large`.

Each host's run writes its own captures manifest. `inspect --captures` takes one per host: a variant one host's manifest names `uncovered` is no gap when its own host's manifest captured it, and two manifests of one host, or one of several naming none, are refused.

## Wired

Every run over a project's scenes is partitioned by the hosts its platforms need: `release screenshots`, `upgrade --replay` and `measure` run each host apart, and `webdriver --platform` serves one host's variants. `tide-host captures`, `screenshots` and `replay` go through the commands both hosts answer. A screenshot counts only when its record names its own host. Codex chose, for Felix, to land this before every consumer is ready; [ADR 0017](0017-ios-host.md) holds the host.

## Old evidence

A mobile capture another host drew, or naming none, is historical even when its PNG is approved: it opens no flow and passes no review. An iPhone or iPad store screenshot is a blocking gap until an iOS host draws it, whatever file sits at its path. Mac verdicts on unchanged images still hold.

Amended 2026-12-13 by [ADR 0017](0017-ios-host.md), Felix: "Mac 上的 iOS host 算数".

## Measured

On todo-tide afcfa72 on the Studio: AppKit drew the 18 iPhone captures of a 393×852 pt request at 786×1760 px. The first row's text was 238 px wide in light and in dark xxxLarge.
