# 0096 · The signature's state carries its own haptic and motion

Accepted 2026-12-20, Claude for Felix, from the QA trials of 0.1.143 and 0.1.145. Yomgir's signature, "a tap on Year turns the chart into the year's twelve months", was a stock segmented picker, and the chart swapped from 30 bars to 12 in one frame, with no haptic; Hgieg's was a text button with a 0.4 s ease and no haptic. Both passed `check` and review: the reviewer sees the before and after stills alone, which a stock control passes.

## Decision

`tide-xcode check` (and `--no-build`) reads, once the Brief is the app's own, the signature interaction's scenario ([ADR 0091](0091-the-signature-interaction-is-a-core-task.md)): the actions its steps send, and the state fields their reducer case reads or changes, with the fields it changes on an item, assigned or by one of Swift's mutating methods (`items[index].days = 0`, `days`, which `trigger: item.days` names; `items[index].done.toggle()`, `done`; `items[index].quote?.agreed = true`, or with `!`, both `quote` and `agreed`).

Where no source gives a `.sensoryFeedback(_:trigger:)` whose trigger names one of those fields, or no motion of it (`.animation(_, value:)` naming one, a `withAnimation` around the action, a `contentTransition` or `matchedGeometryEffect` in a source that reads it), its answer's `warnings` names the scenario, the state and what it lacks.

A plan line `No haptic, because …` answers the haptic. It blocks nothing.

The reviewer raises a `review`, AD-148, when the signature's after differs from its before only by a stock control's selection.

## Rejected

A refusal: a reducer the reading cannot follow (a helper that sets the state) would block a sound app. ADR 0091 rejected a search for any haptic or animation, which anything in the app passes; this one is keyed to the state the signature's own action changes.
