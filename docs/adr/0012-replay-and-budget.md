# 0012 · An upgrade is replayed, and the budget timed, on the generated app

Accepted 2026-12-13. Decided by the implementing agent for Felix, under his brief of that day: “replay every scenario before and after an upgrade and compare the semantics; time the ADR 0002 budget on the generated app”, “No simulator.”

## The host is tide-xcode's own

Amended 2026-12-13 by [ADR 0019](0019-host-in-tide-xcode.md): the project carries `TideScene` alone. Every host verb runs the host tide-xcode builds from the runtime its binary carries, in the user's cache, on the project's scenes library, offline, with no checkout of tide-xcode. The host and the library still share no Swift type (ADR 0007).

## Replay

`upgrade --replay` and `version --replay` replay every scenario through its own platform's host before writing and again after. A scenario's semantics are its expectations and what they found, the screens it starts and ends on, the run it reaches and the elements shown. Pixels and titles are not semantics. Each scenario whose semantics changed, was added or is gone blocks the upgrade, naming what changed. The upgrade stays written, and `upgrade --rollback` is the way back.

## Budget

`measure` times ADR 0002's budget with tide-xcode's host on a copy of the project, and blocks when a measure's p95 is over its target. It edits the label `"Add"` in the app library's `Screens.swift` and the field after the state's `draft`. An app without them is refused, naming them. The budget on a device stays the pending gap `device.performance`.
