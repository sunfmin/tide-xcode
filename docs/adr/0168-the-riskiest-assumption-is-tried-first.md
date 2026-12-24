# 0168 · The riskiest assumption is tried first

Accepted 2026-12-24, Claude for Felix, who asked what makes an agent see by itself when a design should change. A plan rested on something nobody had seen work, written down as a decision, built on for days and tried last. When it failed, the author mended that, then the next fault, and never asked whether the approach was wrong.

## Decision

The design plan holds `## Assumptions`: each what a core task needs and nobody has seen work, with its approach, the tasks that rest on it, what breaks if it is false, the cheapest trial and what the app does instead. `tide-xcode inspect` lists the open ones, first what would change the concept, then a task, then a screen.

A result of the real thing settles an assumption, or the owner's acceptance in their words; one of a fixture, a fake or a document settles nothing. `tide-xcode check` refuses a core task called integrated while an assumption it rests on is open, and `inspect` keeps its core flow closed whatever the owner approved.

A failed real result, or a second fault in one approach since it was last answered, makes `check` refuse until `tide-xcode reconsider` has asked a fresh call to keep, change or drop the approach. The call is given the brief, the tasks, what was seen and the alternatives, never the author's ranking. The command writes the answer into the plan itself. A choice that is the owner's stands in `inspect` with what was seen and the way recommended.

All of it works in a directory with no manifest, which amends [ADR 0163](0163-the-plan-names-where-people-start.md): its assumptions are checked too.

## Evidence

Two fresh agents were each given a brief holding a false belief, unmarked, and the tool's help; their plans and the order of their commits are kept (`fixtures/assumptions/`). Lector reads Latin aloud with the iPhone's own Latin voice, and there is none. Marani reads Georgian labels with the phone's text recognition, which has no Georgian. Each tried it within two minutes, before anything else, and wrote its first screen three to five minutes later on another approach. For Lector the fresh call said drop, and left the owner the choice of voice.

## Rejected

- Refusing to build a screen on an open assumption: a trial that needs a phone or the owner would stop all work. `check` warns instead.
- A file of results beside the plan: the plan is where the author looks, and a second home would drift.
- The author copying the call's answer, as `starts` leaves it: this answer binds the author, so the tool writes it.
- Counting faults by assumption: two faults of one approach may stand under two assumptions.

## Limits

`real` is the author's word, and so are the owner's quoted words and the `Integrated:` line: no file shows a trial was run, nor that a task went live unsaid.
