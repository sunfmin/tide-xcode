# 0122 · A record outlives the reviewer's instructions

Accepted 2026-12-22, Claude for Felix, from the QA trial of 0.1.192 (app Pozu). The host upgraded tide-xcode to 0.1.193 while a `review run` of 113 s worked. `review check` then called its record stale, as the request's `instructions` differed, and asked for the whole review again. Nothing of the app had changed, and no message said the tool had. 0.1.192 passed the same record.

It amends [ADR 0008](0008-review-workflow.md): `review check` blocks a record that answers another request, but for this one difference.

## Decision

A review request names the tide-xcode that made it, `made_by`, outside its digest, and the record that answers it carries the same name.

A record whose request another version made, and which differs from the one `review check` makes in `instructions` alone, is not stale. A record from before versions were named counts as another's. The instructions are the tool's text, which no author writes: the verdict was given on the same captures, findings, guidance, rubric and plan. `review run --last` completes such a record as it does one of the same request.

When the versions differ, `check` answers `other_version`, which names both, whether the record stands or not. The reason it blocks for starts with it.

A record that differs in any other field stays stale, also where only an upgrade changed it, as its findings: the reviewer weighed those. Guidance an upgrade changed is asked again by itself ([ADR 0123](0123-an-upgrade-asks-again-only-the-guidance-it-changed.md)).

## Rejected

Every change of version making a record stale: one that changes nothing the reviewer reads would cost a whole review.

The instructions left out of the request's digest: a verdict must answer the request it was asked with, whole, and a request edited to tell the reviewer otherwise is refused by that digest.

Standing whatever the version: other instructions of one version mean a request edited and its digest computed again.

## Limits

`made_by` is authenticated no more than the digests are (ADR 0008).

A verdict under older instructions may hold a finding the newer ones would not raise, or lack one they would. The next change is reviewed under the newer.

The comparisons carry instructions of their own. When an upgrade changes those, the record is `incomplete`, and `--last` asks the comparisons alone.
