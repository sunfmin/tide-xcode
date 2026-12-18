# 0082 · The subject's own tasks are its scenarios and its core flows

Accepted 2026-12-18, Claude for Felix, beside concepts compared before code and a review on two tiers. Seven trials in a row, of seven subjects (bike parts, a terrace's pots, sleep, a market, moving boxes, a mushroom field guide, yogurt batches), kept the starter's thirteen scenarios exactly.

Of the 46 kept trial apps, 16 have that set exactly, setting aside the old `list-denied`. Of the other 30, 24 keep `add-item`, `edit-item` and the starter's list states, with up to three scenarios added. So each app was the to-do starter re-skinned: `complete-item` as its verb, a detail that is the edit form, rows led by a check. Changing the plan's look ([ADR 0067](0067-the-plan-follows-a-reference-of-screens.md)) changed none of that, as the flows, the starter's tests and the manifest's core flows ([ADR 0015](0015-recordable-starter.md)) stayed the starter's.

## Decision

The design plan names the subject's core tasks under `## Core tasks` before any screen: three to five lines, each what a person comes to the app to do, in their words, ending in the scenario that shows it. Where concepts are compared first ([ADR 0083](0083-concepts-that-differ-in-kind-come-first.md)), they are the chosen concept's tasks. The scenarios and the manifest's core flows come from them.

`tide-xcode check` refuses with `bad_project` before it builds anything when the plan names no core tasks, or fewer than three or more than five.

It also refuses when a task names no scenario or one that no source declares, or when the manifest's core flows hold any other scenario or leave out a task's. Two refusals are for a plan whose Brief is not the starter's: its core tasks are still the starter's to-do's, or its scenarios, a module's left out, are still exactly the starter's. The starter's plan names its own three, whose scenarios are its core flows, and says they are to delete, not to keep.

## Rejected

A starter that is a shell with one placeholder screen: every test, capture, recorded flow and acceptance case of the template holds its to-do screens. A shell is the larger change, and `check` gets the same choice made at the plan for less. A rule over the scenario names alone: any one extra scenario passes it, as those 24 show. The core tasks and core flows are what an agent cannot keep without writing the subject down.
