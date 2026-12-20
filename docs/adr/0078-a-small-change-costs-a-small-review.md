# 0078 · A small change costs a small review

Accepted 2026-12-18, Claude for Felix, after a trial (Kistu, on tide-xcode 0.1.96) shrank a ring and reworded one line. `review request --base` put 316 of 364 captures back in scope: 632 comparisons, and a verdict request of 304 KB, past the 300 KB budget. The reviewer's account reached its weekly limit after 207 comparisons. This amends [ADR 0020](0020-pairwise-taste.md), where every changed capture was compared.

## Decision

Taste is a scenario's, and its variants share it. Of each screen, state and platform, `review run` compares the fewest changed captures that show each value of each other axis at least once: each size, appearance, locale and text size. They are picked greedily, the first in scope order on a tie. Every changed capture is still in the verdict's scope, and the rules still judge it, so a fault in one variant alone is still caught there.

A capture's brief in the verdict request keeps its id, `image`, `beyond` and `mapless`. The rest of it moves to its detail file, where its elements already are. A verdict request still past `reviewer_budget` is split, in scope order, into parts that each fit. Each part holds its share of `scope`, every other field whole, and a `part` field. Each part goes to its own reviewer, and `review run` joins their verdicts into the record's one. Only part 1 answers what the plan asks of the app.

Amended 2026-12-21 by [ADR 0103](0103-a-first-review-of-hundreds-of-captures-finishes.md): a part is also held to a number of captures.

## Evidence

Kistu r2 to r3, measured on the kept evidence with a stand-in reviewer:

| | Before | After |
| --- | --- | --- |
| Comparisons | 632 | 120 |
| Bytes the comparisons send | 12.6 MB | 2.5 MB |
| Verdict request (`review run`) | 319 KB | 241 KB |

With no base, all 364 captures make 257 KB, in one part. The same 364 captures under a longer path make 471 KB, sent as 2 parts of 300 KB and 170 KB.

To test a fault in one variant, the readout's label of `list-loaded` was made unreadable and cut in one variant the sample leaves out (iPhone 393x852, dark, Arabic, accessibility3). `review check` blocked on a contrast error and a truncation warning on that capture alone.

## Rejected

- Grouping by which elements changed: in Kistu's r3, scrolled rows and accessibility layouts change element ids from one variant to the next. That made 182 groups and saved little.
- One comparison per scenario and platform: a size can lay a screen out differently, as the iPhone Duo's inner screen does.

## Limits

Two variants of one scenario can differ in taste alone, with no fault any rule or the verdict names. The comparison catches that only when the sample holds one of them.
