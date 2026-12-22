# 0123 · An upgrade asks again only the guidance it changed

Accepted 2026-12-22, Claude for Felix, from the QA trial of 0.1.195 (app Sorochka, 384 captures). The host upgraded to 0.1.196 during a `review run` of 188 s, and `review check` called the record stale. One entry of the catalog had changed, AD-194, and the way out it gave was the whole review again, 12 verdicts.

It amends [ADR 0122](0122-a-record-outlives-the-reviewers-instructions.md), which kept a record stale wherever the guidance differed.

## Decision

A record keeps the digest of each guidance entry it was judged by. When another version made its request and only the catalog differs, or it and the instructions, `check` answers `incomplete` and names the entries. `review run --last` asks again only of the entries that were added or changed, on the captures of the platforms they apply to. A finding that cites only those entries is withdrawn, for the reviewer to raise anew; every other stands, with the comparisons. What the reviewer raises that cites none of them is dropped, as it was judged before.

The record keeps the request and the version it first answered, so `check` goes on naming both.

Where an upgrade alone may have made a record stale or incomplete, `check` names the version that made it as a way to finish.

It is stale as before when the evidence, the plan or any other field differs, when one version made both requests, when an entry is gone from the catalog, when its verdict left captures out, or when it is from before records kept these digests.

## Rejected

Letting the record stand unasked: the reviewer never weighed the new words.

Naming the older version alone: its binary may be gone after an upgrade.

## Limits

An entry says its platforms, not its screens. One for every platform is asked on every capture, in as many parts as the whole review ([ADR 0103](0103-a-first-review-of-hundreds-of-captures-finishes.md)); what is saved is the other entries and the comparisons, and no settled finding is judged twice.

A capture left out of that question is asked whole by the next `--last`.
