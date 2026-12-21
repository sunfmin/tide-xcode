# 0064 · An explanation follows its fault onto a redrawn capture

Accepted 2026-12-17, Claude for Felix, under [ADR 0051](0051-a-restated-fault-is-listed-once.md), amended by [ADR 0116](0116-an-explanation-follows-its-fault-across-the-states-of-its-screen.md) (another state's warning is a candidate too), after Kvasek's trial of 0.1.86: one Mac margin fault, AD-183 on `list/list-loaded`, came back under a new key in each of three reviews, named on the chart, a text, then a container, as each revision redrew the chart. Each explanation went unused in the next review, and the change stayed blocked until the third.

## Decision

The restatement question of `review run --last` also asks of each warning of the verdict whether it restates a warning of the last record on an earlier picture of a redrawn capture: one of the same screen, state and platform, sharing a guidance id, keyed otherwise. One that does stays listed, as judged on the new picture, but takes that warning's key, so the explanation recorded for it still clears it. A warning of the same entry on another state is no candidate: a new fault stays a new warning.

## Rejected

- A key built on the entry, screen and state alone, no element: two faults of one entry on one screen would share one explanation.
- Leaving it to the author: three explanations of one fault, one `review check` more each time.

## Limits

The join is a model's judgment, as ADR 0051's is: a wrong one lets an explanation clear a new fault, and only `restated` shows it.
