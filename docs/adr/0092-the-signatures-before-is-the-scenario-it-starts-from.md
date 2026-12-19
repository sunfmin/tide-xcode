# 0092 · The signature's before is the scenario it starts from

Accepted 2026-12-19, Claude for Felix, from the QA trial of 0.1.132 (tide-xcode#530). [ADR 0091](0091-the-signature-interaction-is-a-core-task.md) asked for the signature interaction in a scenario whose captures show the state before and after it. A scenario ends on one state, so its captures show the after alone: Prakham's `count-bead` steps one bead from 71, every one of its 28 captures shows 72, and the reviewer raised AD-152 on it in both reviews, though the plan did what the help said.

## Decision

The signature's line names, in `from `…``, the scenario whose state the interaction starts from, before the scenario that performs it in its last backticks: `- Signature interaction: a tap on the disc counts one bead, the numeral rolls from 71 to 72, from `list-loaded`: `count-bead``. `help design` and the starter's plan say so, the starter's own from `list-loaded`: `complete-item`.

The reviewer reads the two scenarios' captures together, the `from` scenario's as the before and the performing one's as the after, and raises AD-152 for the after alone only when the line names no `from` scenario.

## Rejected

A capture of the scenario's state before its last step: every scenario would capture twice, doubling the captures and the review for one line of the plan, and the before is most often a scenario the app has already.
