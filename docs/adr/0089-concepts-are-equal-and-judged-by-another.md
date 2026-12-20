# 0089 · Concepts are equal in depth and judged by a call that wrote none

Accepted 2026-12-18, Claude for Felix, after QA trial #427 (app Vedi) ran the concepts step of [ADR 0083](0083-concepts-that-differ-in-kind-come-first.md) with one concept worked out and two sketches, judged by their author (`~/Developments/tide-trials/vedi/design/plan.md`, its `## Concepts`).

Vedi's A named all eight fields; B and C had three or four lines each, with no type, no core tasks and, for C, no colour. The plan said "no second agent was at hand, so the trial judged them": the author of A picked A. A has won in both plans so far, the starter's among them. The reviewer raised nothing on C's missing colour. A judge prefers its own writing, which is why the pairs are judged at all; a concept written to lose makes the comparison a record of nothing.

## Decision

Every concept is a heading line, its letter and its analogy, then eight fields, a line `- <field>: …` apiece: `Copies`, `First screen`, `Visual`, `Colour`, `Type`, `Signature interaction`, `Core tasks`, `Follows`. `tide-xcode check` refuses with `bad_project`, before it builds, a plan whose `## Concepts` holds other than 3 to 5 concepts, a concept missing a field, or a field under five words (`concept_fields` in `project/concepts.mbt`).

The pairs are judged by a fresh model call with no context, one per pair and order, never the agent that wrote them. The judge gets the brief and the two concepts under shuffled letters and is not told which the author prefers. `tide-xcode reviewer` makes the call ([ADR 0100](0100-the-tool-ships-its-reviewer.md)). The plan records a line `Judged by: <the call>` and, for each pair, `- A against B: <winner shown A first>, then <winner shown B first>. <the judge's reason>`. `check` refuses a plan with no `Judged by:`, a pair with no line, a line without both orders, or one without a reason.

The reviewer no longer weighs the fields or the record, as `check` does. It still weighs whether the concepts differ in kind and whether the first screen is the winner's.

## Rejected

A warning of the reviewer for a missing field: it was asked to raise one, and it did not. A check reads a field's absence every time.

Checking that the judge did not write them: no file can show who made a call. The record names it, and a review can read it.

A command that runs the comparison, as ADR 0083 rejected: the reviewer program already makes a fresh call, and the record that matters is the plan's.
