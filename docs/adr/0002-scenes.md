# 0002 · Resolve screens before live integration

Accepted 2026-12-13. Felix, control design session, “现在问题是虚拟机测试太慢了，不想使用虚拟机了尽量提前把画面的不确定性确定掉”. He selected zero simulator use for development and automated tests.

## One implementation

A production SwiftUI view receives typed state and emits typed actions. Keep transient focus, animation and selection local when they are purely presentational. Supply time, identifiers, persistence and network through replaceable dependencies. A complete navigable prototype runs on macOS with deterministic fixtures, including loading, empty, denied and failure paths.

Declare named scenarios once in Swift. Use them in previews, tests, interactive review, replay and store captures. Generate any interchange representation from Swift. Keep the same views and action boundaries when replacing fixture dependencies with live ones.

## Performance budget

Targets for a warm local host are under 100 ms each for switching screen or state, under 500 ms to export the current PNG and under 3 s from saving a SwiftUI edit to seeing the updated view. These are product goals. Measure with monotonic timestamps at input and observed frame or file completion. Report cold start, warm sample count, median, p95, failures and remote transport separately.

## Fidelity

Draw each target on its own platform's host in development and automated checks: the macOS host for macOS, the iOS host for iPhone and iPad ([ADR 0015](0015-platform-host.md)). Do not boot, lease or drive simulators or VMs. Mark platform approximations, including safe areas, typography, keyboards and hardware. Compile for actual targets and verify platform-specific behavior on physical hardware before release. Keep unavailable device checks visibly pending.
