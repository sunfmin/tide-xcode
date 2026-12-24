# 0159 · A finding that objects to an earlier fix blocks nothing

Accepted 2026-12-24, Claude for Felix, from the QA trial of 0.1.229 (app Salina, iPad). The first review asked that the picture of an empty or loading screen take the height its words leave. The author did it. The third called the enlarged picture a warning, by the same entry, AD-194: the glass jumps when the content arrives. It quoted the earlier fix and gave one that meets both, and it was the one warning open, so the change was blocked for what a review had asked for.

It amends [ADR 0152](0152-a-finding-that-objects-to-an-earlier-fix-meets-both.md), which left the severity as the reviewer gave it.

## Decision

A finding the reconciliation names is listed as a Review item, whatever the reviewer called it. The author weighs it, with the fix that meets both.

A warning it does not name blocks as before. So does what a rule finds, an error among it: no rule's finding is asked of. `verdict` keeps the severity the reviewer gave, and the record's `reconciled` names the finding.

It holds over a settlement ([ADR 0140](0140-a-faults-severity-is-settled-by-its-test.md)), whose question knows nothing of earlier fixes.

## Rejected

- Letting it go, as a warning that takes a fix back is: the jump is a true fault.
- Telling the reviewer, in its test of a warning: it is told nothing of earlier reviews, so could not apply it.

## Limits

Each finding is weighed by itself. An entry that several findings share stays a warning while one of them is a warning the reconciliation left out. Whether the author did what was asked is read from the findings' words, not the pictures. A true warning named by mistake no longer blocks: the reviewer is told to leave a finding out when in doubt.
