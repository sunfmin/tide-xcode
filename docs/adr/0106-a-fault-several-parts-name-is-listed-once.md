# 0106 · A fault several parts of a review name is listed once

Accepted 2026-12-21, Claude for Felix, from the QA trial of 0.1.165 (app Gwong, iPhone and Mac). Its first review, 336 captures in 11 parts, held 95 findings under 74 keys: 16 keys stood two or three times, each from a part that saw one state at another display. `review check` counted 9 open warnings where there were 5.

It amends [ADR 0051](0051-a-restated-fault-is-listed-once.md) and [ADR 0103](0103-a-first-review-of-hundreds-of-captures-finishes.md).

## Decision

`review check` lists the reviewer's findings of one key as one entry, with `captures`, each one cited, and `also`, what each further finding says. An open warning is counted once a key.

Once a verdict in parts is in, the reviewer program is asked which of its Review items state an earlier one of the same screen again, in any state. One that does takes that one's key in the record's `findings`, so both are one entry. Its words are kept, and `verdict` keeps its own key.

Amended 2026-12-21 by [ADR 0107](0107-a-fault-is-joined-whatever-its-parts-weighed-it.md): the question is asked of warnings too. It left them out, as one explanation would clear two faults on a model's word.

A review request's `states` names every screen and state the whole evidence holds. The reviewer is told to ask for none of them.

## Evidence

On the trial's record `check` lists 5 open warnings, every one of the 95 findings named. Asked three times, the question joined 37 of its 86 Review items each time, in 25 to 31 s: 47 entries left. Three of the 37 are arguable, such as a dark tube that tangles with the moon and characters drawn as tangled outlines. As every joined finding keeps its words and capture, none is lost.

The trial's last evidence, 364 captures in 12 parts, was reviewed twice with `states`, in 127 s each. 2 and 5 findings said no capture shows a part of a screen, where the review without it made 12; none asked for the end of `list/list-loaded`, which `list/list-end` shows. In the second run the question made 36 entries of 50 findings.

## Rejected

- Joining between parts as ADR 0051 does, the restatement left out of the list: a wrong join would hide a finding.
- Refusing a pair whose two findings share a key already: the reviewer is right to name it, and the refusal cost the eight other pairs of its answer.
- Asking it of a verdict of one part: one reviewer saw all its findings and told them apart.

## Limits

Two faults one reviewer keys alike, on one element by one entry, are one entry, each in its own words. A fault named on two screens is listed twice. A completed record's new findings are joined by key alone.
