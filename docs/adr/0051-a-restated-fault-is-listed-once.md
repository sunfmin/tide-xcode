# 0051 · A standing fault said again is listed once

Accepted 2026-12-16, Claude for Felix, under [ADR 0008](0008-review-workflow.md), after a trial whose record listed three faults two or three times each: the fresh reviewer had named them again on another element, entry or platform, where [ADR 0049](0049-a-fault-stands-on-its-picture.md) takes them for other faults.

## Decision

Once the verdict of `review run --last` is in, the reviewer program is asked once more, fresh, which of the findings still taken for new on unchanged captures restate a standing one of the same screen, in any state. Each that does is left out of the record's findings, the standing one kept with its words, severity and key, and `restated` names the pair. The verdict stays whole.

In doubt, and when no answer reads, both are listed: a fault listed twice costs the owner a glance, one hidden is lost. The question leaves out severities, which say nothing of whether two findings are one.

## Evidence

The trial's record of 12 findings and the next verdict of 10, all on unchanged captures, had made a list of 20. Asked five times, the reviewer named the same four pairs each time, in 4 to 7 s: 16 findings, each of the three faults once, and another fault on the same capture still its own.

The question first held only the standing findings of the same state. On another app's 192 unchanged captures that listed three faults twice, each cited on another state of its screen. Asked of every state, the same verdict had all three joined.

## Rejected

- Looser parts, a shared entry on any element: two faults of one screen often share one.
- The standing findings shown apart from the new: the owner still reads each fault twice, and the list still grows.
- The standing findings told to the reviewer of the verdict: its eye is no longer fresh.

## Limits

A restatement is a model's judgment: a wrong one hides a finding, even a warning, from the list, and only `restated` shows it. The evidence is one app's. A fault named again on another screen is listed again, and so is one a single verdict names twice.
