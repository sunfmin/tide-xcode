# 0152 · A finding that objects to an earlier fix meets both

Accepted 2026-12-24, Claude for Felix, from the QA trial of 0.1.223 (app Kuein, iPad). A review asked that a pair of drawings align to the words' leading edge, or the words be centred with it. The author aligned the pair. The next review, given that record, called it packed against the leading edge. Following it would have led back near the first fault, and nothing said so.

It adds to [ADR 0141](0141-a-fix-an-earlier-review-asked-for-is-no-fault.md), whose question is put of warnings alone, and only on the same element. Here both were Review items, the first on a text, the second on no element.

## Decision

Once the verdict is in, the reviewer program is asked once, fresh, which of its findings object to a fix the last two reviews asked for. It is asked of warnings and Review items alike, on the same screen and platform, in any state, on any element or none. A fix counts when the capture it was asked on was drawn anew since.

A finding that objects says so in the record, quoting the earlier fix, and its fix is one that meets both. The record's `reconciled` names it, with the earlier fix copied by the tool. `verdict` keeps it as answered.

It is listed as a Review item ([ADR 0159](0159-a-finding-that-objects-to-an-earlier-fix-blocks-nothing.md)). When no change meets both, the reviewer is told to keep what the earlier review asked for. With no answer that reads, asked twice, every finding keeps its own fix.

## Evidence

The trial's second verdict of 21 findings, beside the 35 before it, was asked of five times with the built-in claude. Each time it named the same five: this pair, the same fault in another state, two on a drawing's marker placed as asked, and one on a message worded as asked. The other 16 were left as they were. The runs took 24 to 31 s, five side by side, stand-ins answering all else.

## Rejected

- Telling the reviewer of the verdict: it judges afresh, and would lean on them (ADR 0141).
- Letting the finding go, as a warning that takes a fix back is: the half-blank window was a true fault.
- Matching by element or guidance: this pair shared neither.

## Limits

Two reviews back is as far as a record remembers. A fix is quoted whether or not the author did it, as only the pictures would show. The answer is a model's, given on words alone.
