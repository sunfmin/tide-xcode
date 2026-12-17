# 0002 · Resolve screens before live integration

Accepted 2026-12-13. Felix, control design session, “现在问题是虚拟机测试太慢了，不想使用虚拟机了尽量提前把画面的不确定性确定掉”. He selected zero simulator use for development and automated tests.

## One implementation

A production SwiftUI view receives typed state and emits typed actions. Keep transient focus, animation and selection local when they are purely presentational. Supply time, identifiers, persistence and network through replaceable dependencies. A complete navigable prototype runs on its target's host with deterministic fixtures, including loading, empty, denied and failure paths.

Declare named scenarios once in Swift. Use them in previews, tests, interactive review, replay and store captures. Generate any interchange representation from Swift. Keep the same views and action boundaries when replacing fixture dependencies with live ones.

## Performance budget

Targets for a warm local host are under 100 ms each for switching screen or state, under 500 ms to export the current PNG and under 3 s from saving a SwiftUI edit to seeing the updated view. These are product goals. Measure with monotonic timestamps at input and observed frame or file completion. Report cold start, warm sample count, median, p95, failures and remote transport separately.

## Fidelity

Each platform renders on its own native host, never a simulator or VM: amended 2026-12-13 by [ADR 0016](0016-target-host.md), which ended drawing iOS on the macOS host with approximations. The iOS host ([ADR 0017](0017-ios-host.md)) draws iPhone and iPad. Compile for actual targets and verify platform-specific behavior on physical hardware before release. Keep unavailable device checks visibly pending.

Amended 2026-12-14 by [ADR 0017](0017-ios-host.md): captures of iPhone and iPad screens draw in kept iOS simulators, which Felix allowed for running and screenshotting alone.

Amended 2026-12-17 by [ADR 0066](0066-denied-belongs-to-guarded-data.md): the denied path is a screen's that reads what the system guards (photos, location, calendars); the app's own records have none, and the starter has none.
