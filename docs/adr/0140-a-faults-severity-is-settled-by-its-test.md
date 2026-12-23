# 0140 · A fault's severity is settled by its test, not by its sternest part

Accepted 2026-12-23, Claude for Felix, from the QA trial of 0.1.213 (app Ibala, iPhone, Duo and Mac). Of the 12 parts of its last review two named one arrow, with nearly the same words and fix, one as a Review item and one as a warning. It blocked, so whether it did hung on which part saw it.

It amends [ADR 0107](0107-a-fault-is-joined-whatever-its-parts-weighed-it.md), by which an entry is a warning when any part gave it as one, and adds to [ADR 0049](0049-a-fault-stands-on-its-picture.md).

## Decision

Once the findings of a verdict in parts are joined, the reviewer program is asked once, fresh, which severity each entry has that some parts gave as a warning and some as a Review item. It is given each finding's words, the guidance entries they cite and what the reviewers were told, whose test of a warning decides. It is not told what each part gave, nor to follow the most.

An entry found a Review item is listed as one. One found a warning stays one, and so does each entry when no answer reads, asked twice.

The record's `settled` names each such fault: what each finding was given, copied by the tool, the severity it has and why. `verdict` keeps every finding as its part weighed it.

## Evidence

18 reviews the trials keep hold 26 such entries. Each was asked of five times with the built-in claude: 23 came out the same all five times, 21 as a warning and 2 as a Review item. The other three split 3 to 2. An answer took 4 to 19 s, 8 s at the median, and a review with no such entry asks nothing.

The arrow was a warning all five times: AD-150 itself names one after a button's words. So it blocks still, now by the test and not by the part.

## Rejected

- The sternest part wins, as before: 2 of the 26 were blocked by a warning the test does not give.
- The mildest wins, or the most: 21 of the 26 are warnings by the test, one of which eight of its nine findings had let by.
- Asking with each part's severity shown: the answer could follow the count and not the test.

## Limits

An entry the test leaves in doubt may still come out either way. The question judges by the findings' words, not by the pictures. Entries wrongly joined are weighed as one. Findings of a verdict in one part, and those a rerun adds to a record, are not asked of.
