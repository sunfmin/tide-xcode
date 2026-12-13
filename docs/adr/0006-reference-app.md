# 0006 · Prove delivery with a generated app

Accepted 2026-12-13. Felix, control design session on the reference app and feasibility checks, “全部按推荐。”

## First evidence

Exercise a production SwiftUI view on a native host with deterministic inputs. Measure warm edits against ADR 0002. Demonstrate two simultaneous isolated sessions. Drive a provider through a real WebdriverIO client using the [shared profile](https://github.com/sunfmin/moonlight-protocol). Record failures and repeatable measurements before relying on these mechanisms.

## Acceptance

Generate a fresh `todo-tide` through this CLI. Compare with [todo-xcode1](https://github.com/sunfmin/todo-xcode1/tree/388cd9173583f9d8021d21316d7cddd44b92352c) as a reference for coupling to storage, preferences and time. Demonstrate creation, editing, completion and recovery entirely on fixtures first. Review an edit remotely, replay the path and verify the approval boundary with an unchanged-image behavior change.

After recorded approval, connect real persistence without replacing the views. Re-run the same scenarios and flows across targets, exercise upgrades and migration, gather physical-device evidence and rehearse store delivery without uploading or releasing. Keep blocked checks explicit. Cover the lifecycle in ADR 0001 with reproducible positive and negative checks, including capabilities outside the app's everyday path.
