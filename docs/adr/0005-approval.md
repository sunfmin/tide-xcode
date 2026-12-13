# 0005 · Approve appearance and behavior separately

Accepted 2026-12-13. Felix, control design session on approval scope and invalidation, “全部按推荐。”

## Before integration

Identify core flows before implementing them. Apply ADR 0003. For a core flow, require Felix's recorded consent in [Moonlight](https://github.com/sunfmin/moonlight) to the relevant versions and the demonstrated behavior before integrating its business dependencies. Other paths can proceed independently after review. Missing or unverifiable evidence keeps only the affected core path on fixtures.

## Invalidation

Bind visual evidence to screen, state, variant, capture digest and source revision. Each host writes its own captures manifest, and a project targeting several hosts is judged on all of them together: a variant is evidenced by the manifest of its platform's host ([ADR 0016](0016-target-host.md)). Bind behavioral evidence to ordered semantic actions, transitions, preconditions and expected outcomes. Retain provenance and actor. Compare relevant content across revisions so an unrelated change preserves existing decisions.

An identical PNG says nothing about a changed action, route, intermediate state or outcome. Changing one of those invalidates the affected flow decision even if pixels are identical. A changed image reopens the affected visual review. Display the reason, the scope and the next action. An agent may propose a verdict or request review. Only an authenticated owner action can supply human approval.
