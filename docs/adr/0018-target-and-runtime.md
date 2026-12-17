# 0018 · The endpoint binds each session to a target and a runtime

Accepted 2026-12-13, so that Moonlight ([ADR 0007](https://github.com/sunfmin/moonlight/blob/master/docs/adr/0007-platform-provenance.md)) and trot-cli ([ADR 0012](https://github.com/sunfmin/trot-cli/blob/main/docs/adr/0012-scene-flows-bound-to-their-target.md)) can open sessions on tide-xcode's hosts. It amends [ADR 0011](0011-webdriver-endpoint.md). [ADR 0061](0061-declared-platforms-alone.md) amends it: a project is served on its own platforms alone.

## Decision

The endpoint serves Moonlight profile 1.3 (1.4 since [ADR 0027](0027-app-a-session-shows.md)) ([moonlight-protocol ADR 0006](https://github.com/sunfmin/moonlight-protocol/blob/main/docs/adr/0006-target-and-runtime.md), amended by [its ADR 0007](https://github.com/sunfmin/moonlight-protocol/blob/main/docs/adr/0007-compatibility-opt-in.md)), pinned at caf026e, which brings 1.1's wheel scrolling with it.

Status lists the host's runtime, as the host measured it at launch. The macOS host is `macos/mac` on device. The iOS host's app on a Mac is its idiom's platform on a `mac`, in compatibility mode, and Status lists it as the other platform the iOS host renders too: iPadOS and iOS, both on a `mac` in compatibility mode.

A session asking `moonlight:target` opens only on a runtime that satisfies it. Otherwise it is refused `target-unavailable`, naming the runtimes there are. The owner counts the iOS host on the Mac ([ADR 0017](0017-ios-host.md)), so a session for `ios/iphone` or `ipados/ipad` opens on it when its client accepts compatibility mode for that target, and is refused, naming that opt-in, when it does not. The session's runtime is then its target's platform on a `mac` in compatibility mode, for its whole life.

A session bound to a target shows only the variants of its target's device: it lists, opens and selects an iPad's for `ipados/ipad` and an iPhone's for `ios/iphone`, whatever runtime draws them, so no iPhone frame is captured or recorded as an iPad version. Select of another device's variant is refused `target-mismatch`, naming the target and the variant's device. A session bound to no target takes every variant its host draws. Which those are, and how each is named, is [ADR 0028](0028-variants-a-session-lists.md)'s.

## Observation

Every state carries its observation: the session's target, the runtime, the variant's text size, the scene's bounds, a frame scale of 2 and the host's approximations as limitations. Capture answers the frame's PNG, its SHA-256 and that state, under the session's lock. On the macOS host the bounds are the window's, title bar included, as its frames are drawn.

A control outside the shown part of its scroll container is in no Inspect, Find or hit test. A wheel scroll is recorded naming its container.
