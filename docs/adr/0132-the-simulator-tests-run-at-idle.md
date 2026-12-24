# 0132 · The tests that lease simulators run at idle

Accepted 2026-12-23, Claude for Felix, whose issue asked that something run them unasked. Two had been red for days: no gate runs them, as [ADR 0002](0002-scenes.md) keeps simulators out of automated tests, and `swift test` skips them.

## Decision

`scripts/simulator-tests.sh`, in factorium's `[idle]` tasks line, runs each test of `SimulatorTests` and lists a task for each red one. No landing or promotion waits for it: the gates still lease no simulator.

Each runs in a process of its own, as a test may leave its stand-in for `xcrun` behind. The answer is kept, and printed again without a run while the runtime, the app template, `help screens`, Xcode and the simulator runtimes are the same.

## Rejected

In the gate: every landing would wait for the pool, and a simulator that does not boot would hold back work that has nothing to do with it.
