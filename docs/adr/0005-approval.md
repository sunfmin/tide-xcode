# 0005 · Approve appearance and behavior separately

Accepted 2026-12-13. Felix, control design session on approval scope and invalidation, “全部按推荐。”

## Before integration

Identify core flows before implementing them. Apply ADR 0003. For a core flow, require Felix's recorded consent in [Moonlight](https://github.com/sunfmin/moonlight) to the relevant versions and the demonstrated behavior before integrating its business dependencies. Other paths can proceed independently after review. Missing or unverifiable evidence keeps only the affected core path on fixtures.

## Invalidation

Bind visual evidence to screen, state, variant, capture digest and source revision. Each host writes its own captures manifest, and a project targeting several hosts is judged on all of them together: a variant is evidenced by the manifest of its platform's host ([ADR 0016](0016-target-host.md)). Bind behavioral evidence to ordered semantic actions, transitions, preconditions and expected outcomes. Retain provenance and actor. Compare relevant content across revisions so an unrelated change preserves existing decisions.

Moonlight names a variant that has an id by its words and the id, `en light 393×852 · <id>`, and a capture by the id alone: `inspect` matches a verdict by the whole id, and takes each subject Moonlight names as a chain of its own.

An identical PNG says nothing about a changed action, route, intermediate state or outcome. Changing one of those invalidates the affected flow decision even if pixels are identical. A changed image reopens the affected visual review. Display the reason, the scope and the next action. An agent may propose a verdict or request review. Only an authenticated owner action can supply human approval.

## One handoff per target's own host

Amended 2026-12-13 under [ADR 0016](0016-target-host.md), Felix's rule that the target platform picks the host. Codex chose, for Felix, to ask for the owner's review once, after verified replay, when tide-xcode, Moonlight and trot-cli agree on each capture's target and runtime. It refreshes the existing handoff; older requests stay as history.

Moonlight's ADR 0007 and trot-cli's ADR 0012 hold the same rule ([ADR 0018](0018-target-and-runtime.md) links both).

The iOS host's app on a Mac runs in compatibility mode, and by Felix's decision of 2026-12-13 it counts for iPhone and iPad here ([ADR 0017](0017-ios-host.md)). A core flow names the trot-cli flow recorded for each target, one per target sharing one script.

## Required variants

Amended 2026-12-15, Claude for Felix. `inspect` requires every variant the design system does; one missing closes the flow with its own host's reason. A text size other than `large` that no approvable runtime draws is listed in `text_sizes` and closes nothing: the app on a Mac draws it as Large, and Moonlight takes no approval of a simulator's. Closed, no owner action could open the flow; unlisted, the gap was silent. `review check` still requires it, drawn in simulators. A device's capture needs its verdict.
