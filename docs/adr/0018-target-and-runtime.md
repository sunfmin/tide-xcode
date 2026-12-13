# 0018 · The endpoint binds each session to a target and a runtime

Accepted 2026-12-13, so that Moonlight ([ADR 0007](https://github.com/sunfmin/moonlight/blob/master/docs/adr/0007-platform-provenance.md)) and trot-cli ([ADR 0012](https://github.com/sunfmin/trot-cli/blob/main/docs/adr/0012-scene-flows-bound-to-their-target.md)) can open sessions on tide-xcode's hosts. It amends [ADR 0011](0011-webdriver-endpoint.md).

## Decision

The endpoint serves Moonlight profile 1.2 ([moonlight-protocol ADR 0006](https://github.com/sunfmin/moonlight-protocol/blob/main/docs/adr/0006-target-and-runtime.md)), pinned at 5407cc4, which brings 1.1's wheel scrolling with it. Status lists the host's runtime, as the host measured it at launch. The macOS host is `macos/mac` on device. The iOS host's app on a Mac is its idiom's platform on a `mac`, in compatibility mode.

A session asking `moonlight:target` opens only on a runtime that satisfies it. Otherwise it is refused `target-unavailable`, naming the runtime there is. The owner counts the iOS host on the Mac ([ADR 0017](0017-ios-host.md)), but the profile serves it only once a client may accept compatibility mode for a target, which the profile at 5407cc4 does not. Until then such a session is refused.

## Observation

Every state carries its observation: the session's target, the runtime, the variant's text size, the scene's bounds, a frame scale of 2 and the host's approximations as limitations. Capture answers the frame's PNG, its SHA-256 and that state, under the session's lock. On the macOS host the bounds are the window's, title bar included, as its frames are drawn.

A control outside the shown part of its scroll container is in no Inspect, Find or hit test. A wheel scroll is recorded naming its container.
