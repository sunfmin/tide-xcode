# 0107 · A warning the evidence contradicts is let go

Accepted 2026-12-21, Claude for Felix, from the QA trial of 0.1.166 (app Aod, iPhone and iPad). One of the four warnings that blocked its second review said a bed's value was null, so VoiceOver told nothing of the weed on its bags. The request held `"value": "Weed on its bags"` for that element. The app had nothing to correct, and its label was rewritten for it.

It amends [ADR 0008](0008-review-workflow.md).

## Decision

Once the verdict is in, each of its warnings that cites AD-082 or AD-083 on an element is put to the evidence. The reviewer program is asked once, fresh, with that element's `role`, `label`, `value` and `text` as the request holds them, which warnings they contradict. One it names is left out of the record's `findings`.

The record's `refuted` names each, with the field that contradicts it, what the evidence holds there, copied by the tool and not by the reviewer, and why. `verdict` keeps the warning. `review run` says it on stderr.

An answer that names a field with no words in it is refused. With no answer that reads, asked twice, every warning stands.

## Evidence

Asked three times each with the built-in claude, of the 25 such findings in the trials' kept reviews whose element is known, warnings and Review items alike: Aod's was let go each time, and the 24 others, true of their elements, stood each time. Seven of those, their element changed to hold what the finding missed, were let go each time. That is 96 right answers of 96. A question of four findings took 5 to 8 s; a review with no such warning asks none.

## Rejected

- The reviewer quoting the element's fields in its finding, the tool comparing: it did quote here, in prose, and a comparison cannot tell a false quote that matters from a paraphrase or from a true finding with a detail wrong.
- A rule that reads the finding's words for "null" or "missing": reviewers word it each in their own way.
- The same question of Review items: they block nothing.

## Limits

A warning on no element, or by another entry, is not asked of. One that stands from the last record is not asked of again. Why the reviewer read null is not known.
